// Pass 1 (linear light): exposure and white balance, before the look.
// Reference: docs/api/shaders-reference-0.2.md
override exposure: f32 = 0.0;      // stops
override temperature: f32 = 0.0;   // - cool ... + warm
override tint: f32 = 0.0;          // - green ... + magenta

fn post(input: PostInput) -> vec4<f32> {
    var c = max(input.color.rgb, vec3<f32>(0.0));

    // Exposure in linear light.
    c *= exp2(exposure);

    // White balance: warm pushes red up and blue down; tint trades green for magenta.
    let wb = vec3<f32>(1.0 + 0.20 * temperature,
                       1.0 - 0.12 * tint,
                       1.0 - 0.20 * temperature);
    c *= wb;

    return vec4<f32>(max(c, vec3<f32>(0.0)), 1.0);
}
