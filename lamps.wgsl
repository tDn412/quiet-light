// The coloured lamps placed near a point: rgb their colour, a how strongly they reach it (0: none).
//
// None here. Horizon has a grid of these colours (`block_light_color`), but a pack that reads it makes
// the game work the whole grid out again each time the player crosses 16 blocks, or a light near them
// changes, and hold the frame for it: 45 ms, felt as a hitch (measured with Horizon nightly 0ee5716).
// `tools/pack.sh lamps` packs a second version that does read it.
fn lamps_near(position: vec3<f32>) -> vec4<f32> {
    return vec4<f32>(0.0);
}
