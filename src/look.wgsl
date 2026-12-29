// The look: from the scene's light to the display. Tone curve, then contrast, vibrance and saturation.
override exposure: f32 = 0.0;      // stops
override temperature: f32 = 0.0;   // - cool ... + warm
override contrast: f32 = 1.06;
override vibrance: f32 = 0.22;
override saturation: f32 = 1.10;

// Straight up to `start`, then bending toward `top`, which it nears but never reaches.
fn shoulder(x: f32, top: f32, start: f32) -> f32 {
    let d = top - start;
    return select(x, top - d * d / max(x + d - start, 1e-5), x > start);
}

// Linear light in, display gamma out (1 is paper white; above only where the display goes there).
fn look(scene: vec3<f32>, headroom: f32) -> vec3<f32> {
    let c = scene * (exp2(exposure) * vec3<f32>(1.0 + 0.20 * temperature, 1.0, 1.0 - 0.20 * temperature));
    // Bright colours bend in two ways at once: all channels together keep the hue, each alone goes to white.
    let peak = max(c.r, max(c.g, c.b));
    var t = c;
    let start = 0.58;
    if peak > start {
        let each = vec3<f32>(shoulder(c.r, headroom, start), shoulder(c.g, headroom, start), shoulder(c.b, headroom, start));
        let whole = c * (shoulder(peak, headroom, start) / peak);
        let far = sat1((peak - start) / (12.0 * headroom - start));
        t = mix(whole, each, 0.28 + 0.50 * far * (2.0 - far));
    }
    let top = max(1.0, headroom);
    var g = to_display(t / top);
    // An S around the middle that leaves black and white where they are.
    let s = g * g * (vec3<f32>(3.0) - 2.0 * g);
    g = mix(g, s, (contrast - 1.0) * 2.0);
    let mx = max(g.r, max(g.g, g.b));
    let mn = min(g.r, min(g.g, g.b));
    let dull = 1.0 - (mx - mn) / max(mx, 1e-4);
    g = mix(vec3<f32>(luma(g)), g, saturation * (1.0 + vibrance * dull));
    return clamp(g, vec3<f32>(0.0), vec3<f32>(1.0)) * pow(top, 1.0 / 2.2);
}
