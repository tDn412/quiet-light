// Light shafts: walks from the camera to the pixel and counts how much of the way is in the beam.
fn post(input: PostInput) -> vec4<f32> {
    let strength = beam_strength();
    if frame.has_shadow == 0u || strength <= 0.0 || frame.eye_in != 0u {
        return vec4<f32>(0.0);
    }
    let end = view_position(input.uv, max(input.depth, 1e-5));
    let dir = normalize(end);
    let reach = min(length(end), frame.shadow_distance * 0.7);
    // Each pixel starts at its own offset, which the next pass blurs away.
    let start = fract(52.9829189 * fract(dot(floor(input.pixel), vec2<f32>(0.06711056, 0.00583715))));
    var sum = 0.0;
    for (var i = 0; i < 12; i++) {
        let p = shadow_position(dir * reach * (f32(i) + start) / 12.0);
        sum += textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy, p.z);
    }
    // Shafts show most looking toward the light.
    let toward = 0.5 + 0.5 * dot(dir, frame.light_direction);
    let amount = sum / 12.0 * (reach / 64.0) * (0.12 + 0.88 * pow(toward, 5.0)) * strength;
    return vec4<f32>(beam_color() * amount * sky_level(), 1.0);
}
