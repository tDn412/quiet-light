"""Checks src/vertex.wgsl: roots stay put, the halves of a tall plant stay joined, nothing moves far,
and other blocks do not move at all. Needs wgpu and numpy."""
import os, re, sys
import numpy as np, wgpu
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
src = open(os.path.join(ROOT, 'src', 'vertex.wgsl')).read()
N = 4096
code = '''
struct Frame { camera_position: vec3<f32>, time: f32, rain: f32, thunder: f32, dimension: i32 };
struct VertexInput { position: vec3<f32>, uv: vec2<f32>, material: u32 };
var<private> frame: Frame;
@group(0) @binding(0) var<storage, read> corners: array<vec4<f32>>;
@group(0) @binding(1) var<storage, read_write> moved: array<vec4<f32>>;
''' + src + '''
@compute @workgroup_size(64) fn main(@builtin(global_invocation_id) g: vec3<u32>) {
    let c = corners[g.x];
    frame.camera_position = vec3<f32>(5000.0, 70.0, -3000.0); frame.time = c.w; frame.rain = 1.0; frame.thunder = 1.0;
    // For each corner: a leaf, a plant's root and tip, both halves of a tall plant where they meet, its tip, stone.
    let kinds = array<vec2<f32>, 8>(vec2(1.0, 0.0), vec2(1.0, 1.0), vec2(2.0, 1.0), vec2(2.0, 0.0),
        vec2(3.0, 0.0), vec2(4.0, 1.0), vec2(4.0, 0.0), vec2(0.0, 0.0));
    for (var i = 0u; i < 8u; i++) {
        var k = kinds;
        let v = vertex(VertexInput(c.xyz, vec2<f32>(0.0, k[i].y), u32(k[i].x)));
        moved[g.x * 8u + i] = vec4<f32>(v - c.xyz, 0.0);
    }
}'''
dev = wgpu.gpu.request_adapter_sync(power_preference='low-power').request_device_sync()
rng = np.random.default_rng(2)
c = np.concatenate([rng.uniform(-30, 30, (N, 3)), rng.uniform(0, 3600, (N, 1))], 1).astype('f4')
B = wgpu.BufferUsage
a = dev.create_buffer_with_data(data=c.tobytes(), usage=B.STORAGE)
b = dev.create_buffer(size=N * 128, usage=B.STORAGE | B.COPY_SRC)
pl = dev.create_compute_pipeline(layout='auto', compute=dict(module=dev.create_shader_module(code=code), entry_point='main', constants={'wind': 2.0}))
bg = dev.create_bind_group(layout=pl.get_bind_group_layout(0), entries=[dict(binding=i, resource=dict(buffer=x, offset=0, size=x.size)) for i, x in enumerate((a, b))])
e = dev.create_command_encoder(); p = e.begin_compute_pass(); p.set_pipeline(pl); p.set_bind_group(0, bg)
p.dispatch_workgroups(N // 64); p.end(); dev.queue.submit([e.finish()])
m = np.frombuffer(dev.queue.read_buffer(b), 'f4').reshape(N, 8, 4)[..., :3]
far = np.linalg.norm(m, axis=-1).max(0)
checks = {'leaves that share a corner stay together': np.array_equal(m[:, 0], m[:, 1]),
          'roots stay put': far[2] == 0, 'stone does not move': far[7] == 0,
          'tall plants stay joined': np.array_equal(m[:, 4], m[:, 5]),
          'plants do move': far[3] > 0.02, 'even a tall tip in a storm at full wind moves under 0.6 blocks': far.max() < 0.6}
for k, ok in checks.items(): print('PASS' if ok else 'FAIL', k)
print('  farthest, in blocks: leaf %.3f, plant %.3f, tall %.3f' % (far[0], far[3], far[6]))
sys.exit(not all(checks.values()))
