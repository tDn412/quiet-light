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

var<private> plain_light: vec3<f32>; // the Nether's and the End's own light, for what a mirror shows there

// What a mirror shows in direction `way`: rgb its light, a whether anything is there.
fn trace_mirror(position: vec3<f32>, way: vec3<f32>) -> vec4<f32> {
    let hit = trace_layers(position + vec3<f32>(0.0, 0.01, 0.0), way, 192.0, RAY_SOLID | RAY_ENTITY);
    if hit.distance < 0.0 {
        return vec4<f32>(0.0);
    }
    let base = hit.albedo.rgb * hit.shaded_tint.rgb;
    if hit.emission > 0.0 {
        return vec4<f32>(fogged(hit.albedo.rgb * (0.4 + 1.6 * hit.emission), hit.position, hit.light.y), 1.0);
    }
    // Crossed plants are lit as if from above, as in material.wgsl.
    let m = abs(hit.normal);
    let plant = !hit.entity && max(m.x, max(m.y, m.z)) < 0.9;
    let normal = select(hit.normal, vec3<f32>(0.0, 1.0, 0.0), plant);
    let facing = select(max(dot(normal, frame.light_direction), 0.0), 0.30 + 0.55 * sat1(frame.light_direction.y), plant);
    let level = light_curve(hit.light);
    let there = hit.position + hit.normal * 0.02;
    var l: Lit;
//#if super
    let lamp = lamp_color(vec3<f32>(0.0), there + hit.normal * 0.5) * (lamp_strength(level.x) * 0.87 * lamp_light);
    l.around = land_sky() * pow(level.y, 1.25) + lamp + vec3<f32>(0.01);
//#else
    let lamp = vec3<f32>(1.36, 0.94, 0.52) * (lamp_strength(level.x) * lamp_light);
    l.around = (land_sky() + land_beam() * 0.085) * pow(level.y, 1.25) + lamp + vec3<f32>(0.01);
//#end
    if frame.dimension != 0 {
        // As `light_at` does it, with the light vanilla has where the mirror is.
        let plain = other_light(plain_light, hit.position, normal);
        l.around = mix(plain, max(plain * 0.45, lamp), smoothstep(0.0, 0.6, level.x) * 0.75);
    }
//#if super
    l.around += bounced(there, normal).rgb * bounce_light;
    if facing > 0.0 && hit.light.y > 0.05 && frame.dimension == 0 {
        l.beam = land_beam() * facing;
        if shadows {
            // From past the plant's own blades, as in trace_sun.
            let beyond = there + frame.light_direction * select(0.0, 0.6, plant);
            l.beam *= select(1.0, 0.0, trace_any(beyond, frame.light_direction, 160.0));
        }
    }
//#else
    if facing > 0.0 && hit.light.y > 0.02 && frame.dimension == 0 {
        l.beam = land_beam() * (facing * map_visibility(hit.position, normal, hit.light.y));
    }
//#end
    if frame.dimension == 0 {
        l.around = max(l.around, vec3<f32>(0.62, 0.66, 0.72) * frame.night_vision);
    }
    return vec4<f32>(fogged(shine(base, normal, l), hit.position, hit.light.y), 1.0);
}

//#if super
// How strongly a lamp of this level shines at a distance: vanilla's fall, one level a block, in this pack's curve.
fn lamp_power(level: f32, away: f32) -> f32 {
    let x = clamp((level - away) / 15.0, 0.0, 1.0);
    return lamp_strength(x / (4.0 - 3.0 * x));
}
fn lamp_hue_of(color: vec3<f32>) -> vec3<f32> {
    let warm = vec3<f32>(1.36, 0.94, 0.52);
    let hue = min(color / max(luma(color), 1e-4), vec3<f32>(2.2));
    return mix(warm, hue, light_colour * step(1e-4, luma(color)));
}

const PICKS: i32 = 4;

// The light of the lamps around a point, each behind what stands in its way. As in vanilla the strongest rules and the
// rest add little: ten lanterns are not ten times as bright. The four that give most get a ray each; what a ray counts for
// fades out toward the fifth, so little changes where two trade places. Lamps past the fourth are taken to be as hidden as those.
// w: how far to trust it. Where vanilla has light that no lamp in the list explains (lava, lamps far off), it falls to 0.
fn lamps_traced(position: vec3<f32>, normal: vec3<f32>, plant: bool, level: f32, held: vec3<f32>) -> vec4<f32> {
    var much: array<f32, 5>;
    var place: array<vec3<f32>, 5>;
    var hue: array<vec3<f32>, 5>;
    var carried: array<bool, 5>;
    var all = 0.0;
    var best = 0.0;
    let near = ray_lights_near(position + normal * 0.1);
    let count = i32(min(near.y, 24u));
    let total = count + i32(frame.dynamic_light_count);
    for (var i = 0; i < total; i++) {
        var at: vec3<f32>;
        var strength: f32;
        var color: vec3<f32>;
        let mine = i >= count;
        if mine {
            let d = frame.dynamic_lights[i - count];
            at = d.xyz;
            strength = d.w;
            color = held;
        } else {
            let lamp = ray_light(ray_light_at(near.x + u32(i)));
            at = lamp.position;
            strength = lamp.level;
            color = gives(lamp.material);
        }
        let to = at - position;
        let steps = abs(to.x) + abs(to.y) + abs(to.z);
        best = max(best, (strength - steps) / 15.0);
        let away = length(to);
        var angle = 0.8;
        if !plant {
            let c = dot(normal, to) / max(away, 1e-3);
            // Light from the side counts for more than its angle says: a lamp stands on the ground it lights.
            angle = smoothstep(-0.02, 0.10, c) * (0.60 + 0.50 * max(c, 0.0));
        }
        // Between vanilla's count of blocks, which makes diamonds of light, and the true distance.
        let m = lamp_power(strength, max(mix(away, steps, 0.4) - 0.5, 0.0)) * angle;
        if m <= 0.0 {
            continue;
        }
        all += m;
        // Keep the five strongest, strongest first.
        if m > much[4] {
            var k = 4;
            while k > 0 && much[max(k - 1, 0)] < m {
                much[k] = much[k - 1];
                place[k] = place[k - 1];
                hue[k] = hue[k - 1];
                carried[k] = carried[k - 1];
                k--;
            }
            much[k] = m;
            place[k] = at;
            hue[k] = color;
            carried[k] = mine;
        }
    }
    let start = position + normal * (0.01 + 0.0006 * length(position));
    var seen = vec3<f32>(0.0);
    var asked = 0.0;
    for (var k = 0; k < PICKS; k++) {
        if much[k] <= 0.002 {
            break;
        }
        // Squared: the strongest lamp also has the most say in the colour.
        let part = (much[k] - 0.9 * much[4]) * much[k];
        asked += part;
        // A flame is about a quarter of a block wide: the edge of its shadow is soft.
        let spot = disc((k * 3 + i32(grain * 61.0)) % 8, 8) * 0.13;
        let to = place[k] + vec3<f32>(spot.x, spot.x * 0.4 - spot.y * 0.6, spot.y) - start;
        let away = length(to);
        let way = to / max(away, 1e-3);
        // Up to where the lamp's own block begins, counted from its middle: half a block and the spot's 0.13.
        let long = away - select(0.66, 0.1, carried[k]) / max(abs(way.x), max(abs(way.y), abs(way.z))) - 0.02;
        if long <= 0.02 || !trace_any_layers(start, way, long, select(RAY_SOLID | RAY_ENTITY, RAY_SOLID, carried[k] || !mob_shadows)) {
            seen += lamp_hue_of(hue[k]) * part;
        }
    }
    let light = seen * (min(all, 1.3 * much[0]) / max(asked, 1e-7));
    let trust = (1.0 - smoothstep(0.07, 0.22, level - best)) * (1.0 - smoothstep(48.0, 60.0, length(position)));
    return vec4<f32>(light, trust);
}
//#end
