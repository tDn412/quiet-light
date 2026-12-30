"""Checks src/before/probes.wgsl as Ultra has it: rays through a small made-up world of blocks. Open ground gets the sky's
light, a shut room gets none, a red wall reddens what is beside it, and walking about changes nothing.
Needs wgpu and numpy. Shadows and the picture itself are checked by looking."""
import os, re, sys
import numpy as np, wgpu
import build
SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src')
read = lambda f: build.cut(open(os.path.join(SRC, f)).read(), 'ultra', f)
gi, probes = read('gi_places.wgsl'), read('before/probes.wgsl')
# The game's shadow map is not here: a walk through the blocks toward the light stands in for it.
probes, n = re.subn(r'fn beam_at\(.*?\n}\n', '''fn beam_at(there: vec3<f32>, normal: vec3<f32>, open: f32) -> vec3<f32> {
    for (var i = 1; i < 260; i++) {
        if stops(block_at(block_cell(there + normal * 0.01 + frame.light_direction * (f32(i) * 0.2)))) { return vec3<f32>(0.0); }
    }
    return vec3<f32>(1.0);
}
''', probes, flags=re.S)
assert n == 1, 'beam_at not found'
# The processor is slow: only the cells near the camera, where the checks look.
probes, n = re.subn(r'vec2<i32>\(54\)', 'vec2<i32>(20)', probes)
assert n == 1, 'reach not found'
SKY, BEAM, TRACED = np.array([.4, .5, .7]), np.array([2.4, 2.1, 1.6]), float(re.search(r'TRACED_SKY: f32 = ([\d.]+)', gi).group(1))
CODE = '''
struct Frame { light_direction: vec3<f32>, frame_index: u32, eye_light_smooth: vec2<f32>, shadow_center_texel: f32, shadow_distance: f32,
    camera_block: vec3<i32>, dimension: i32, camera_fraction: vec3<f32>, shadow_distortion: f32, camera_position: vec3<f32>, has_shadow: u32, time: f32, eye_in: u32, blindness: f32, darkness: f32, darkness_factor: f32, moon_direction: vec3<f32>, sun_direction: vec3<f32> };
struct Given { block: vec4<i32>, corner: vec4<f32>, light: vec4<f32> };
struct ComputeInput { cell: vec3<u32>, local: u32, size: vec3<u32>, in_bounds: bool };
struct GridBlock { material: u32, fluid: u32, fluid_level: u32, filled: bool };
const BLOCK_FLUID_NONE = 0u; const BLOCK_FLUID_WATER = 1u; const BLOCK_FLUID_LAVA = 2u; const BLOCK_FLUID_OTHER = 3u;
var<private> frame: Frame;
@group(0) @binding(0) var<uniform> given: Given;
@group(0) @binding(1) var block_ids: texture_3d<u32>;
@group(0) @binding(2) var<storage, read_write> probes: array<u32>;
@group(0) @binding(3) var<storage, read> seen: array<u32>;
@group(0) @binding(4) var<storage, read> lamps: array<u32>;
var<private> block_grid: vec4<f32>;
fn block_cell(p: vec3<f32>) -> vec3<i32> { return vec3<i32>(floor(p - block_grid.xyz)); }
fn block_at(cell: vec3<i32>) -> GridBlock {
    if any(cell < vec3<i32>(0)) || any(cell > vec3<i32>(127)) { return GridBlock(0u, 0u, 0u, false); }
    let v = textureLoad(block_ids, cell, 0).r;
    return GridBlock(v & 0xffffu, (v >> 20u) & 3u, (v >> 16u) & 15u, (v & 0x400000u) != 0u);
}
fn land_sky() -> vec3<f32> { return vec3<f32>(%s); }
fn land_beam() -> vec3<f32> { return vec3<f32>(%s); }
fn cloud_shade(position: vec3<f32>) -> f32 { return 1.0; }
''' % (', '.join(map(str, SKY)), ', '.join(map(str, BEAM))) + read('common.wgsl') + gi + probes + '''
@compute @workgroup_size(4, 4, 4) fn main(@builtin(global_invocation_id) g: vec3<u32>) {
    frame.camera_block = given.block.xyz; frame.frame_index = u32(given.block.w); frame.camera_fraction = vec3<f32>(0.3, 0.6, 0.8);
    frame.camera_position = vec3<f32>(given.block.xyz) + frame.camera_fraction; frame.light_direction = given.light.xyz;
    frame.eye_light_smooth = vec2<f32>(0.0, given.light.w); block_grid = given.corner;
    compute(ComputeInput(g, 0u, vec3<u32>(128u, 64u, 16u), true));
}'''
dev = wgpu.gpu.request_adapter_sync(force_fallback_adapter=True).request_device_sync(required_limits={'max-storage-buffer-binding-size': 1 << 27, 'max-buffer-size': 1 << 27})
U, T = wgpu.BufferUsage, wgpu.TextureUsage
pipe = dev.create_compute_pipeline(layout='auto', compute=dict(module=dev.create_shader_module(code=CODE), entry_point='main'))
FILLED = 1 << 22
bad = []


def check(name, ok, note=''):
    print('PASS' if ok else 'FAIL', name, note)
    if not ok:
        bad.append(name)


class World:
    """`blocks(x, y, z)` tells which world cells are filled, by whole arrays; `colours` {(x, y, z): linear rgb} are learned."""
    def __init__(self, blocks, colours={}, ids=lambda x, y, z: 0):
        self.blocks, self.ids, self.frame = blocks, ids, 0
        self.probes = dev.create_buffer(size=83886080, usage=U.STORAGE | U.COPY_SRC)
        self.lamps = dev.create_buffer(size=2097152, usage=U.STORAGE)
        s = np.zeros(5 << 20, 'u4')
        for (x, y, z), c in colours.items():
            at = ((x & 127) + (y & 63) * 128 + (z & 127) * 8192) * 5
            v = np.round(np.sqrt(c) * 511).astype(int)
            s[at] = place(x, y, z); s[at + 1] = s[at + 2] = v[0] | v[1] << 9 | v[2] << 18 | 31 << 27
        self.seen = dev.create_buffer_with_data(data=s.tobytes(), usage=U.STORAGE)

    def walk(self, camera, rounds, daylight=1.0, sun=(0.3, 0.9, 0.316)):
        corner = (np.array(camera) - 64) // 16 * 16
        x, y, z = (np.arange(128) + corner[i] for i in range(3))
        grid = np.where(self.blocks(x[None, None, :], y[None, :, None], z[:, None, None]) & np.ones((128,) * 3, bool), FILLED | self.ids(x[None, None, :], y[None, :, None], z[:, None, None]), 0).astype('u4')
        tex = dev.create_texture(size=(128,) * 3, dimension='3d', format='r32uint', usage=T.TEXTURE_BINDING | T.COPY_DST)
        dev.queue.write_texture(dict(texture=tex), grid.tobytes(), dict(bytes_per_row=512, rows_per_image=128), (128,) * 3)
        sun = np.array(sun) / np.linalg.norm(sun); e = dev.create_command_encoder()
        for _ in range(64 * rounds):
            u = np.array([*camera, self.frame], 'i4').tobytes() + np.array([*(corner - np.array(camera) - (.3, .6, .8)), 1.0, *sun, daylight], 'f4').tobytes()
            u = dev.create_buffer_with_data(data=u, usage=U.UNIFORM)
            group = dev.create_bind_group(layout=pipe.get_bind_group_layout(0), entries=[dict(binding=0, resource=dict(buffer=u, offset=0, size=48)), dict(binding=1, resource=tex.create_view())]
                                          + [dict(binding=i + 2, resource=dict(buffer=b, offset=0, size=b.size)) for i, b in enumerate((self.probes, self.seen, self.lamps))])
            p = e.begin_compute_pass(); p.set_pipeline(pipe); p.set_bind_group(0, group); p.dispatch_workgroups(32, 16, 4); p.end(); self.frame += 1
        dev.queue.submit([e.finish()])
        self.all = np.frombuffer(dev.queue.read_buffer(self.probes), 'u4').reshape(-1, 20)
        return self

    def at(self, x, y, z):
        """The light on the six faces of a probe, +x -x +y -y +z -z; None where there is no probe."""
        v = self.all[(x & 127) + (y & 63) * 128 + (z & 127) * 8192]
        if v[0] == 0xffffffff or v[6] != place(x, y, z):
            return None
        v = v[:6].astype(int)
        return np.stack([v & 511, v >> 9 & 511, v >> 18 & 511], 1) * (2.0 ** ((v >> 27) - 16) / 511)[:, None]


def place(x, y, z):
    return ((x >> 7 & 1023) | (y >> 6 & 1023) << 10 | (z >> 7 & 1023) << 20) + 1


CAM = (1000, 70, -1000)
ground = lambda x, y, z: y < 64
plain = World(ground).walk(CAM, 2)
v = plain.at(1005, 64, -995)
check('open ground gets the whole sky', np.allclose(v[2], SKY * TRACED, rtol=.06), f'{(v[2] / (SKY * TRACED)).round(2)} of it')
check('a wall in the open gets half the sky, and what the ground throws up', .4 < v[0][2] / (SKY[2] * TRACED) < 1.3 and v[3].min() > .05, f'side {v[0].round(2)}, from below {v[3].round(2)}')
check('no probe inside a block, none high in the air', plain.at(1005, 60, -995) is None and plain.at(1005, 90, -995) is None)

inside = lambda x, y, z: (abs(x - 1000) < 5) & (y > 63) & (y < 69) & (abs(z + 1000) < 5)
hill = lambda x, y, z: (y < 90) & ~inside(x, y, z)
v = World(hill).walk((1000, 66, -1000), 2).at(1002, 65, -998)
check('a shut room in a hill stays black', v is not None and v.max() < 1e-3, f'brightest {v.max():.5f}')
cave = lambda x, y, z: (y < 64) | (y > 110) | (y < 0)
v = World(cave).walk(CAM, 1, daylight=0.0).at(1005, 64, -995)
check('a cave wider than the rays reach gets no daylight', v[2].max() < 1e-3, f'{v[2].max():.5f}')

lit = lambda x, y, z: (y < 71) & ~inside(x, y, z) & ~((abs(x - 1000) < 3) & (abs(z + 1000) < 3) & (y > 63))
red = {(995, y, z): np.array([.6, .03, .03]) for y in range(64, 69) for z in range(-1005, -994)}
room = World(lit, red).walk((1000, 66, -1000), 3)
red_side, plain_side = room.at(996, 66, -1000)[1], room.at(1004, 66, -1000)[0]
check('a red wall reddens the light that comes from it', red_side[0] / red_side[2] > 2 * plain_side[0] / plain_side[2],
      f'red to blue {red_side[0] / red_side[2]:.2f}, from the plain wall {plain_side[0] / plain_side[2]:.2f}')
dark = World(lit, red).walk((1000, 66, -1000), 3, sun=(0.99, 0.02, 0.1))
v, w = room.at(1004, 66, -1000)[1], dark.at(1004, 66, -1000)[1]
check('the sun through the roof lights the walls it does not reach', v[0] > 1.5 * w[0], f'{v.round(3)}, {w.round(3)} by a sun that stays outside')

roofed = lambda x, y, z: lit(x, y, z) | (y == 70)
glass = lambda x, y, z: np.where((y == 70) & (abs(x - 1000) < 3) & (abs(z + 1000) < 3), 114, 0)
u = World(roofed, ids=glass).walk((1000, 66, -1000), 2, sun=(0.99, 0.02, 0.1)).at(1000, 64, -1000)[2]
v = World(lit).walk((1000, 66, -1000), 2, sun=(0.99, 0.02, 0.1)).at(1000, 64, -1000)[2]
check('a roof of red glass lets red light in', .5 * v[0] < u[0] <= 1.01 * v[0] and u[2] < .5 * v[2], f'{u.round(3)}, open {v.round(3)}')

# Walk 40 blocks off and see the same light as one who was there from the start.
steps = lambda x, y, z: y < 64 + (x // 9 % 3) + (z // 7 % 2)
a, b = World(steps).walk(CAM, 1).walk((1040, 70, -1023), 3), World(steps).walk((1040, 70, -1023), 3)
worst, count = 0, 0
for x in range(1025, 1056, 3):
    for z in range(-1038, -1008, 3):
        p, q = a.at(x, 67, z), b.at(x, 67, z)
        assert (p is None) == (q is None)
        if p is not None:
            worst, count = max(worst, np.abs(p - q).max() / SKY.max()), count + 1
check('walking about leaves the light of a place alone', count > 20 and worst < .03, f'{count} places, worst {worst:.3f}')
# What lies past the reach is forgotten, not kept for the way back.
check('a place left behind is forgotten', a.at(985, 67, -1000) is None and World(steps).walk(CAM, 1).at(990, 67, -1000) is not None)
sys.exit(bool(bad))
