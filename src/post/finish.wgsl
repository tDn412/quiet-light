// The last pass of the chain, all in one so that the picture is read and written once: smooth outlines, light shafts
// and glow. The look comes after it, in tonemap.wgsl.
override glow: f32 = 0.4;
//#if standard
override smooth_edges: bool = true;
override rays: f32 = 0.5;
//#else
override sharpness: f32 = 0.4;
//#end

fn post(input: PostInput) -> vec4<f32> {
//#if standard
    var c = input.color.rgb;
    if smooth_edges {
        c = softened(input);
    }
    c = max(c, vec3<f32>(0.0));
    if rays > 0.0 {
        // Between texels, so four reads average sixteen and hide the shafts' dither.
        let t = 1.0 / vec2<f32>(textureDimensions(shafts));
        let sum = textureSampleLevel(shafts, linear_sampler, input.uv + vec2<f32>(-t.x, -t.y), 0.0).rgb
            + textureSampleLevel(shafts, linear_sampler, input.uv + vec2<f32>(t.x, -t.y), 0.0).rgb
            + textureSampleLevel(shafts, linear_sampler, input.uv + vec2<f32>(-t.x, t.y), 0.0).rgb
            + textureSampleLevel(shafts, linear_sampler, input.uv + t, 0.0).rgb;
        c += sum * (0.25 * 0.30 * rays);
    }
    if glow > 0.0 {
        c += textureSampleLevel(glow_y, linear_sampler, input.uv, 0.0).rgb * glow;
    }
//#else
    // Gathering frames softens a little: sharpen it back, but never past the neighbours.
    let t = 1.0 / vec2<f32>(textureDimensions(gathered));
    let m = textureSampleLevel(gathered, linear_sampler, input.uv, 0.0).rgb;
    let n = textureSampleLevel(gathered, linear_sampler, input.uv - vec2<f32>(0.0, t.y), 0.0).rgb;
    let s = textureSampleLevel(gathered, linear_sampler, input.uv + vec2<f32>(0.0, t.y), 0.0).rgb;
    let w = textureSampleLevel(gathered, linear_sampler, input.uv - vec2<f32>(t.x, 0.0), 0.0).rgb;
    let e = textureSampleLevel(gathered, linear_sampler, input.uv + vec2<f32>(t.x, 0.0), 0.0).rgb;
    let lo = min(m, min(min(n, s), min(w, e)));
    let hi = max(m, max(max(n, s), max(w, e)));
    var c = clamp(m + (4.0 * m - n - s - w - e) * (0.25 * sharpness), lo, hi);
    if glow > 0.0 {
        c += (textureSampleLevel(glow_y, linear_sampler, input.uv, 0.0).rgb * 0.7 + textureSampleLevel(wide_y, linear_sampler, input.uv, 0.0).rgb * 0.6) * glow;
    }
//#end
    return vec4<f32>(c, 1.0);
}
