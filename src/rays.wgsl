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
//#if super
    let there = hit.position + hit.normal * 0.02;
    l.around = sky_light() * (pow(level.y, 1.25) * f32(frame.dimension == 0)) + vec3<f32>(1.36, 0.94, 0.52) * (pow(level.x, 1.35) * 1.0 * lamp_light) + bounced(there, hit.normal) * bounce_light + vec3<f32>(0.01);
    let facing = dot(hit.normal, frame.light_direction);
    if facing > 0.0 && hit.light.y > 0.05 && frame.dimension == 0 {
        l.beam = beam_color() * (facing * select(1.0, 0.0, trace_any(there, frame.light_direction, 160.0)));
    }
//#else
    l.beam = beam_color() * (max(dot(hit.normal, frame.light_direction), 0.0) * smoothstep(0.86, 0.97, hit.light.y));
//#end
    return vec4<f32>(fogged(shine(base, hit.normal, l), hit.position, hit.light.y), 1.0);
}

//#if super
// How strongly a lamp of this level shines at a distance: vanilla's fall, one level a block, in this pack's curve.
fn lamp_power(level: f32, away: f32) -> f32 {
    let x = clamp((level - away) / 15.0, 0.0, 1.0);
    return pow(x / (4.0 - 3.0 * x), 1.35) * 1.15;
}
fn lamp_hue_of(color: vec3<f32>) -> vec3<f32> {
    let warm = vec3<f32>(1.36, 0.94, 0.52);
    let hue = min(color / max(luma(color), 1e-4), vec3<f32>(2.2));
    return mix(warm, hue, light_colour * step(1e-4, luma(color)));
}

const PICKS: i32 = 4;

// The light of the lamps around a point, each behind what stands in its way. The four that give most are looked at
// with a ray each; how much a ray may take away fades out toward the fifth, so nothing jumps where two trade places.
// w: how far to trust it. Where vanilla has light that no lamp in the list explains (lava, lamps far off), it falls to 0.
fn lamps_traced(position: vec3<f32>, normal: vec3<f32>, plant: bool, level: f32, held: vec3<f32>) -> vec4<f32> {
    var much: array<f32, 5>;
    var place: array<vec3<f32>, 5>;
    var light: array<vec3<f32>, 5>;
    var carried: array<bool, 5>;
    var all = vec3<f32>(0.0);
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
            color = lamp_hue_of(held);
        } else {
            let lamp = ray_light(ray_light_at(near.x + u32(i)));
            at = lamp.position;
            strength = lamp.level;
            color = lamp_hue_of(gives(lamp.material));
        }
        let to = at - position;
        let steps = abs(to.x) + abs(to.y) + abs(to.z);
        best = max(best, (strength - steps) / 15.0);
        let away = length(to);
        let power = lamp_power(strength, max(away - 0.5, 0.0));
        if power <= 0.0 {
            continue;
        }
        var angle = 0.65;
        if !plant {
            let c = dot(normal, to) / max(away, 1e-3);
            // Light from the side counts a little more than its angle says: a lamp stands on the ground it lights.
            angle = smoothstep(-0.02, 0.10, c) * (0.38 + 0.62 * max(c, 0.0));
        }
        let give = color * (power * angle);
        let m = power * angle;
        if m <= 0.0 {
            continue;
        }
        all += give;
        // Keep the five strongest, strongest first.
        var k = 4;
        if m > much[4] {
            while k > 0 && much[max(k - 1, 0)] < m {
                much[k] = much[k - 1];
                place[k] = place[k - 1];
                light[k] = light[k - 1];
                carried[k] = carried[k - 1];
                k--;
            }
            much[k] = m;
            place[k] = at;
            light[k] = give;
            carried[k] = mine;
        }
    }
    let start = position + normal * (0.01 + 0.0006 * length(position));
    for (var k = 0; k < PICKS; k++) {
        if much[k] <= 0.002 {
            break;
        }
        // A flame is about a quarter of a block wide: the edge of its shadow is soft.
        let spot = disc((k * 3 + i32(grain * 61.0)) % 8, 8) * 0.13;
        let to = place[k] + vec3<f32>(spot.x, spot.x * 0.4 - spot.y * 0.6, spot.y) - start;
        let away = length(to);
        let way = to / max(away, 1e-3);
        // Up to where the lamp's own block begins.
        let long = away - select(0.52, 0.1, carried[k]) / max(abs(way.x), max(abs(way.y), abs(way.z))) - 0.02;
        if long > 0.02 && trace_any_layers(start, way, long, select(RAY_SOLID | RAY_ENTITY, RAY_SOLID, carried[k] || !mob_shadows)) {
            all -= light[k] * sat1(3.0 * (much[k] - much[4]) / much[k]);
        }
    }
    let trust = (1.0 - smoothstep(0.07, 0.22, level - best)) * (1.0 - smoothstep(48.0, 60.0, length(position)));
    return vec4<f32>(max(all, vec3<f32>(0.0)), trust);
}
//#end
