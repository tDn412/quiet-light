// The wide glow: the narrow one blurred again with strides of four texels, one direction.
fn post(input: PostInput) -> vec4<f32> {
    let step = vec2<f32>(0.0, 1.0) * 4.0 / vec2<f32>(textureDimensions(wide_x));
    var sum = textureSampleLevel(wide_x, linear_sampler, input.uv, 0.0).rgb;
    var total = 1.0;
    for (var i = 1; i < 6; i++) {
        let w = exp(-f32(i * i) / 10.0);
        sum += textureSampleLevel(wide_x, linear_sampler, input.uv + step * f32(i), 0.0).rgb * w;
        sum += textureSampleLevel(wide_x, linear_sampler, input.uv - step * f32(i), 0.0).rgb * w;
        total += 2.0 * w;
    }
    return vec4<f32>(sum / total, 1.0);
}
