// Adds the glow and the light shafts, then exposure and white balance, all in linear light.
override glow: f32 = 0.4;
override rays: f32 = 0.5;
override exposure: f32 = 0.0;      // stops
override temperature: f32 = 0.0;   // - cool ... + warm
override tint: f32 = 0.0;          // - green ... + magenta

fn post(input: PostInput) -> vec4<f32> {
    var c = max(input.color.rgb, vec3<f32>(0.0));

    if glow > 0.0 {
        c += textureSampleLevel(glow_y, linear_sampler, input.uv, 0.0).rgb * glow;
    }
    if rays > 0.0 {
        let t = 1.0 / vec2<f32>(textureDimensions(shafts));
        var sum = vec3<f32>(0.0);
        for (var i = 0; i < 9; i++) {
            let o = vec2<f32>(f32(i % 3) - 1.0, f32(i / 3) - 1.0) * 1.5;
            sum += textureSampleLevel(shafts, linear_sampler, input.uv + o * t, 0.0).rgb;
        }
        c += sum / 9.0 * rays * 0.28;
    }

    // Exposure in linear light.
    c *= exp2(exposure);

    // White balance: warm pushes red up and blue down; tint trades green for magenta.
    let wb = vec3<f32>(1.0 + 0.20 * temperature,
                       1.0 - 0.12 * tint,
                       1.0 - 0.20 * temperature);
    c *= wb;

    return vec4<f32>(max(c, vec3<f32>(0.0)), 1.0);
}
