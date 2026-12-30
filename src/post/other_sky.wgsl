// What lies behind everything in the Nether and the End. Horizon asks a pack for a sky only in the Overworld, so it is
// painted here, where nothing solid was drawn.
// The End's sky: a torn band of violet and teal light, and stars.
fn end_lights(d: vec3<f32>) -> vec3<f32> {
    let wide = textureSampleLevel(puffs, puffs_sampler, d * 0.23 + vec3<f32>(0.5), 0.0);
    let fine = textureSampleLevel(puffs, puffs_sampler, d * 0.71 + wide.rgb * 0.18, 0.0);
    let band = exp(-sq(dot(d, vec3<f32>(0.36, 0.66, 0.66)) * 2.3 + (wide.g - 0.5) * 1.3));
    let much = band * smoothstep(0.25, 0.95, fine.r * 0.6 + wide.r * 0.5);
    let hue = mix(vec3<f32>(0.34, 0.10, 0.62), vec3<f32>(0.05, 0.42, 0.46), smoothstep(0.35, 0.70, fine.g));
    let flash = frame.end_flash * pow(max(dot(d, frame.end_flash_direction), 0.0), 8.0);
    return vec3<f32>(0.30, 0.18, 0.50) * flash + hue * (much * 0.55) + star_light(d) * (0.7 * stars);
}

// The picture with that sky under it. What glass and particles laid over Minecraft's flat colour stays on top.
fn with_other_sky(c: vec3<f32>, uv: vec2<f32>, depth: f32) -> vec3<f32> {
    if depth > 0.0 || !is_other() || frame.eye_in != 0u || frame.blindness > 0.0 || frame.darkness > 0.0 {
        return c;
    }
    let d = normalize(view_position(uv, 1e-5));
    var behind = other_sky(d);
    var flat_colour = frame.fog_color;
    if frame.dimension == 1 {
        behind += end_lights(d);
        flat_colour = max(flat_colour, vec3<f32>(0.03));
    }
    return behind + max(c - flat_colour, vec3<f32>(0.0));
}
