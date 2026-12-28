"""Draws a small block scene with the pack's own stages and passes, without the game.

    python tools/preview.py out.png [--time day|evening|night|cave] [--size 960x540]
                            [--rain 0..1] [--set option=value ...] [--eye x,y,z] [--look yaw,pitch]

It is a stand-in for the game, not a copy: vanilla's light, the water mirror and the shadow map are
simple versions of Horizon's. Good for seeing what a change does, not for measuring speed.
Needs wgpu, numpy and pillow. To run on the processor, point VK_ICD_FILENAMES at lvp_icd.json.
"""
import argparse, math, os, re, tomllib
import numpy as np, wgpu
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
read = lambda f: open(os.path.join(ROOT, f)).read()
man = tomllib.loads(read('horizon-shaders.toml'))
NX, NY, NZ = 64, 40, 64
AIR, GRASS, DIRT, STONE, SAND, LOG, LEAVES, PLANK, WATER, TORCH, SOUL, RED, GLASS = range(13)
LAMPS = {TORCH: ('lantern', 14), SOUL: ('soul_lantern', 10), RED: ('redstone_torch', 9)}


def scene(cave):
    b = np.zeros((NX, NY, NZ), 'u4')
    x, z = np.meshgrid(np.arange(NX), np.arange(NZ), indexing='ij')
    h = 12 + 3.0 * np.sin(x * .13) * np.cos(z * .11) + 9 * np.clip((z - 40) / 20, 0, 1) ** 1.5 \
        - 7 * np.exp(-(((x - 30) / 13) ** 2 + ((z - 27) / 9) ** 2))
    h = h.astype(int)
    for i in range(NX):
        for k in range(NZ):
            t = h[i, k]
            b[i, :t - 2, k] = STONE
            b[i, t - 2:t, k] = DIRT
            b[i, t, k] = SAND if t <= 10 else (STONE if t > 21 else GRASS)
            b[i, t + 1:11, k] = WATER
    def tree(i, k, n=5):
        t = h[i, k]
        for y in range(n - 2, n + 2):
            r = 2 if y < n else 1
            b[i - r:i + r + 1, t + y, k - r:k + r + 1] = LEAVES
        b[i, t + 1:t + n, k] = LOG
    for i, k in ((14, 38), (20, 45), (45, 40), (50, 30), (10, 22), (38, 47), (54, 44)):
        tree(i, k)
    t = 12
    b[40:47, t:t + 5, 16:22] = PLANK
    b[41:46, t:t + 4, 17:21] = AIR
    b[40, t + 1:t + 3, 18:20] = AIR
    b[43:45, t + 1:t + 3, 21] = AIR
    b[43, t, 19] = TORCH
    for i, k, l in ((16, 14, TORCH), (22, 12, SOUL), (28, 12, RED), (18, 30, TORCH)):
        b[i, h[i, k] + 1, k] = l
    if cave:
        b[:] = STONE
        b[8:56, 6:14, 6:50] = AIR
        b[8:56, 5, 6:50] = STONE
        for i, k in ((20, 20), (34, 30), (40, 16), (26, 38)):
            b[i:i + 2, 6:14, k:k + 2] = STONE
        b[26, 6, 22], b[18, 6, 21], b[10, 6, 23], b[14, 6, 34] = TORCH, SOUL, RED, TORCH
    return b


def sky_light(b):
    s = np.zeros(b.shape, 'f4')
    open_ = np.ones((NX, NZ))
    for y in range(NY - 1, -1, -1):
        c = b[:, y, :]
        s[:, y, :] = np.where((c == AIR) | (c == LEAVES) | (c == WATER) | (c >= TORCH), open_, 0)
        open_ = np.where(c == AIR, open_, np.where((c == LEAVES) | (c == WATER), np.maximum(open_ - 1 / 15, 0),
                         np.where(c >= TORCH, open_, 0)))
    for _ in range(14):
        p = np.pad(s, 1)
        m = np.max([p[2:, 1:-1, 1:-1], p[:-2, 1:-1, 1:-1], p[1:-1, 2:, 1:-1], p[1:-1, :-2, 1:-1],
                    p[1:-1, 1:-1, 2:], p[1:-1, 1:-1, :-2]], 0) - 1 / 15
        s = np.where((b == AIR) | (b >= TORCH) | (b == WATER) | (b == LEAVES), np.maximum(s, m), s)
    return s


WORLD = '''
@group(0) @binding(0) var<storage, read> blocks: array<u32>;
@group(0) @binding(1) var<storage, read> sky_levels: array<f32>;
@group(0) @binding(2) var shadow_store: texture_2d<f32>;
@group(0) @binding(3) var reflection: texture_2d<f32>;
@group(0) @binding(4) var reflection_sampler: sampler;
@group(0) @binding(5) var opaque_color: texture_2d<f32>;
@group(0) @binding(6) var opaque_depth: texture_2d<f32>;
@group(0) @binding(7) var out_color: texture_storage_2d<rgba32float, write>;
@group(0) @binding(8) var out_depth: texture_storage_2d<r32float, write>;
const GRID = vec3<i32>(64, 40, 64);
fn block(p: vec3<i32>) -> u32 {
    if any(p < vec3<i32>(0)) || any(p >= GRID) { return 0u; }
    return blocks[(p.x * GRID.y + p.y) * GRID.z + p.z];
}
fn sky_at(p: vec3<i32>) -> f32 {
    if any(p < vec3<i32>(0)) || any(p >= GRID) { return 1.0; }
    return sky_levels[(p.x * GRID.y + p.y) * GRID.z + p.z];
}
fn speck(p: vec3<f32>) -> f32 { return fract(sin(dot(floor(p), vec3<f32>(12.9898, 78.233, 37.719))) * 43758.5453); }
struct Hit { t: f32, id: u32, cell: vec3<i32>, normal: vec3<f32> };
// Leaves have holes; water stops the ray only when asked to.
fn hole(p: vec3<f32>, id: u32) -> bool { return id == 6u && speck(p * 16.0 + 0.01) < 0.3; }
fn walk(o: vec3<f32>, d: vec3<f32>, wet: bool, reach: f32) -> Hit {
    var c = vec3<i32>(floor(o));
    let s = vec3<i32>(sign(d));
    let inv = 1.0 / max(abs(d), vec3<f32>(1e-7));
    var next = select(fract(o), 1.0 - fract(o), d > vec3<f32>(0.0)) * inv;
    var t = 0.0;
    var n = vec3<f32>(0.0);
    var last = block(c);
    for (var i = 0; i < 260 && t < reach; i++) {
        if next.x < next.y && next.x < next.z { t = next.x; next.x += inv.x; c.x += s.x; n = vec3<f32>(-f32(s.x), 0.0, 0.0); }
        else if next.y < next.z { t = next.y; next.y += inv.y; c.y += s.y; n = vec3<f32>(0.0, -f32(s.y), 0.0); }
        else { t = next.z; next.z += inv.z; c.z += s.z; n = vec3<f32>(0.0, 0.0, -f32(s.z)); }
        let id = block(c);
        if id != 0u && t < reach {
            if id == 8u { if wet && last != 8u { return Hit(t, id, c, n); } }
            else if !hole(o + d * (t + 1e-3), id) { return Hit(t, id, c, n); }
        }
        last = id;
        if any(c < vec3<i32>(-90)) || any(c > vec3<i32>(150)) { break; }
    }
    return Hit(1e9, 0u, c, n);
}
fn lamp_light(p: vec3<f32>) -> vec4<f32> {
    var best = 0.0; var c = vec3<f32>(0.0); var w = 0.0;
    for (var i = 0; i < LAMP_COUNT; i++) {
        let l = lamps[i]; let v = p - l.xyz; let d = abs(v.x) + abs(v.y) + abs(v.z);
        let level = max(l.w - d * 0.8, 0.0) / 15.0;
        best = max(best, level); c += lamp_colors[i] * level * level; w += level * level;
    }
    return vec4<f32>(c / max(w, 1e-4), best);
}
fn block_light_color(position: vec3<f32>) -> vec4<f32> { let l = lamp_light(position + frame.camera_position); return vec4<f32>(l.rgb, min(l.a * 2.0, 1.0)); }
fn albedo_of(id: u32, p: vec3<f32>, n: vec3<f32>) -> vec3<f32> {
    let q = p - n * 0.01;
    let v = 0.82 + 0.3 * speck(q * 16.0);
    var c = vec3<f32>(0.5);
    switch id {
        case 1u: { c = vec3<f32>(0.45, 0.65, 0.28); if n.y < 0.5 && fract(q.y) < 0.8 { c = vec3<f32>(0.52, 0.37, 0.26); } }
        case 2u: { c = vec3<f32>(0.52, 0.37, 0.26); }
        case 3u: { c = vec3<f32>(0.5, 0.5, 0.5); }
        case 4u: { c = vec3<f32>(0.86, 0.81, 0.64); }
        case 5u: { c = vec3<f32>(0.42, 0.33, 0.2) * (0.8 + 0.3 * step(0.5, fract(q.x * 4.0 + q.z * 4.0))); }
        case 6u: { c = vec3<f32>(0.28, 0.5, 0.18); }
        case 7u: { c = vec3<f32>(0.64, 0.51, 0.31) * (0.75 + 0.3 * step(0.1, fract(q.y * 4.0))); }
        case 8u: { c = vec3<f32>(0.2, 0.36, 0.8); }
        case 9u: { c = vec3<f32>(1.0, 0.85, 0.5); }
        case 10u: { c = vec3<f32>(0.5, 0.95, 1.0); }
        case 11u: { c = vec3<f32>(1.0, 0.25, 0.15); }
        default: {}
    }
    return c * v;
}
fn input_for(h: Hit, o: vec3<f32>, d: vec3<f32>, screen: vec2<f32>) -> MaterialInput {
    let p = o + d * h.t;
    let front = h.cell + vec3<i32>(h.normal);
    var sky = 0.0;
    // Smooth light: the four cells in front of the face nearest the point.
    let side = p + h.normal * 0.5 - 0.5; let f = fract(side); var total = 0.0;
    for (var i = 0; i < 8; i++) {
        let o8 = vec3<i32>(i & 1, (i >> 1u) & 1, i >> 2u); let c = vec3<i32>(floor(side + 1e-4)) + o8;
        let w3 = mix(1.0 - f, f, vec3<f32>(o8)); let w = w3.x * w3.y * w3.z;
        let id = block(c); if id == 0u || id == 6u || id >= 8u { sky += sky_at(c) * w; total += w; }
    }
    sky = select(sky_at(front), sky / total, total > 0.05);
    let lamp = lamp_light(p);
    var i: MaterialInput;
    i.albedo = vec4<f32>(to_linear(albedo_of(h.id, p, h.normal)), select(1.0, 0.7, h.id == 8u));
    i.tint = vec4<f32>(1.0);
    i.light = vec2<f32>(lamp.a, sky);
    let day = clamp(frame.sun_direction.y * 4.0 + 0.5, 0.0, 1.0);
    let lv = i.light / (4.0 - 3.0 * i.light);
    var lm = clamp(vec3<f32>(1.0, 0.88, 0.72) * lv.x * 1.3 + mix(vec3<f32>(0.18, 0.2, 0.32), vec3<f32>(1.0), day) * lv.y + 0.04, vec3<f32>(0.0), vec3<f32>(1.0));
    // The Brightness option at its middle.
    lm = mix(lm, 1.0 - pow(1.0 - lm, vec3<f32>(4.0)), 0.5);
    let shade = select(select(0.6, 0.8, abs(h.normal.z) > 0.5), select(0.5, 1.0, h.normal.y > 0.0), abs(h.normal.y) > 0.5);
    i.shade = pow(shade, 2.2); i.ao = 1.0;
    i.lightmap = to_linear(lm);
    i.lit_tint = to_linear(lm * shade); i.shaded_tint = vec4<f32>(vec3<f32>(i.shade), 1.0);
    i.position = p - frame.camera_position; i.normal = h.normal; i.screen = screen;
    i.translucent = h.id == 8u; i.fluid = select(0u, 1u, h.id == 8u);
    i.emission = select(0.0, 0.9, h.id >= 9u && h.id <= 11u);
    i.material = select(0u, 1u, h.id == 6u);
    return i;
}
fn ray(uv: vec2<f32>) -> vec3<f32> {
    let n = vec4<f32>(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, 0.5, 1.0);
    let v = frame.projection_inverse * n;
    return normalize((frame.view_inverse * vec4<f32>(v.xyz / v.w, 0.0)).xyz);
}
fn depth_of(t: f32, d: vec3<f32>) -> f32 {
    let c = frame.projection * (frame.view * vec4<f32>(d * t, 1.0)); return c.z / c.w;
}
fn vanilla_sky(d: vec3<f32>) -> vec3<f32> { return mix(frame.fog_color, frame.sky_color, smoothstep(0.0, 0.35, d.y)); }

@compute @workgroup_size(8, 8) fn shadow_main(@builtin(global_invocation_id) g: vec3<u32>) {
    let n = f32(SHADOW_RES); if f32(g.x) >= n || f32(g.y) >= n { return; }
    let uv = (vec2<f32>(g.xy) + 0.5) / n; let q = vec2<f32>(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0) * frame.shadow_distance;
    let o = SHADOW_X * q.x + SHADOW_Y * q.y + frame.light_direction * 100.0 + frame.camera_position;
    let h = walk(o, -frame.light_direction, false, 200.0);
    textureStore(out_color, g.xy, vec4<f32>(min(h.t / 200.0, 1.0)));
}
@compute @workgroup_size(8, 8) fn mirror_main(@builtin(global_invocation_id) g: vec3<u32>) {
    let size = vec2<f32>(textureDimensions(out_color)); if any(vec2<f32>(g.xy) >= size) { return; }
    var d = ray((vec2<f32>(g.xy) + 0.5) / size); d.y = -d.y;
    var o = frame.camera_position; o.y = 2.0 * frame.water_plane - o.y;
    // Start at the plane: what lies below it is cut away.
    let skip = max((frame.water_plane - o.y) / d.y, 0.0);
    if d.y <= 0.0 { textureStore(out_color, g.xy, vec4<f32>(vanilla_sky(d), 0.0)); return; }
    let h = walk(o + d * (skip + 0.01), d, false, 150.0);
    if h.id == 0u { textureStore(out_color, g.xy, vec4<f32>(vanilla_sky(d), 0.0)); return; }
    let i = input_for(h, o + d * (skip + 0.01), d, vec2<f32>(0.0));
    textureStore(out_color, g.xy, vec4<f32>(i.albedo.rgb * i.lit_tint, 1.0));
}
@compute @workgroup_size(8, 8) fn world_main(@builtin(global_invocation_id) g: vec3<u32>) {
    let size = frame.resolution; if any(vec2<f32>(g.xy) >= size) { return; }
    let uv = (vec2<f32>(g.xy) + 0.5) / size; let d = ray(uv); let o = frame.camera_position;
    let h = walk(o, d, WET, 200.0);
    var c = vec4<f32>(0.0); var z = 0.0;
    if WET {
        c = textureLoad(opaque_color, g.xy, 0); z = textureLoad(opaque_depth, g.xy, 0).r;
        if h.id == 8u { let s = material(input_for(h, o, d, uv)).color; c = vec4<f32>(mix(c.rgb, s.rgb, clamp(s.a, 0.0, 1.0)), 1.0); z = depth_of(h.t, d); }
    } else if h.id == 0u {
        var i: SkyInput; i.direction = d; i.color = vec4<f32>(vanilla_sky(d), 1.0); c = sky(i);
    } else {
        c = material(input_for(h, o, d, uv)).color; z = depth_of(h.t, d);
        c = vec4<f32>(mix(c.rgb, frame.fog_color, smoothstep(70.0, 130.0, h.t)), 1.0);
    }
    textureStore(out_color, g.xy, vec4<f32>(c.rgb, 1.0)); textureStore(out_depth, g.xy, vec4<f32>(z));
}
'''
INPUTS = '''
struct SkyInput { direction: vec3<f32>, color: vec4<f32> };
struct Surface { color: vec4<f32> };
struct MaterialInput { albedo: vec4<f32>, tint: vec4<f32>, shade: f32, ao: f32, light: vec2<f32>, lightmap: vec3<f32>,
  position: vec3<f32>, uv: vec2<f32>, translucent: bool, tags: u32, material: u32, screen: vec2<f32>, face: u32, fluid: u32,
  emission: f32, normal: vec3<f32>, colored_light: vec3<f32>, lit_tint: vec3<f32>, shaded_tint: vec4<f32> };
fn wgsl_shadow(uv: vec2<f32>, z: f32) -> f32 {
    let n = vec2<f32>(textureDimensions(shadow_store)); let q = uv * n - 0.5; let f = fract(q); let b = vec2<i32>(floor(q));
    var s: vec4<f32>;
    for (var i = 0; i < 4; i++) { s[i] = select(0.0, 1.0, z <= textureLoad(shadow_store, clamp(b + vec2<i32>(i & 1, i >> 1u), vec2<i32>(0), vec2<i32>(n) - 1), 0).r); }
    return mix(mix(s.x, s.y, f.x), mix(s.z, s.w, f.x), f.y);
}
fn shadow_position(p: vec3<f32>) -> vec3<f32> {
    let q = vec2<f32>(dot(p, SHADOW_X), dot(p, SHADOW_Y)) / frame.shadow_distance;
    return vec3<f32>(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5, (100.0 - dot(p, frame.light_direction)) / 200.0);
}
'''
POST = '''
struct PostInput { uv: vec2<f32>, pixel: vec2<f32>, color: vec4<f32>, depth: f32 };
@group(0) @binding(0) var scene_color: texture_2d<f32>;
@group(0) @binding(1) var scene_depth: texture_2d<f32>;
@group(0) @binding(2) var previous: texture_2d<f32>;
@group(0) @binding(3) var linear_sampler: sampler;
@group(0) @binding(4) var shadow_store: texture_2d<f32>;
@group(0) @binding(5) var out_color: texture_storage_2d<rgba32float, write>;
fn view_position(uv: vec2<f32>, depth: f32) -> vec3<f32> {
    let v = frame.projection_inverse * vec4<f32>(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, depth, 1.0);
    return (frame.view_inverse * vec4<f32>(v.xyz / v.w, 0.0)).xyz;
}
'''
POST_MAIN = '''
@compute @workgroup_size(8, 8) fn main(@builtin(global_invocation_id) g: vec3<u32>) {
    let size = vec2<f32>(textureDimensions(out_color)); if any(vec2<f32>(g.xy) >= size) { return; }
    var i: PostInput; i.pixel = vec2<f32>(g.xy) + 0.5; i.uv = i.pixel / size;
    i.color = textureSampleLevel(previous, linear_sampler, i.uv, 0.0);
    i.depth = textureLoad(scene_depth, vec2<i32>(i.uv * vec2<f32>(textureDimensions(scene_depth))), 0).r;
    textureStore(out_color, g.xy, post(i));
}
'''


def lit(v):
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, int): return str(v)
    if isinstance(v, float): return repr(float(v))
    v = np.asarray(v, float)
    if v.ndim == 2: return 'mat4x4<f32>(' + ','.join(repr(float(q)) for q in v.T.ravel()) + ')'
    return f'vec{len(v)}<f32>(' + ','.join(repr(float(q)) for q in v) + ')'


class Preview:
    def __init__(self, size=(960, 540), time='day', rain=0.0, eye=None, look=None, options=None, clock=3.0, uint=()):
        self.size, self.opt = size, {o['id']: o['default'] for o in man['options']}
        for k, v in (options or {}).items():
            assert k in self.opt, k
            self.opt[k] = type(self.opt[k])(v) if not isinstance(self.opt[k], bool) else str(v).lower() in ('true', '1')
        self.dev = wgpu.gpu.request_adapter_sync(power_preference='low-power').request_device_sync(
            required_features=['float32-filterable'])
        self.kind = {o['id']: o for o in man['options']}
        W, H = size
        cave = time == 'cave'
        eye = eye or ((19, 9.5, 10) if cave else (31, 17.5, 5))
        yaw, pitch = look or ((2, -14) if cave else (2, -14))
        yaw, pitch = math.radians(yaw), math.radians(pitch)
        f = np.array([-math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch)])
        r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f)
        view = np.eye(4); view[0, :3], view[1, :3], view[2, :3] = r, u, -f
        near, far, q = .05, 400., 1 / math.tan(math.radians(35))
        proj = np.zeros((4, 4)); proj[0, 0], proj[1, 1] = q * H / W, q
        proj[2, 2], proj[2, 3], proj[3, 2] = near / (far - near), near * far / (far - near), -1
        a = {'day': 55, 'cave': 55, 'evening': 11, 'night': 235}[time]
        a = math.radians(a); sun = np.array([math.cos(a), math.sin(a) * .95, math.sin(a) * .31]); sun /= np.linalg.norm(sun)
        light = sun if sun[1] > 0 else -sun
        sx = np.cross([0, 0, 1], light); sx /= np.linalg.norm(sx); sy = np.cross(light, sx)
        sky, fog = {'day': ((.21, .42, 1.), (.52, .68, 1.)), 'cave': ((.21, .42, 1.), (.52, .68, 1.)),
                    'evening': ((.12, .22, .55), (.55, .42, .4)), 'night': ((.0005, .001, .004), (.002, .003, .008))}[time]
        gray = np.array([.25, .28, .33]) * (0.02 if time == 'night' else 1)
        sky, fog = [np.array(c) * (1 - rain) + gray * rain for c in (sky, fog)]
        res = int(self.opt['shadow_resolution']); self.res = min(res, 2048)
        fields = dict(view=view, projection=proj, view_inverse=np.linalg.inv(view), projection_inverse=np.linalg.inv(proj),
            camera_position=np.array(eye, float), time=float(clock), sun_direction=sun, moon_direction=-sun, light_direction=light,
            sky_color=sky, fog_color=fog, rain=float(rain), wetness=float(rain), thunder=0.0, resolution=np.array(size, float),
            eye_light=np.array([0., 1.]), render_distance=160.0, far=far, dimension=0, water_plane=11.0,
            reflection_resolution=np.array([W // 2, H // 2], float), shadow_distance=48.0, shadow_resolution=float(self.res),
            shadow_distortion=0.0, shadow_center_texel=96.0 / self.res, luminance=np.array([.2126, .7152, .0722]), headroom=1.0, delta_time=0.016,
            night_vision=0.0, in_water=0.0, darkness=0.0, blindness=0.0)
        u32 = dict(eye_in=0, precipitation=1, has_shadow=int(self.on(man['shadow'].get('option'))), frame_index=7, hdr=0,
            has_reflection=int('reflection' in man and self.on(man['reflection'].get('option'))))
        ty = lambda v: 'i32' if isinstance(v, int) else 'f32' if isinstance(v, float) else \
            'mat4x4<f32>' if np.ndim(v) == 2 else f'vec{len(v)}<f32>'
        self.frame = 'struct Frame {' + ','.join(f'{k}: {ty(v)}' for k, v in fields.items()) + ',' + \
            ','.join(f'{k}: u32' for k in u32) + '};\nvar<private> frame: Frame = Frame(' + \
            ','.join(lit(v) for v in fields.values()) + ',' + ','.join(f'{v}u' for v in u32.values()) + ');\n' + \
            f'const SHADOW_X = {lit(sx)};\nconst SHADOW_Y = {lit(sy)};\nconst SHADOW_RES = {self.res};\n'
        b = scene(cave); where = np.argwhere(np.isin(b, list(LAMPS)))
        self.blocks, self.sky = b, sky_light(b)
        from fnmatch import fnmatch
        lamps, colors = [], []
        for x, y, z in where:
            name, level = LAMPS[int(b[x, y, z])]
            c = next((l['color'] for l in man.get('lights', []) if any(fnmatch(name, p) for p in l['blocks'])), (1, 1, 1))
            lamps.append(f'vec4<f32>({x}.5,{y}.5,{z}.5,{level}.0)'); colors.append(lit(np.array(c, float) ** 2.2))
        n = len(lamps)
        self.lamps = f'const LAMP_COUNT = {n};\nvar<private> lamps: array<vec4<f32>,{n}> = array<vec4<f32>,{n}>({",".join(lamps)});\n' \
            f'var<private> lamp_colors: array<vec3<f32>,{n}> = array<vec3<f32>,{n}>({",".join(colors)});\n'

    def on(self, option):
        if option is None: return True
        v = self.opt[option]
        o = next(o for o in man['options'] if o['id'] == option)
        return (o['values'].index(v) if o['type'] == 'choice' else float(v)) != 0

    def tex(self, w, h, fmt='rgba32float'):
        U = wgpu.TextureUsage
        return self.dev.create_texture(size=(w, h, 1), format=fmt, usage=U.STORAGE_BINDING | U.TEXTURE_BINDING | U.COPY_SRC)

    def run(self, code, entry, binds, w, h):
        code = re.sub(r'textureSampleCompareLevel\(shadow_map, shadow_sampler, ([^,]+), ', r'wgsl_shadow(\1, ', code)
        code = code.replace('textureLoad(scene_depth, vec2<i32>(', 'textureLoad(scene_depth, vec2<i32>(')
        code = re.sub(r'(textureLoad\((?:scene|opaque)_depth, (?:[^()]|\((?:[^()]|\([^()]*\))*\))*\))(?!\.r)', r'\1.r', code)
        consts = {}
        for name in re.findall(r'^override (\w+)', code, re.M):
            v, o = self.opt[name], next(o for o in man['options'] if o['id'] == name)
            consts[name] = o['values'].index(v) if o['type'] == 'choice' else float(v)
        used = {int(k): n for k, n in re.findall(r'@binding\((\d+)\) var(?:<[^>]*>)? (\w+)', code)}
        body = {k for k, n in used.items() if len(re.findall(rf'\b{n}\b', code)) > 1}
        for k in set(used) - body: code = re.sub(rf'@group\(0\) @binding\({k}\) var[^;]*;', '', code)
        mod = self.dev.create_shader_module(code=code)
        # Only what the entry point reaches is in the automatic layout, so ask for each binding by trying.
        ent = []
        S = wgpu.ShaderStage.COMPUTE
        lay = []
        for k in sorted(body):
            v = binds[used[k]]
            if isinstance(v, wgpu.GPUBuffer):
                lay.append(dict(binding=k, visibility=S, buffer=dict(type='read-only-storage'))); r = dict(buffer=v, offset=0, size=v.size)
            elif isinstance(v, wgpu.GPUSampler):
                lay.append(dict(binding=k, visibility=S, sampler=dict(type='filtering'))); r = v
            elif used[k].startswith('out_'):
                lay.append(dict(binding=k, visibility=S, storage_texture=dict(access='write-only', format=v.format))); r = v.create_view()
            else:
                lay.append(dict(binding=k, visibility=S, texture=dict(sample_type='float'))); r = v.create_view()
            ent.append(dict(binding=k, resource=r))
        bl = self.dev.create_bind_group_layout(entries=lay)
        pl = self.dev.create_compute_pipeline(layout=self.dev.create_pipeline_layout(bind_group_layouts=[bl]),
            compute=dict(module=mod, entry_point=entry, constants=consts))
        e = self.dev.create_command_encoder(); c = e.begin_compute_pass(); c.set_pipeline(pl)
        c.set_bind_group(0, self.dev.create_bind_group(layout=bl, entries=ent))
        c.dispatch_workgroups((w + 7) // 8, (h + 7) // 8); c.end(); self.dev.queue.submit([e.finish()])

    def pixels(self, t):
        w, h, _ = t.size
        n = 4 if 'rgba' in t.format else 1
        d = self.dev.queue.read_texture(dict(texture=t), dict(bytes_per_row=w * 4 * n), (w, h, 1))
        return np.frombuffer(d, 'f4').reshape(h, w, n).copy()

    def world(self):
        """The world's picture and depth before the post passes."""
        W, H = self.size; B = wgpu.BufferUsage
        buf = lambda a: self.dev.create_buffer_with_data(data=a.tobytes(), usage=B.STORAGE)
        self.sampler = self.dev.create_sampler(mag_filter='linear', min_filter='linear')
        blank, one = self.tex(1, 1), self.tex(1, 1, 'r32float')
        binds = dict(blocks=buf(self.blocks), sky_levels=buf(self.sky), shadow_store=one, reflection=blank,
            reflection_sampler=self.sampler, opaque_color=blank, opaque_depth=one)
        files = [*man['shared'], *man['material'].get('files', []), man['material']['file'], man['sky']['file']]
        src, seen = ''.join(read(f) + '\n' for f in files), set()
        src = re.sub(r'^override (\w+).*$', lambda m: '' if m[1] in seen else (seen.add(m[1]), m[0])[1], src, flags=re.M)
        base = self.frame + INPUTS + self.lamps + src + WORLD
        dry, wet = base + 'const WET = false;\n', base + 'const WET = true;\n'
        self.shadow = self.tex(self.res, self.res)
        spare = self.tex(1, 1, 'r32float')
        self.run(dry, 'shadow_main', {**binds, 'out_color': self.shadow, 'out_depth': spare}, self.res, self.res)
        binds['shadow_store'] = self.shadow
        mirror = self.tex(W // 2, H // 2)
        self.run(dry, 'mirror_main', {**binds, 'out_color': mirror, 'out_depth': spare}, W // 2, H // 2)
        binds['reflection'] = mirror
        oc, od = self.tex(W, H), self.tex(W, H, 'r32float')
        self.run(dry, 'world_main', {**binds, 'out_color': oc, 'out_depth': od}, W, H)
        c, d = self.tex(W, H), self.tex(W, H, 'r32float')
        self.run(wet, 'world_main', {**binds, 'opaque_color': oc, 'opaque_depth': od, 'out_color': c, 'out_depth': d}, W, H)
        return c, d

    def post(self, color, depth):
        W, H = self.size
        prev, named = color, {}
        for k, p in enumerate(man['post']):
            w, h = [max(1, int(v * p.get('scale', 1))) for v in (W, H)]
            on, out = self.on(p.get('option')), p.get('output')
            t = self.tex(w, h)
            if on:
                extra = ''.join(f'@group(0) @binding({32 + i}) var {n}: texture_2d<f32>;\n' for i, n in enumerate(named))
                code = self.frame + POST + extra + ''.join(read(f) + '\n' for f in [*man['shared'], *p.get('files', []), p['file']]) \
                    + INPUTS.split('fn wgsl_shadow')[0] * 0 + 'fn wgsl_shadow' + INPUTS.split('fn wgsl_shadow')[1] + POST_MAIN
                self.run(code, 'main', dict(scene_color=color, scene_depth=depth, previous=prev, linear_sampler=self.sampler,
                    shadow_store=self.shadow, out_color=t, **named), w, h)
            if out: named[out] = t
            elif on: prev = t
        return prev

    def image(self):
        return self.pixels(self.post(*self.world()))[..., :3]


def save(img, path):
    Image.fromarray((np.clip(img, 0, 1) ** (1 / 2.2) * 255 + .5).astype('u1')).save(path)


if __name__ == '__main__':
    a = argparse.ArgumentParser()
    a.add_argument('out'); a.add_argument('--time', default='day'); a.add_argument('--size', default='960x540')
    a.add_argument('--rain', type=float, default=0); a.add_argument('--set', nargs='*', default=[])
    a.add_argument('--eye'); a.add_argument('--look'); a.add_argument('--clock', type=float, default=3)
    a = a.parse_args(); nums = lambda s: tuple(float(v) for v in s.split(',')) if s else None
    p = Preview(tuple(int(v) for v in a.size.split('x')), a.time, a.rain, nums(a.eye), nums(a.look),
        dict(s.split('=') for s in a.set), a.clock)
    save(p.image(), a.out)
