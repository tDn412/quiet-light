// The last pass, all in one so the picture is read and written once: smooths outlines
// (smooth_edges.wgsl), adds the glow and the light shafts, then exposure and white balance in linear light, then the look: contrast, vibrance,
// saturation, grain and a vignette.
//
// The picture is linear light and can be brighter than vanilla white (1.0). A look is
// written for display values in 0..1, so a brighter pixel is scaled down by its
// brightest channel, graded, and scaled back up. Scaling all channels together keeps
// the hue, so saturation acts on bright light too, and highlights are never boosted.
// With every slider at its neutral value the pass returns its input.
override smooth_edges: bool = true;
override glow: f32 = 0.4;
override rays: f32 = 0.5;
override quality: u32 = 1u;        // Low, Medium, High
override exposure: f32 = 0.0;      // stops
override temperature: f32 = 0.0;   // - cool ... + warm
override tint: f32 = 0.0;          // - green ... + magenta
override contrast: f32 = 1.08;
override vibrance: f32 = 0.15;
override saturation: f32 = 1.05;
override vignette: f32 = 0.25;
override grain: f32 = 0.0;

fn post(input: PostInput) -> vec4<f32> {
    var lin = input.color.rgb;
    if smooth_edges {
        lin = softened(input);
    }
    lin = max(lin, vec3<f32>(0.0));
    if glow > 0.0 {
        lin += textureSampleLevel(glow_y, linear_sampler, input.uv, 0.0).rgb * glow;
    }
    if rays > 0.0 && quality > 0u {
        // Between texels, so four reads average sixteen and hide the shafts' dither.
        let t = 1.0 / vec2<f32>(textureDimensions(shafts));
        let sum = textureSampleLevel(shafts, linear_sampler, input.uv + vec2<f32>(-t.x, -t.y), 0.0).rgb
            + textureSampleLevel(shafts, linear_sampler, input.uv + vec2<f32>(t.x, -t.y), 0.0).rgb
            + textureSampleLevel(shafts, linear_sampler, input.uv + vec2<f32>(-t.x, t.y), 0.0).rgb
            + textureSampleLevel(shafts, linear_sampler, input.uv + t, 0.0).rgb;
        lin += sum * 0.25 * rays * 0.28;
    }
    // Warm pushes red up and blue down; tint trades green for magenta.
    lin *= exp2(exposure) * vec3<f32>(1.0 + 0.20 * temperature, 1.0 - 0.12 * tint, 1.0 - 0.20 * temperature);

    let peak = max(1.0, max(lin.r, max(lin.g, lin.b)));
    var g = to_display(lin / peak);

    // Contrast around mid grey.
    g = max((g - vec3<f32>(0.5)) * contrast + vec3<f32>(0.5), vec3<f32>(0.0));

    // Vibrance: lifts dull colours more than already vivid ones.
    let mx = max(g.r, max(g.g, g.b));
    let mn = min(g.r, min(g.g, g.b));
    let sat = (mx - mn) / max(mx, 1e-5);
    g = mix(vec3<f32>(lum_display(g)), g, 1.0 + vibrance * (1.0 - sat));

    // Overall saturation.
    g = mix(vec3<f32>(lum_display(g)), g, saturation);

    // Grain, in display values so dark areas get no more of it than bright ones.
    // The offset jumps every frame, so the pattern flickers instead of sliding.
    if grain > 0.0 {
        let jump = vec2<f32>(47.0, 17.0) * f32(frame.frame_index % 64u);
        g += vec3<f32>((hash12(input.pixel + jump) - 0.5) * grain * 0.06);
    }

    var c = to_linear(clamp(g, vec3<f32>(0.0), vec3<f32>(1.0))) * peak;

    // Vignette: darkens the corners.
    if vignette > 0.0 {
        let aspect = vec2<f32>(frame.resolution.x / frame.resolution.y, 1.0);
        let d = length((input.uv - vec2<f32>(0.5)) * aspect) / length(aspect * 0.5);
        c *= 1.0 - smoothstep(0.55, 1.15, d) * vignette;
    }

    return vec4<f32>(c, 1.0);
}
