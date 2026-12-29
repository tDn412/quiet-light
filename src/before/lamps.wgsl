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

// What a block gives off, by its [[materials]] id: the entries from 10 on in pack.toml.
fn gives(m: u32) -> vec3<f32> {
    switch m {
        case 10u: { return vec3<f32>(1.0, 0.60, 0.26); }
        case 11u: { return vec3<f32>(0.12, 0.62, 1.0); }
        case 12u: { return vec3<f32>(0.34, 1.0, 0.36); }
        case 13u: { return vec3<f32>(1.0, 0.13, 0.07); }
        case 14u: { return vec3<f32>(1.0, 0.74, 0.40); }
        case 15u: { return vec3<f32>(0.46, 0.88, 1.0); }
        case 16u: { return vec3<f32>(0.42, 1.0, 0.50); }
        case 17u: { return vec3<f32>(1.0, 0.45, 0.82); }
        case 18u: { return vec3<f32>(0.58, 0.24, 1.0); }
        case 19u: { return vec3<f32>(0.86, 0.80, 1.0); }
        case 20u: { return vec3<f32>(0.14, 0.64, 0.82); }
        default: { return vec3<f32>(0.0); }
    }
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
        var d = vec3<i32>(0);
        d[i / 2] = 1 - 2 * (i & 1);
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
