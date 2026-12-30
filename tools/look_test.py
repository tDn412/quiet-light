"""Checks the colours: src/look.wgsl (tone curve and sliders) and src/before/sky.wgsl (the sky at every hour).
Needs wgpu and numpy. The rest of the pack needs the game's depth and shadows, and is checked by looking."""
import os, re, sys, tomllib
import numpy as np, wgpu
import build
SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src')
read = lambda f: open(os.path.join(SRC, f)).read()
manifest = tomllib.loads(build.cut(read('pack.toml'), 'ultra', 'pack.toml'))
options = {o['id']: o for o in manifest['options']}
dev = wgpu.gpu.request_adapter_sync(force_fallback_adapter=True).request_device_sync()
B = wgpu.BufferUsage
bad = []


def check(name, ok, note=''):
    print('PASS' if ok else 'FAIL', name, note)
    if not ok:
        bad.append(name)


def run(code, data, constants):
    n = len(data)
    a = dev.create_buffer_with_data(data=data.astype('f4').tobytes(), usage=B.STORAGE)
    b = dev.create_buffer(size=n * 16, usage=B.STORAGE | B.COPY_SRC)
    names = set(re.findall(r'override (\w+)', code))
    pipe = dev.create_compute_pipeline(layout='auto', compute=dict(module=dev.create_shader_module(code=code), entry_point='main',
                                       constants={k: float(v) for k, v in constants.items() if k in names}))
    group = dev.create_bind_group(layout=pipe.get_bind_group_layout(0), entries=[dict(binding=i, resource=dict(buffer=x, offset=0, size=x.size)) for i, x in enumerate((a, b))])
    e = dev.create_command_encoder(); p = e.begin_compute_pass(); p.set_pipeline(pipe); p.set_bind_group(0, group)
    p.dispatch_workgroups((n + 63) // 64); p.end(); dev.queue.submit([e.finish()])
    return np.frombuffer(dev.queue.read_buffer(b), 'f4').reshape(n, 4)[:, :3]


HEAD = '''
struct Frame { sun_direction: vec3<f32>, rain: f32, moon_direction: vec3<f32>, thunder: f32, light_direction: vec3<f32>,
    dimension: i32, eye_in: u32, blindness: f32, darkness: f32, time: f32, camera_block: vec3<i32>, camera_fraction: vec3<f32>, camera_position: vec3<f32>, eye_light_smooth: vec2<f32>, darkness_factor: f32 };
var<private> frame: Frame;
@group(0) @binding(0) var<storage, read> given: array<vec4<f32>>;
@group(0) @binding(1) var<storage, read_write> made: array<vec4<f32>>;
'''
common = read('common.wgsl')

# --- the look
LOOK = HEAD + common + read('look.wgsl') + '''
@compute @workgroup_size(64) fn main(@builtin(global_invocation_id) g: vec3<u32>) {
    if g.x < arrayLength(&given) { made[g.x] = vec4<f32>(look(given[g.x].rgb, given[g.x].a), 0.0); }
}'''
sliders = ('exposure', 'temperature', 'contrast', 'vibrance', 'saturation')
defaults = {k: options[k]['default'] for k in sliders}
neutral = dict(exposure=0, temperature=0, contrast=1, vibrance=0, saturation=1)
rng = np.random.default_rng(1)
light = rng.random((16384, 3)) ** 3 * rng.choice([.05, .5, 1, 8, 60], (16384, 1)); light[0] = 0
rgba = lambda c, room=1.0: np.concatenate([c, np.full((len(c), 1), room)], 1)
low = light[light.max(1) < 0.55]
check('neutral sliders leave everyday light alone', np.allclose(run(LOOK, rgba(low), neutral), low ** (1 / 2.2), atol=3e-3))
g = run(LOOK, rgba(light), {**defaults, 'saturation': 0})
check('saturation 0 is grey, bright light too', np.allclose(g.max(1), g.min(1), atol=3e-3))
ok = True
for k in sliders:
    for v in (options[k]['min'], options[k]['max']):
        for room in (1.0, 4.0):
            r = run(LOOK, rgba(light, room), {**defaults, k: v})
            ok &= bool(np.isfinite(r).all() and (r >= 0).all() and (r <= room ** (1 / 2.2) + 1e-3).all())
check('no broken value at any slider\'s end, SDR and HDR', ok)
ramp = np.repeat(np.linspace(0, 20, 8192)[:, None], 3, 1); ok = True
for c in (options['contrast']['min'], defaults['contrast'], options['contrast']['max']):
    ok &= bool((np.diff(run(LOOK, rgba(ramp), {**defaults, 'contrast': c})[:, 0]) >= -1e-4).all())
check('brighter light never looks darker', ok)

# --- the hour and the weather
MOOD = HEAD + common + read('look.wgsl') + '''
@compute @workgroup_size(64) fn main(@builtin(global_invocation_id) g: vec3<u32>) {
    if g.x >= arrayLength(&given) { return; }
    frame.sun_direction = vec3<f32>(0.0, given[g.x].a, 0.0); frame.eye_light_smooth = vec2<f32>(0.0, 1.0); frame.rain = RAIN;
    made[g.x] = vec4<f32>(mood(given[g.x].rgb), 0.0);
}'''
mood = lambda c, sun, rain=0.0: run(MOOD.replace('RAIN', str(rain)), rgba(c, sun), {})
check('a dry day changes no colour', np.allclose(mood(light, 0.5), light))
grass, lit = np.array([[.012, .030, .004]]), np.array([[.40, .25, .10]])
m = mood(grass, -0.9)[0]
check('grass by moonlight is dull and bluish', m[1] / m[0] < .8 * grass[0, 1] / grass[0, 0] and m[2] > 2 * grass[0, 2], f'{m.round(4)}')
check('lamplight at night keeps its colour, in rain too', np.allclose(mood(lit, -0.9), lit) and np.allclose(mood(lit, -0.9, 1.0), lit))
w = np.array([.2126, .7152, .0722]); ok = True
usual = light[(light[:, 2] < 1.5 * light[:, 1]) & (light.min(1) > .1 * light.max(1))] # of the colours blocks have
for sun in (-0.9, -0.1, 0.5):
    for rain in (0.0, 1.0):
        r = mood(light, sun, rain); ok &= bool(np.isfinite(r).all() and (r >= 0).all())
        r = mood(usual, sun, rain); ok &= bool((np.abs(r @ w - usual @ w) <= .12 * (usual @ w) + 1e-6).all())
check('neither changes how bright a thing is', ok)

# --- the sky
SKY = HEAD + common + re.split(r'\nfn compute', read('before/sky.wgsl'))[0] + '''
@compute @workgroup_size(64) fn main(@builtin(global_invocation_id) g: vec3<u32>) {
    if g.x >= arrayLength(&given) { return; }
    let v = given[g.x];
    frame.sun_direction = vec3<f32>(cos(v.x), sin(v.x) * 0.906, sin(v.x) * 0.423);
    frame.moon_direction = -frame.sun_direction;
    frame.light_direction = select(frame.moon_direction, frame.sun_direction, frame.sun_direction.y > 0.0);
    frame.rain = v.w;
    let across = v.z;
    var c = whole_sky(vec3<f32>(cos(v.y) * cos(across), sin(v.y), cos(v.y) * sin(across)));
    if v.y < 0.0 { c = select(sky_light(), beam_light(), across > 0.0); }
    made[g.x] = vec4<f32>(c, 0.0);
}'''
hours, heights, turns = np.linspace(0, 2 * np.pi, 97), np.linspace(0.0, np.pi / 2, 512), np.linspace(0, 2 * np.pi, 7)[:-1]
fields = {k: options[k]['default'] for k in ('sky_depth', 'sunset')}
for rain in (0.0, 1.0):
    v = np.array(np.meshgrid(hours, turns, heights, indexing='ij')).reshape(3, -1)
    c = run(SKY, np.stack([v[0], v[2], v[1], np.full(v.shape[1], rain)], 1), fields).reshape(97, 6, 512, 3)
    check(f'the sky is whole at every hour, rain {rain:.0f}', bool(np.isfinite(c).all() and (c >= 0).all() and c.max() < 30))
    # A dark or bright speck shows as a value that leaves the line between its neighbours.
    kink = np.abs(c[:, :, 1:-1] - 0.5 * (c[:, :, :-2] + c[:, :, 2:])) / (c[:, :, 1:-1] + 0.02)
    check(f'the sky has no rings or specks, rain {rain:.0f}', kink.max() < 0.05, f'worst {kink.max():.3f}')
for name, across in (('sky light', -1.0), ('the beam', 1.0)):
    h = np.linspace(0, 2 * np.pi, 4096)
    c = run(SKY, np.stack([h, np.full(4096, -1.0), np.full(4096, across), np.zeros(4096)], 1), fields)
    check(f'{name} changes smoothly through the day', bool(np.isfinite(c).all() and (c >= 0).all() and np.abs(np.diff(c, axis=0)).max() < 0.05), f'largest step {np.abs(np.diff(c, axis=0)).max():.4f}')
sys.exit(bool(bad))
