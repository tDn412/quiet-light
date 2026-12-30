// Lays contact darkness and light shafts over the picture, before the frames are gathered (gather.wgsl).
override contact_darkness: f32 = 0.8;
override rays: f32 = 0.5;

fn post(input: PostInput) -> vec4<f32> {
    var c = with_other_sky(max(input.color.rgb, vec3<f32>(0.0)), input.uv, input.depth);
    // Past 96 blocks contact.wgsl finds nothing.
    if contact_darkness > 0.0 && input.depth > 0.0 && frame.projection[3][2] < 96.0 * (input.depth + frame.projection[2][2]) {
        // Half size: only the texels on this pixel's own surface count.
        let size = vec2<f32>(textureDimensions(contact));
        let lo = floor(input.uv * size) - vec2<f32>(1.0);
        var sum = 0.0;
        var total = 1e-4;
        for (var i = 0; i < 9; i++) {
            let at = lo + vec2<f32>(f32(i % 3), f32(i / 3));
            let v = textureLoad(contact, clamp(vec2<i32>(at), vec2<i32>(0), vec2<i32>(size) - vec2<i32>(1)), 0).rg;
            let w = exp(-abs(v.g / input.depth - 1.0) * 40.0);
            sum += v.r * w;
            total += w;
        }
        // What shines, and what the air hides, has no dark corners.
        let bright = smoothstep(0.8, 2.5, max(c.r, max(c.g, c.b)));
        c *= 1.0 - sum / total * contact_darkness * 0.75 * (1.0 - bright) * (1.0 - vanilla_fog(view_position(input.uv, input.depth)));
    }
    if rays > 0.0 {
        c += textureSampleLevel(shafts, linear_sampler, input.uv, 0.0).rgb * (0.30 * rays);
    }
    return vec4<f32>(c, 1.0);
}
