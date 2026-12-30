// Light thrown back by what stands around: a grid of probes, one a block, 128x64x128 about the camera (from Ultra up).
//
// A probe belongs to a place in the world (its coordinates modulo the grid's size) and is 20 numbers: the light that
// arrives on each of six faces (+x -x +y -y +z -z), three 9-bit mantissas and an exponent; the place it was made for;
// how often it was worked out (from bit 8 on, how many rays met the open sky in the round under way, and from bit 16 on in
// the last whole one); then six sums of the round under way and the six of the last whole round (before/probes.wgsl). It
// holds bounced light, in Ultra and RT also TRACED_SKY of the sky's; the rest comes from lighting.wgsl.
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
    // The power of two straight from its bits.
    return vec3<f32>(f32(v & 511u), f32((v >> 9u) & 511u), f32((v >> 18u) & 511u)) * (bitcast<f32>(((v >> 27u) + 111u) << 23u) / 511.0);
}

//#if super
//#else
// What the blocks around look like, learned from the finished picture (post/learn.wgsl), since the grid of blocks holds no
// colours. Five numbers a cell: the place it is of, and the colours of the block's top and of its sides; then the place
// again, and the lamp and sky light in the cell where it is the open one before a face.
// How much of the sky's light the rays find instead of vanilla's level, which goes round every corner.
const TRACED_SKY: f32 = 0.80;

fn seen_slot(w: vec3<i32>) -> u32 {
    return (u32(w.x & 127) + u32(w.y & 63) * 128u + u32(w.z & 127) * 8192u) * 5u;
}
// Nine bits a channel, and how many looks it is the mean of.
fn seen_colour(v: u32) -> vec3<f32> {
    let c = vec3<f32>(f32(v & 511u), f32((v >> 9u) & 511u), f32((v >> 18u) & 511u)) / 511.0;
    return c * c;
}
//#end
