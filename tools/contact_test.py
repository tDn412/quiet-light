"""Checks src/post/contact.wgsl: flat ground has no dark lines at any window size, and a corner is dark.
The pass is drawn as the engine draws it, at a part of the picture's size, over the depth of a floor and a wall."""
import math, os, re, sys, tomllib
import numpy as np, wgpu
import build
SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src')
read = lambda f: open(os.path.join(SRC, f)).read()
dev = wgpu.gpu.request_adapter_sync(force_fallback_adapter=True).request_device_sync()
U = wgpu.TextureUsage
bad = []
HIGH, WALL, PITCH, FOV, NEAR = 3.62, 4.0, math.radians(-14), math.radians(70), 0.05

HEAD = '''
struct Frame { projection: mat4x4<f32>, projection_inverse: mat4x4<f32>, view_inverse: mat4x4<f32>, resolution: vec2<f32>, frame_index: u32, has_ray_tracing: u32,
    sun_direction: vec3<f32>, rain: f32, moon_direction: vec3<f32>, thunder: f32, light_direction: vec3<f32>, dimension: i32, camera_block: vec3<i32>, eye_in: u32,
    camera_fraction: vec3<f32>, blindness: f32, camera_position: vec3<f32>, darkness: f32, eye_light_smooth: vec2<f32>, darkness_factor: f32, time: f32 };
@group(0) @binding(0) var<uniform> frame: Frame;
struct Out { @builtin(position) position: vec4<f32>, @location(0) uv: vec2<f32> };
@vertex fn corner(@builtin(vertex_index) i: u32) -> Out {
    let uv = vec2<f32>(f32((i << 1u) & 2u), f32(i & 2u));
    return Out(vec4<f32>(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, 0.0, 1.0), uv);
}
fn view_position(uv: vec2<f32>, depth: f32) -> vec3<f32> {
    let view = frame.projection_inverse * vec4<f32>(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, depth, 1.0);
    return (frame.view_inverse * vec4<f32>(view.xyz / view.w, 0.0)).xyz;
}
'''
LAND = HEAD + f'''
@fragment fn main(in: Out) -> @builtin(frag_depth) f32 {{
    let way = view_position(in.uv, 0.5);
    let ahead = -(transpose(frame.view_inverse) * vec4<f32>(way, 0.0)).z;
    let t = max(-way.y / {HIGH}, way.x / {WALL}); // one over how far along `way` the floor or the wall is
    return max({NEAR} * t / ahead, 0.0);
}}'''
POST = HEAD + '''
@group(0) @binding(1) var scene_depth: texture_depth_2d;
struct PostInput { uv: vec2<f32>, pixel: vec2<f32>, color: vec4<f32>, depth: f32 };
fn depth_at(uv: vec2<f32>) -> f32 {
    let size = vec2<f32>(textureDimensions(scene_depth));
    return textureLoad(scene_depth, vec2<i32>(clamp(uv * size, vec2<f32>(0.0), size - 1.0)), 0);
}
// Rays, for the RT editions: the same floor and wall.
struct RayHit { distance: f32 };
fn trace(origin: vec3<f32>, way: vec3<f32>, far: f32) -> RayHit {
    var t = 1e9;
    if way.y < 0.0 { t = max((-FLOOR - origin.y) / way.y, 0.0); }
    if way.x > 0.0 { t = min(t, max((WALL - origin.x) / way.x, 0.0)); }
    return RayHit(select(-1.0, t, t < far));
}
'''.replace('FLOOR', str(HIGH)).replace('WALL', str(WALL))
END = '''
@fragment fn main(in: Out) -> @location(0) vec4<f32> { return post(PostInput(in.uv, in.position.xy, vec4<f32>(0.0), depth_at(in.uv))); }'''


def draw(code, uniform, size, color=None, depth=None, reads=()):
    m = dev.create_shader_module(code=code)
    pipe = dev.create_render_pipeline(layout='auto', vertex=dict(module=m, entry_point='corner', buffers=[]), primitive=dict(topology='triangle-list'),
        fragment=dict(module=m, entry_point='main', targets=[dict(format='rgba16float')] if color else []),
        depth_stencil=dict(format='depth32float', depth_write_enabled=True, depth_compare='always') if depth else None)
    group = dev.create_bind_group(layout=pipe.get_bind_group_layout(0), entries=[dict(binding=0, resource=dict(buffer=uniform, offset=0, size=uniform.size))] + [dict(binding=1 + i, resource=r.create_view()) for i, r in enumerate(reads)])
    e = dev.create_command_encoder()
    p = e.begin_render_pass(color_attachments=[dict(view=color.create_view(), load_op='clear', store_op='store', clear_value=(0, 0, 0, 0))] if color else [],
        depth_stencil_attachment=dict(view=depth.create_view(), depth_clear_value=0.0, depth_load_op='clear', depth_store_op='store') if depth else None)
    p.set_pipeline(pipe); p.set_bind_group(0, group); p.draw(3); p.end(); dev.queue.submit([e.finish()])


def contact(edition, w, h, scale):
    P = np.zeros((4, 4)); f = 1 / math.tan(FOV / 2); P[0, 0] = f * h / w; P[1, 1] = f; P[2, 3] = NEAR; P[3, 2] = -1
    c, s = math.cos(PITCH), math.sin(PITCH); V = np.eye(4); V[1:3, 1:3] = [[c, -s], [s, c]]
    data = b''.join(m.T.astype('f4').tobytes() for m in (P, np.linalg.inv(P), V)) + np.array([w, h], 'f4').tobytes() + np.array([5, edition == 'rt'], 'u4').tobytes()
    uniform = dev.create_buffer_with_data(data=data + bytes(512), usage=wgpu.BufferUsage.UNIFORM)
    depth = dev.create_texture(size=(w, h, 1), format='depth32float', usage=U.RENDER_ATTACHMENT | U.TEXTURE_BINDING)
    draw(LAND, uniform, (w, h), depth=depth)
    size = (math.ceil(w * scale), math.ceil(h * scale), 1)  # as the engine rounds
    out = dev.create_texture(size=size, format='rgba16float', usage=U.RENDER_ATTACHMENT | U.COPY_SRC)
    code = POST + read('common.wgsl') + (build.cut(read('post/contact.wgsl'), edition, 'contact.wgsl') if not OLD else build.cut(OLD, edition, 'old')) + END
    draw(code, uniform, size, color=out, reads=[depth])
    row = (size[0] * 8 + 255) // 256 * 256
    raw = np.frombuffer(dev.queue.read_texture(dict(texture=out), dict(bytes_per_row=row, rows_per_image=size[1]), size), 'f2').reshape(size[1], row // 2)[:, :size[0] * 4]
    return raw.reshape(size[1], size[0], 4)[..., 0].astype('f4')


OLD = open(sys.argv[1]).read() if len(sys.argv) > 1 else ''
for edition, scale in (('standard', .25), ('ultra', .5), ('rt', .5)):
    for w, h in ((1920, 1080), (2560, 1440), (2880, 1666), (1366, 768)):
        v = contact(edition, w, h, scale)
        H, W = v.shape
        floor = v[int(H * .35):, :int(W * .45)]   # open floor far from the wall, from the feet to near the horizon
        wall = v[int(H * .05):int(H * .35), int(W * .93):]
        rows, columns = floor.mean(1), wall.mean(0)
        dark = v[int(H * .5):].max()
        ok = floor.max() < .02 and wall.max() < .02 and dark > .25
        print('PASS' if ok else 'FAIL', edition, f'{w}x{h}', f'open floor: darkest {floor.max():.3f}, rows from {rows.min():.3f} to {rows.max():.3f}; wall: darkest {wall.max():.3f}; corner {dark:.2f}')
        if not ok:
            bad.append((edition, w, h))
sys.exit(1 if bad else 0)
