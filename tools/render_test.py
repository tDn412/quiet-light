import os, sys
import wgpu, numpy as np, re, tomllib
from PIL import Image, ImageDraw
P=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','')
R=lambda f:open(P+f).read()
man=tomllib.load(open(P+'horizon-shaders.toml','rb')); defaults={o['id']:float(o['default']) for o in man['options']}
neutral=dict(exposure=0,temperature=0,tint=0,contrast=1,vibrance=0,saturation=1,vignette=0,grain=0)
ad=wgpu.gpu.request_adapter_sync(power_preference='high-performance')
dev=ad.request_device_sync()
PRE='''struct Frame{luminance:vec3<f32>,frame_index:u32,resolution:vec2<f32>,pad:vec2<f32>};
struct PostInput{uv:vec2<f32>,pixel:vec2<f32>,color:vec4<f32>,depth:f32};
@group(0) @binding(0) var<uniform> frame:Frame;
@group(0) @binding(1) var<storage,read> src:array<vec4<f32>>;
@group(0) @binding(2) var<storage,read_write> dst:array<vec4<f32>>;
'''
ENT='''
@compute @workgroup_size(8,8) fn main(@builtin(global_invocation_id) i:vec3<u32>){
 let w=u32(frame.resolution.x); if(i.x>=w||i.y>=u32(frame.resolution.y)){return;}
 var p:PostInput; p.pixel=vec2<f32>(i.xy)+0.5; p.uv=p.pixel/frame.resolution; p.color=src[i.y*w+i.x]; p.depth=0.5; dst[i.y*w+i.x]=post(p);}'''
def one(img,f,opts,fi):
    h,w,_=img.shape; code=PRE+R('common.wgsl')+R(f)+ENT
    names=re.findall(r'override (\w+)',R(f))
    u=np.array([.2126,.7152,.0722,0,w,h,0,0],'f4'); u.view('u4')[3]=fi
    B=wgpu.BufferUsage
    ub=dev.create_buffer_with_data(data=u,usage=B.UNIFORM); sb=dev.create_buffer_with_data(data=img.astype('f4').tobytes(),usage=B.STORAGE)
    db=dev.create_buffer(size=w*h*16,usage=B.STORAGE|B.COPY_SRC)
    pl=dev.create_compute_pipeline(layout='auto',compute=dict(module=dev.create_shader_module(code=code),entry_point='main',constants={n:opts[n] for n in names}))
    bg=dev.create_bind_group(layout=pl.get_bind_group_layout(0),entries=[dict(binding=k,resource=dict(buffer=b,offset=0,size=b.size)) for k,b in enumerate((ub,sb,db))])
    e=dev.create_command_encoder();c=e.begin_compute_pass();c.set_pipeline(pl);c.set_bind_group(0,bg);c.dispatch_workgroups((w+7)//8,(h+7)//8);c.end();dev.queue.submit([e.finish()])
    return np.frombuffer(dev.queue.read_buffer(db),'f4').reshape(h,w,4).copy()
def run(img,fi=1,**o):
    o={**neutral,**o}
    for p in man['post']: img=one(img,p['file'],o,fi)
    return img
def show(x): return Image.fromarray((np.clip(x[...,:3],0,1)**(1/2.2)*255+.5).astype('u1'))
def rgba(a): return np.concatenate([a,np.ones(a.shape[:-1]+(1,))],-1).astype('f4')
# --- tests
rng=np.random.default_rng(1); x=rng.random((128,128,3))**3*rng.choice([.05,1,8,60],(128,128,1)); x[0,0]=0; T=rgba(x)
bad=[]
def ck(n,ok,v=''):
    if not ok: bad.append(n)
    print('PASS' if ok else 'FAIL',n,v)
d=run(T); ck('neutral=identity',np.allclose(d,T,rtol=2e-3,atol=1e-4),f'max rel {np.max(np.abs(d-T)/(T+1e-3)):.1e}')
g=run(T,saturation=0)[...,:3]; ck('saturation 0 is grey incl. brights',np.allclose(g.max(-1),g.min(-1),rtol=3e-3,atol=1e-4))
b=run(T,**{**defaults,'vignette':0}); ck('defaults never exceed input peak (>1)',(b[...,:3].max(-1)<=np.maximum(1,x.max(-1))*1.002).all())
ramp=rgba(np.repeat(np.linspace(0,4,4096)[None,:,None],3,2)); ok=True
for c in (.5,1.08,1.6): ok&=(np.diff(run(ramp,contrast=c)[0,:,0])>=-1e-4).all()
ck('grey ramp monotonic at contrast .5/1.08/1.6',ok)
ok=True
for k in man['options']:
    for v in (k['min'],k['max']): r=run(T,**{**defaults,k['id']:v}); ok&=np.isfinite(r).all() and (r>=0).all()
ck('finite and >=0 at every slider extreme',ok)
for lv in (.002,.2,.7):
    s=[run(rgba(np.full((128,128,3),lv)),fi=f,grain=1)[...,0]**(1/2.2) for f in (1,2)]
    print(f'  grain sd at lin {lv}: {s[0].std():.4f}  mean shift {s[0].mean()-lv**(1/2.2):+.4f}  frame corr {np.corrcoef(s[0].ravel(),s[1].ravel())[0,1]:+.3f} slid corr {np.corrcoef(s[0][1:,1:].ravel(),s[1][:-1,:-1].ravel())[0,1]:+.3f}')
# --- synthetic scene
def scene(W=640,H=360):
    a=np.zeros((H,W,3)); t=np.linspace(0,1,H)[:,None,None]
    a[:]=(1-t)*np.array([.14,.32,.85])+t*np.array([.65,.8,1.])
    r=np.random.default_rng(3); s=20; hs=[int(8+2.4*np.sin(i/4.)+1.5*np.sin(i/1.9)) for i in range(W//s)]
    a[30:70,470:510]=[6,5,3]
    for i,hh in enumerate(hs):
        for j in range(hh):
            y=H-(j+1)*s; col=[.10,.27,.045] if j==hh-1 else [.20,.115,.06] if j>hh-4 else [.17,.17,.17]
            n=np.kron(r.uniform(.7,1.2,(5,5)),np.ones((4,4)))[...,None]; a[y:y+s,i*s:i*s+s]=np.array(col)*n
    for i,c in((6,[4,2.2,.6]),(7,[.5,.03,.03]),(8,[.03,.09,.5]),(9,[.75,.55,.05])): 
        y=H-(hs[i]+1)*s; a[y:y+s,i*s:i*s+s]=c
    return rgba(a)
if __name__=='__main__':
    sc=scene(); W,H=640,360
    sh=[('Input',sc),('Defaults',run(sc,**defaults)),('Warm +0.5, vibrance 0.5',run(sc,**{**defaults,'temperature':.5,'vibrance':.5})),('Saturation 0',run(sc,**{**defaults,'saturation':0}))]
    o=Image.new('RGB',(W*2,H*2))
    for k,(n,i) in enumerate(sh):
        im=show(i); ImageDraw.Draw(im).text((10,10),n,fill='white',stroke_width=2,stroke_fill='black'); o.paste(im,(k%2*W,k//2*H))
    os.makedirs(P+'dist',exist_ok=True); o.save(P+'dist/preview.png')
    sys.exit(bool(bad))
