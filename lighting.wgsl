// Sun and moon light with shadows, shared by blocks (material.wgsl) and mobs (entity.wgsl).
//
// Vanilla's light has no direction. This splits it into the sky's share and the torches' share
// by the light levels, then remakes only the sky's share from a direct beam and a cool ambient.
// So a torch-lit wall keeps its light inside a shadow, and a cave looks the same day and night.
override shadows: bool = true;
override shadow_strength: f32 = 0.85;
override shadow_softness: f32 = 1.0;
override light_colour: f32 = 0.8;
override quality: u32 = 1u; // Low, Medium, High

// How much of the beam reaches a point, 0..1.
fn beam_visibility(position: vec3<f32>, normal: vec3<f32>) -> f32 {
    if !shadows || frame.has_shadow == 0u {
        return 1.0;
    }
    let away = length(position.xz) / max(frame.shadow_distance, 1.0);
    if away > 0.95 {
        return 1.0;
    }
    // Start off the surface, further where a texel covers more ground: stops a face shading itself.
    // The map is stretched toward its centre, so texels grow with the square of this away from it.
    let k = frame.shadow_distortion;
    let grow = 1.0 + away * k / (1.0 - k);
    let p = shadow_position(position + normal * min(0.03 + 1.6 * frame.shadow_center_texel * grow * grow, 0.4));
    if any(p < vec3<f32>(0.0)) || any(p > vec3<f32>(1.0)) {
        return 1.0;
    }
    let z = p.z - 0.0002;
    // Far off a soft edge is thinner than a pixel: one comparison looks the same as four.
    if quality == 0u || (away > 0.5 && quality == 1u) {
        return mix(textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy, z), 1.0, smoothstep(0.75, 0.95, away));
    }
    // Each comparison already blends two by two texels, so four of them cover four by four.
    let r = shadow_softness / frame.shadow_resolution;
    var lit = 0.25 * (textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(-r, -r), z)
        + textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(r, -r), z)
        + textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(-r, r), z)
        + textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(r, r), z));
    // A wider edge has gaps between them. Fill those in, but only on an edge: most of the world is
    // wholly lit or wholly shaded.
    if (shadow_softness > 1.0 || quality == 2u) && lit > 0.0 && lit < 1.0 {
        lit = lit * 4.0 / 9.0 + (textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy, z)
            + textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(-r, 0.0), z)
            + textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(r, 0.0), z)
            + textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(0.0, -r), z)
            + textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(0.0, r), z)) / 9.0;
    }
    return mix(lit, 1.0, smoothstep(0.75, 0.95, away));
}

// The colour of the lamps that reach a point: warm, or that of a light in a hand (its `[[lights]]`
// colour) and of the coloured lamps nearby (lamps.wgsl).
// `held` is the light of an item in a hand, `level` the block light here, 0..1. Only the hue changes: how bright a lamp is and where walls
// stop it stay vanilla's.
fn lamp_color(position: vec3<f32>, level: f32, held: vec3<f32>, lightmap: vec3<f32>) -> vec3<f32> {
    let warm = vec3<f32>(1.18, 0.95, 0.68);
    if light_colour <= 0.0 {
        return warm;
    }
    let near = lamps_near(position);
    let c = near.rgb * clamp(near.a, 0.0, 1.0) + held;
    let bright = dot(c, vec3<f32>(0.30, 0.50, 0.20));
    // Vanilla's lamp light is yellow already, the more so the dimmer: take that out, or blue turns green.
    let yellow = lightmap / max(max(lightmap.r, max(lightmap.g, lightmap.b)), 1e-4);
    let hue = min(min(c / max(bright, 1e-6), vec3<f32>(1.7)) / max(yellow, vec3<f32>(0.25)), vec3<f32>(3.0));
    // `near.a` falls with the square of the way to a coloured lamp, so its root falls as light levels
    // do. How much of the light here it accounts for tells the lamp's own light from that of a torch,
    // which has no entry: a torch stays warm beside a blue flame.
    let own = 0.8 * sqrt(clamp(near.a, 0.0, 1.0)) / max(level, 0.07);
    let known = max(smoothstep(0.2, 0.7, own), smoothstep(0.0, 0.12, max(held.r, max(held.g, held.b))));
    return mix(warm, hue, known * light_colour);
}

// What vanilla's lit colour is multiplied by. `facing` is how squarely the surface meets the beam.
fn relight(position: vec3<f32>, normal: vec3<f32>, facing: f32, light: vec2<f32>, held: vec3<f32>, lightmap: vec3<f32>) -> vec3<f32> {
    // Vanilla's brightness curve for a light level.
    let level = light / (4.0 - 3.0 * light);
    let sky = level.y * sky_level();
    let share = sky / max(sky + level.x, 1e-4);

    let strength = beam_strength() * shadow_strength;
    var beam = 0.0;
    if strength > 0.0 && share > 0.01 && facing > 0.0 {
        beam = beam_visibility(position, normal) * smoothstep(0.0, 0.25, facing) * (0.75 + 0.25 * facing);
    }
    let shaded = vec3<f32>(0.20, 0.27, 0.41);
    let lit = shaded * 0.5 + beam_color() * 1.1;
    let from_sky = mix(vec3<f32>(1.0), mix(shaded, lit, beam), strength);

    // Where no lamp shows, skip looking its colour up.
    if share > 0.98 {
        return from_sky;
    }
    return mix(lamp_color(position, light.x, held, lightmap), from_sky, share);
}
