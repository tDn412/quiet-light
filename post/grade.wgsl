// Pass 2: the look: contrast, vibrance, saturation, grain and a vignette.
//
// The input is linear light and can be brighter than vanilla white (1.0). A look is
// written for display values in 0..1, so a brighter pixel is scaled down by its
// brightest channel, graded, and scaled back up. Scaling all channels together keeps
// the hue, so saturation acts on bright light too, and highlights are never boosted.
// With every slider at its neutral value the pass returns its input.
override contrast: f32 = 1.08;
override vibrance: f32 = 0.15;
override saturation: f32 = 1.05;
override vignette: f32 = 0.25;
override grain: f32 = 0.0;

fn post(input: PostInput) -> vec4<f32> {
    let lin = max(input.color.rgb, vec3<f32>(0.0));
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
