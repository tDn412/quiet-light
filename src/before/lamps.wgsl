// The colour of every lamp near the camera, spread through the blocks around it: one step outward a frame.
//
// 64 blocks a side, each cell the hue and strength of the light there in 3 x 10 bits. A cell belongs to a place in the
// world (its coordinates modulo 64), so nothing moves when the camera does. Two halves: one read, one written.
// It gives hue only: how bright a lamp is and where walls stop it is vanilla's light, so what leaks here does not show.
const WIDE: i32 = 64;

fn slot(w: vec3<i32>) -> u32 {
    let c = vec3<u32>(w & vec3<i32>(WIDE - 1));
    return c.x + c.y * 64u + c.z * 4096u;
}
fn unfold(v: u32) -> vec3<f32> {
    return vec3<f32>(f32(v & 1023u), f32((v >> 10u) & 1023u), f32((v >> 20u) & 1023u)) / 1023.0;
}

fn compute(input: ComputeInput) {
    if !input.in_bounds {
        return;
    }
    let first = frame.camera_block - vec3<i32>(WIDE / 2);
    // The place in the world this cell stands for now.
    let w = first + ((vec3<i32>(input.cell) - first) & vec3<i32>(WIDE - 1));
    let old = (frame.frame_index & 1u) * 262144u;
    var most = vec3<f32>(0.0);
    for (var i = 0; i < 6; i++) {
        // No store to a component picked at run time: DirectX's older compiler refuses it.
        let d = select(vec3<i32>(0), vec3<i32>(1 - 2 * (i & 1)), vec3<i32>(0, 1, 2) == vec3<i32>(i / 2));
        let q = w + d;
        if all(q >= first) && all(q < first + vec3<i32>(WIDE)) {
            most = max(most, unfold(lamps[old + slot(q)]));
        }
    }
    let b = block_at(block_cell(vec3<f32>(w - frame.camera_block) + vec3<f32>(0.5) - frame.camera_fraction));
    var c = most * 0.80;
    if b.fluid == BLOCK_FLUID_LAVA {
        c = max(c, vec3<f32>(1.0, 0.42, 0.13));
    } else if b.material >= 10u {
        c = max(c, gives(b.material));
    }
    let v = vec3<u32>(floor(min(c, vec3<f32>(1.0)) * 1023.0));
    lamps[262144u - old + slot(w)] = v.x | (v.y << 10u) | (v.z << 20u);
}
