// Ray traced light for blocks and water (the RT edition). Without ray tracing in the graphics card every caller
// falls back to what Ultra does.

override mob_shadows: bool = true;

// How much of the sun a point sees: one ray to a random spot of its disc, 0 or 1. The frames gather it (post/gather.wgsl).
fn trace_sun(position: vec3<f32>, normal: vec3<f32>, lift: f32) -> f32 {
    let spot = disc(i32(grain * 61.0) % 8, 8) * 0.014 * shadow_softness;
    let l = frame.light_direction;
    let side = normalize(cross(l, vec3<f32>(0.0, 0.31, 0.95)));
    let way = normalize(l + side * spot.x + cross(l, side) * spot.y);
    // `lift` blocks toward the light: past the leaf or the plant itself, which the wind moves and the rays don't see move.
    let start = position + normal * (0.006 + 0.0006 * length(position)) + l * lift;
    return select(1.0, 0.0, trace_any_layers(start, way, 160.0, select(RAY_SOLID, RAY_SOLID | RAY_ENTITY, mob_shadows)));
}

// What the water mirrors in direction `way`: rgb its light, a whether anything is there.
fn trace_mirror(position: vec3<f32>, way: vec3<f32>) -> vec4<f32> {
    let hit = trace_layers(position + vec3<f32>(0.0, 0.01, 0.0), way, 192.0, RAY_SOLID | RAY_ENTITY);
    if hit.distance < 0.0 {
        return vec4<f32>(0.0);
    }
    let base = hit.albedo.rgb * hit.shaded_tint.rgb;
    if hit.emission > 0.0 {
        return vec4<f32>(fogged(hit.albedo.rgb * (0.4 + 1.6 * hit.emission), hit.position, hit.light.y), 1.0);
    }
    let level = light_curve(hit.light);
    var l: Lit;
    l.around = (sky_light() + beam_color() * 0.085) * pow(level.y, 1.25) + vec3<f32>(1.36, 0.94, 0.52) * (pow(level.x, 1.35) * 1.15 * lamp_light) + vec3<f32>(0.01);
    l.beam = beam_color() * (max(dot(hit.normal, frame.light_direction), 0.0) * smoothstep(0.86, 0.97, hit.light.y));
    return vec4<f32>(fogged(shine(base, hit.normal, l), hit.position, hit.light.y), 1.0);
}
