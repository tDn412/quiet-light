// Light thrown back by what stands around: a grid of probes, one a block, 128x64x128 about the camera (Super Ultra).
//
// A probe belongs to a place in the world (its coordinates modulo the grid's size) and is 20 numbers: the light that
// arrives on each of six faces (+x -x +y -y +z -z), three 9-bit mantissas and an exponent; the place it was made for;
// how often it was worked out; then six sums of the round under way and the six of the last whole round (before/probes.wgsl). It holds bounced light alone: the sky's, the sun's and the lamps' own come from lighting.wgsl.
const PROBE_NONE: u32 = 0xffffffffu; // inside a block: no light to tell of

fn probe_slot(w: vec3<i32>) -> u32 {
    return (u32(w.x & 127) + u32(w.y & 63) * 128u + u32(w.z & 127) * 8192u) * 20u;
}
// Which stretch of the world the numbers in a slot are from; never 0.
fn probe_place(w: vec3<i32>) -> u32 {
    let g = vec3<u32>((w >> vec3<u32>(7u, 6u, 7u)) & vec3<i32>(1023));
    return (g.x | (g.y << 10u) | (g.z << 20u)) + 1u;
}
fn fold(c: vec3<f32>) -> u32 {
    let top = max(c.r, max(c.g, c.b));
    if !(top > 1e-5) {
        return 0u;
    }
    let e = clamp(ceil(log2(top)) + 16.0, 0.0, 30.0);
    let m = vec3<u32>(clamp(round(c * exp2(16.0 - e) * 511.0), vec3<f32>(0.0), vec3<f32>(511.0)));
    return m.x | (m.y << 9u) | (m.z << 18u) | (u32(e) << 27u);
}
fn spread_out(v: u32) -> vec3<f32> {
    return vec3<f32>(f32(v & 511u), f32((v >> 9u) & 511u), f32((v >> 18u) & 511u)) * (exp2(f32(v >> 27u) - 16.0) / 511.0);
}

// The bounced light on a surface at a camera-relative point; nothing past the grid.
fn bounced(position: vec3<f32>, normal: vec3<f32>) -> vec3<f32> {
    let far = abs(position);
    let fade = (1.0 - smoothstep(48.0, 61.0, max(far.x, far.z))) * (1.0 - smoothstep(22.0, 29.0, far.y));
    if fade <= 0.0 {
        return vec3<f32>(0.0);
    }
    // Half a block out from a block's face lies the middle of the cell before it.
    let q = position + normal * 0.5 + frame.camera_fraction - vec3<f32>(0.5);
    let lo = floor(q);
    let f = q - lo;
    let w = frame.camera_block + vec3<i32>(lo);
    let share = normal * normal;
    var sum = vec3<f32>(0.0);
    var total = 0.0;
    for (var i = 0; i < 8; i++) {
        let o = vec3<i32>(i & 1, (i >> 1u) & 1, i >> 2u);
        let part = select(vec3<f32>(1.0) - f, f, o == vec3<i32>(1));
        // Never quite nothing: in the middle of a floor tile a fence stands on, the cells beside it still count.
        let much = max(part.x * part.y * part.z, 0.0005);
        let at = probe_slot(w + o);
        if probes[at] == PROBE_NONE || probes[at + 6u] != probe_place(w + o) {
            continue;
        }
        var c = vec3<f32>(0.0);
        if share.x > 0.01 {
            c += spread_out(probes[at + select(1u, 0u, normal.x > 0.0)]) * share.x;
        }
        if share.y > 0.01 {
            c += spread_out(probes[at + select(3u, 2u, normal.y > 0.0)]) * share.y;
        }
        if share.z > 0.01 {
            c += spread_out(probes[at + select(5u, 4u, normal.z > 0.0)]) * share.z;
        }
        sum += c * much;
        total += much;
    }
    return sum / max(total, 0.0005) * fade;
}
