// Keeps what is brighter than most of the picture, for the glow. The sky counts for less.
fn post(input: PostInput) -> vec4<f32> {
//#if standard
    let t = 1.0 / vec2<f32>(textureDimensions(scene_color));
//#else
    let t = 1.0 / vec2<f32>(textureDimensions(gathered));
//#end
    var sum = vec3<f32>(0.0);
    for (var i = 0; i < 4; i++) {
        let o = vec2<f32>(f32(i & 1) * 2.0 - 1.0, f32(i >> 1u) * 2.0 - 1.0) * t;
//#if standard
        let c = min(textureSampleLevel(scene_color, linear_sampler, input.uv + o, 0.0).rgb, vec3<f32>(6.0));
//#else
        let c = min(textureSampleLevel(gathered, linear_sampler, input.uv + o, 0.0).rgb, vec3<f32>(6.0));
//#end
        sum += c * smoothstep(0.85, 1.5, max(c.r, max(c.g, c.b)));
    }
    return vec4<f32>(sum * 0.25 * select(1.0, 0.12, input.depth == 0.0), 1.0);
}
