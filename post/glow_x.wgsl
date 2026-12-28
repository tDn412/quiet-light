// One direction of the glow's blur.
fn post(input: PostInput) -> vec4<f32> {
    let step = vec2<f32>(1.0, 0.0) / vec2<f32>(textureDimensions(glow_bright));
    var sum = vec3<f32>(0.0);
    var total = 0.0;
    for (var i = -6; i <= 6; i++) {
        let w = exp(-f32(i * i) / 14.0);
        sum += textureSampleLevel(glow_bright, linear_sampler, input.uv + step * f32(i) * 1.5, 0.0).rgb * w;
        total += w;
    }
    return vec4<f32>(sum / total, 1.0);
}
