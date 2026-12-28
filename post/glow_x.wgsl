// One direction of the glow's blur: each sample after the first reads two texels at once.
fn post(input: PostInput) -> vec4<f32> {
    let step = vec2<f32>(1.0, 0.0) / vec2<f32>(textureDimensions(glow_bright));
    var sum = textureSampleLevel(glow_bright, linear_sampler, input.uv, 0.0).rgb;
    var total = 1.0;
    for (var i = 0; i < 4; i++) {
        let o = f32(i) * 2.0 + 1.5;
        let w = 2.0 * exp(-o * o / 32.0);
        sum += textureSampleLevel(glow_bright, linear_sampler, input.uv + step * o, 0.0).rgb * w;
        sum += textureSampleLevel(glow_bright, linear_sampler, input.uv - step * o, 0.0).rgb * w;
        total += 2.0 * w;
    }
    return vec4<f32>(sum / total, 1.0);
}
