// The last pass of the chain, all in one so that the picture is read and written once: smooth outlines, light shafts
// and glow. The look comes after it, in tonemap.wgsl.
override glow: f32 = 0.4;
//#if standard
override smooth_edges: bool = true;
override rays: f32 = 0.5;
override contact_darkness: f32 = 0.8;
//#else
override sharpness: f32 = 0.4;
//#end

fn post(input: PostInput) -> vec4<f32> {
//#if standard
    var c = input.color.rgb;
    if smooth_edges {
        c = softened(input);
    }
    c = with_other_sky(max(c, vec3<f32>(0.0)), input.uv, input.depth);
    // Past 96 blocks contact.wgsl finds nothing.
    if contact_darkness > 0.0 && input.depth > 0.0 && frame.projection[3][2] < 96.0 * (input.depth + frame.projection[2][2]) {
        // Quarter size, in a pattern of four by four: all sixteen, but only those on this pixel's own surface.
        let size = vec2<i32>(textureDimensions(contact));
        let lo = vec2<i32>(floor(input.uv * vec2<f32>(size) - vec2<f32>(1.5)));
        var sum = 0.0;
        var total = 1e-4;
        // First four reads between the texels, each the mean of four. Where the depth of all is about this pixel's, as on
        // most of the picture, that is enough.
        let t = 1.0 / vec2<f32>(size);
        let corner = (vec2<f32>(lo) + vec2<f32>(1.0)) * t;
        let a = textureSampleLevel(contact, linear_sampler, corner, 0.0).rgb;
        let b = textureSampleLevel(contact, linear_sampler, corner + vec2<f32>(2.0 * t.x, 0.0), 0.0).rgb;
        let d = textureSampleLevel(contact, linear_sampler, corner + vec2<f32>(0.0, 2.0 * t.y), 0.0).rgb;
        let e = textureSampleLevel(contact, linear_sampler, corner + 2.0 * t, 0.0).rgb;
        let off = abs(vec4<f32>(a.g, b.g, d.g, e.g) / input.depth - vec4<f32>(1.0));
        if max(max(off.x, off.y), max(off.z, off.w)) < 0.012 {
            sum = a.r + b.r + d.r + e.r;
            total = 4.0;
        } else {
            for (var i = 0; i < 16; i++) {
                let v = textureLoad(contact, clamp(lo + vec2<i32>(i & 3, i >> 2u), vec2<i32>(0), size - vec2<i32>(1)), 0).rg;
                let w = max(1.0 - abs(v.g / input.depth - 1.0) * 14.0, 0.0);
                sum += v.r * w;
                total += w;
            }
        }
        if sum > 0.0 {
            let bright = smoothstep(0.8, 2.5, max(c.r, max(c.g, c.b)));
            c *= 1.0 - sum / total * contact_darkness * 0.75 * (1.0 - bright) * (1.0 - vanilla_fog(view_position(input.uv, input.depth)));
        }
    }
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
