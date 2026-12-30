// The light on a surface, shared by blocks (material.wgsl) and mobs (entity.wgsl).
//
// In the Overworld it is made anew: sun or moon with shadows, the sky's own light, lamps, and a little that is
// always there. Elsewhere it is vanilla's light with warmer lamps.
override shadows: bool = true;
override shadow_softness: f32 = 1.0;
override light_colour: f32 = 0.8;
override lamp_light: f32 = 1.0;

//#if ultra rt
// Set by each stage before it asks for light.
var<private> grain: f32 = 0.5;     // a number of this pixel and this frame, 0..1
//#end
//#if rt
var<private> sun_seen: f32 = -1.0; // what a ray to the sun found, or -1 where none was sent
//#end
//#if ultra rt
override bounce_light: f32 = 1.0;
//#end
//#if super
//#else
//#if ultra rt
var<private> by_face: bool = true; // whether `shine` will shade this light by vanilla's rule; mobs have a shade of their own
//#end
//#end
//#if super
var<private> lamps_seen: vec4<f32> = vec4<f32>(0.0); // lamplight found by rays (rays.wgsl), and how far to trust it
//#end

//#if ultra rt
// Point `i` of `n` spread evenly over a disc of radius 1, turned by `grain`.
fn disc(i: i32, n: i32) -> vec2<f32> {
    let a = f32(i) * 2.399963 + grain * 2.0 * PI;
    return vec2<f32>(cos(a), sin(a)) * sqrt((f32(i) + 0.5) / f32(n));
}

// A shadow whose edge widens with the distance to what casts it, as the sun's does. `p`: the place in the map;
// `texels`: how many texels a block covers there; `slope`: how fast the surface runs away from the light.
fn soft_shadow(p: vec3<f32>, texels: f32, slope: f32) -> f32 {
    let size = frame.shadow_resolution;
    let deep = 2.0 * frame.shadow_distance + 740.0; // blocks from one end of the map's depth to the other
    let search = clamp(0.9 * shadow_softness * texels, 1.5, 24.0) / size;
    var sum = 0.0;
    var found = 0.0;
    let first = vec2<f32>(cos(grain * 2.0 * PI), sin(grain * 2.0 * PI));
    var turn = first;
    for (var i = 0; i < 7; i++) {
        let q = p.xy + turn * (sqrt((f32(i) + 0.5) / 7.0) * search * f32(min(i, 1)));
        turn = next_turn(turn);
        let z = textureLoad(shadow_map, clamp(vec2<i32>(q * size), vec2<i32>(0), vec2<i32>(i32(size) - 1)), 0);
        if z < p.z - 0.0002 - 0.9 * slope / deep * f32(min(i, 1)) {
            sum += z;
            found += 1.0;
        }
    }
    if found == 0.0 {
        return 1.0;
    }
    let gap = (p.z - sum / found) * deep;
    let wide = clamp(gap * 0.035 * shadow_softness, 0.0, 0.9 * shadow_softness); // blocks
    let r = max(wide * texels, 0.9);
    let z = p.z - 0.0002 - r / max(texels, 1e-3) * slope / deep;
    var lit = 0.0;
    turn = first;
    for (var i = 0; i < 8; i++) {
        lit += textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + turn * (sqrt((f32(i) + 0.5) / 8.0) * r / size), z);
        turn = next_turn(turn);
    }
    return lit * 0.125;
}
//#end

//#if standard
// As Ultra's soft_shadow, sharp at the foot of what casts it and wider away from it, but with the same points at every
// pixel: nothing gathers frames here, so chance would show as grain.
fn still_shadow(p: vec3<f32>, texels: f32, slope: f32) -> f32 {
    let size = frame.shadow_resolution;
    let deep = 2.0 * frame.shadow_distance + 740.0;
    let search = clamp(0.35 * shadow_softness * texels, 1.0, 3.5);
    let apart = i32(round(search));
    let middle = clamp(vec2<i32>(p.xy * size), vec2<i32>(apart), vec2<i32>(i32(size) - 1 - apart));
    let rise = search / max(texels, 1e-3) * slope / deep;
    var sum = 0.0;
    var found = 0.0;
    for (var i = 0; i < 9; i++) {
        let o = vec2<i32>(i % 3 - 1, i / 3 - 1);
        let z = textureLoad(shadow_map, middle + o * apart, 0);
        if z < p.z - 0.0002 - sqrt(f32(o.x * o.x + o.y * o.y)) * rise {
            sum += z;
            found += 1.0;
        }
    }
    if found == 0.0 {
        return 1.0;
    }
    // Hidden all around: no edge is near.
    if found > 8.5 {
        return 0.0;
    }
    let gap = (p.z - sum / found) * deep;
    let r = clamp(gap * 0.030 * shadow_softness * texels, 0.7, max(search, 0.7));
    let z = p.z - 0.0002 - r / max(texels, 1e-3) * slope / deep;
    var lit = 0.0;
    var turn = vec2<f32>(1.0, 0.0);
    for (var i = 0; i < 12; i++) {
        lit += textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + turn * (sqrt((f32(i) + 0.5) / 12.0) * r / size), z);
        turn = next_turn(turn);
    }
    return lit / 12.0;
}
//#end

//#if standard ultra
var<private> in_map: vec3<f32> = vec3<f32>(-1.0); // where the last point asked about lies in the shadow map
//#end

// How much of the beam reaches a point by the shadow map, 0..1.
fn map_visibility(position: vec3<f32>, normal: vec3<f32>, open: f32) -> f32 {
    // Past the shadow map's reach: what stands in full sky light stands in the sun.
    let guess = smoothstep(0.86, 0.97, open);
    if !shadows || frame.has_shadow == 0u {
        return guess;
    }
    let away = length(position.xz) / max(frame.shadow_distance, 1.0);
    if away > 0.95 {
        return guess;
    }
    // Start off the surface, further where a texel covers more ground: stops a face shading itself.
    // The map is stretched toward its centre, so texels grow with the square of this away from it.
    let k = frame.shadow_distortion;
    let grow = 1.0 + away * k / (1.0 - k);
    let p = shadow_position(position + normal * min(0.03 + 1.6 * frame.shadow_center_texel * grow * grow, 0.4));
//#if standard ultra
    in_map = p;
//#end
    if any(p < vec3<f32>(0.0)) || any(p > vec3<f32>(1.0)) {
        return guess;
    }
    let z = p.z - 0.0002;
//#if lite
    let lit = textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy, z);
//#end
//#if standard
    var lit = 0.0;
    if length(position.xz) > 44.0 {
        // Far off a soft edge is thinner than a pixel: one comparison looks the same as many.
        lit = textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy, z);
    } else {
        let c = dot(normal, frame.light_direction);
        let slope = min(sqrt(max(1.0 - c * c, 0.0)) / max(c, 0.05), 4.0);
        lit = still_shadow(p, 1.0 / max(frame.shadow_center_texel * pow(grow, 1.5), 1e-4), slope);
    }
//#end
//#if ultra rt
    let c = dot(normal, frame.light_direction);
    let slope = min(sqrt(max(1.0 - c * c, 0.0)) / max(c, 0.05), 4.0);
    let lit = soft_shadow(p, 1.0 / max(frame.shadow_center_texel * pow(grow, 1.5), 1e-4), slope);
//#end
    return mix(lit, guess, smoothstep(0.75, 0.95, away));
}

//#if rt
// How much of the beam the player's own body takes in first person, 0..1. Rays do not meet it, the shadow map holds it:
// what the map loses between the two ends of the light's way past the body is the body's, whatever else shades the point.
fn own_shadow(position: vec3<f32>, normal: vec3<f32>, open: f32) -> f32 {
    let l = frame.light_direction;
    // Where that way is between the feet and the top of the head, and where it passes them closest.
    let low = max((-1.7 - position.y) / max(l.y, 0.01), 0.0);
    let high = (0.3 - position.y) / max(l.y, 0.01);
    if high <= low {
        return 0.0;
    }
    let flat = max(length(l.xz), 0.01);
    let middle = -dot(position.xz, l.xz) / (flat * flat);
    let miss = length(position.xz + l.xz * clamp(middle, low, high));
    if miss >= 1.0 {
        return 0.0;
    }
    let near = max(low, middle - 0.9 / flat);
    let past = min(high, middle + 0.9 / flat);
    let lost = map_visibility(position + l * past, normal, open) - map_visibility(position + l * near, normal, open);
    return max(lost, 0.0) * (1.0 - smoothstep(0.7, 1.0, miss));
}
//#end

// How much of the beam reaches a point, 0..1.
fn beam_visibility(position: vec3<f32>, normal: vec3<f32>, open: f32) -> f32 {
//#if rt
    if sun_seen >= 0.0 && shadows {
        // The rays end 128 blocks away: past three quarters of it the map takes over.
        let far = smoothstep(0.75, 0.95, length(position) / max(min(frame.ray_distance, 128.0), 1.0));
        var seen = sun_seen;
        if seen > 0.0 && frame.first_person == 1u && frame.has_shadow == 1u {
            seen *= 1.0 - own_shadow(position, normal, open);
        }
        if far <= 0.0 {
            return seen;
        }
        return mix(seen, map_visibility(position, normal, open), far);
    }
//#end
    return map_visibility(position, normal, open);
}

// The colour of lamplight at a point: warm, or that of a light in a hand (its `[[lights]]` colour). Only the hue
// changes: how bright a lamp is and where walls stop it stay vanilla's.
//#if ultra rt
fn lamp_cell(w: vec3<i32>) -> vec3<f32> {
    let c = vec3<u32>(w & vec3<i32>(63));
    let v = lamps[select(262144u, 0u, (frame.frame_index & 1u) == 1u) + c.x + c.y * 64u + c.z * 4096u];
    return vec3<f32>(f32(v & 1023u), f32((v >> 10u) & 1023u), f32((v >> 20u) & 1023u)) / 1023.0;
}
// The colour the lamps around a point throw on it (before/lamps.wgsl), and in w how sure that is.
fn lamp_hue(position: vec3<f32>) -> vec4<f32> {
    if any(abs(position) > vec3<f32>(30.0)) {
        return vec4<f32>(0.0);
    }
    let q = position + frame.camera_fraction - vec3<f32>(0.5);
    let lo = floor(q);
    let f = q - lo;
    let w = frame.camera_block + vec3<i32>(lo);
    var c = vec3<f32>(0.0);
    for (var i = 0; i < 8; i++) {
        let o = vec3<i32>(i & 1, (i >> 1u) & 1, i >> 2u);
        let part = select(vec3<f32>(1.0) - f, f, o == vec3<i32>(1));
        c += lamp_cell(w + o) * (part.x * part.y * part.z);
    }
    let edge = max(abs(position.x), max(abs(position.y), abs(position.z)));
    return vec4<f32>(c, smoothstep(0.004, 0.06, max(c.r, max(c.g, c.b))) * (1.0 - smoothstep(22.0, 30.0, edge)));
}
//#end

// How bright a lamp lights at a level of light_curve.
fn lamp_strength(level: f32) -> f32 {
    return pow(level, 1.2) * 1.9;
}

fn lamp_color(held: vec3<f32>, position: vec3<f32>) -> vec3<f32> {
//#if ultra rt
    var warm = vec3<f32>(1.36, 0.94, 0.52);
    if light_colour > 0.0 {
        let near = lamp_hue(position);
        warm = mix(warm, min(near.rgb / max(luma(near.rgb), 1e-4), vec3<f32>(2.2)), near.w * light_colour);
    }
//#else
    let warm = vec3<f32>(1.36, 0.94, 0.52);
//#end
    let strong = max(held.r, max(held.g, held.b));
    if light_colour <= 0.0 || strong <= 0.0 {
        return warm;
    }
    let hue = min(held / max(luma(held), 1e-4), vec3<f32>(2.2));
    return mix(warm, hue, smoothstep(0.0, 0.15, strong) * light_colour);
}

//#if standard ultra rt
override coloured_glass: bool = true;
// The colour sunlight has after the stained glass it came through.
fn through_glass(position: vec3<f32>, normal: vec3<f32>) -> vec3<f32> {
    if !coloured_glass || !shadows || frame.has_shadow == 0u || length(position.xz) > 0.9 * frame.shadow_distance {
        return vec3<f32>(1.0);
    }
//#if rt
    let p = shadow_position(position + normal * 0.06);
//#else
    // Set by `beam_visibility`, which has let some light through or this would not be asked.
    let p = in_map;
//#end
    if any(p < vec3<f32>(0.0)) || any(p > vec3<f32>(1.0)) || textureSampleCompareLevel(shadow_map_translucent, shadow_sampler, p.xy, p.z - 0.0003) > 0.99 {
        return vec3<f32>(1.0);
    }
    let size = vec2<f32>(textureDimensions(shadow_color));
    let c = textureLoad(shadow_color, vec2<i32>(p.xy * size), 0);
    // Water has light of its own (water.wgsl); its alpha is 1.
    if c.a > 0.995 {
        return vec3<f32>(1.0);
    }
    let hue = c.rgb / max(max(c.r, max(c.g, c.b)), 0.02);
    return mix(vec3<f32>(1.0), pow(hue, vec3<f32>(1.35)), sat1(c.a * 2.0));
}
//#end

struct Lit {
    beam: vec3<f32>,   // the sun's or the moon's share, on the colour without face shade
    around: vec3<f32>, // all the rest, on the colour with it
}

// `facing`: how squarely the surface meets the beam. `light`: block and sky light.
fn light_at(position: vec3<f32>, normal: vec3<f32>, facing: f32, light: vec2<f32>, held: vec3<f32>, lightmap: vec3<f32>) -> Lit {
    var out: Lit;
    let level = light_curve(light);
    var lamp = vec3<f32>(0.0);
    if level.x > 0.0 {
        lamp = lamp_color(held, position + normal * 0.5) * (lamp_strength(level.x) * lamp_light);
    }
//#if super
    // A little of vanilla's light stays in a lamp's shadow, so that no corner a player lit goes black.
    if lamps_seen.a > 0.0 {
        // Added up, many lamps make white. Half of the nearest lamp's own colour keeps the pools of colour.
        let own = lamp_color(held, position + normal * 0.5) * luma(lamps_seen.rgb);
        lamp = mix(lamp, mix(lamps_seen.rgb, own, 0.5) * lamp_light + lamp * 0.14, lamps_seen.a);
    }
//#end
//#if ultra rt
    var back = vec4<f32>(0.0);
//#if super
    if bounce_light > 0.0 {
//#else
    if bounce_light > 0.0 && frame.dimension == 0 {
//#end
        back = bounced(position, normal);
//#if super
//#else
        // Probes stand no higher than two blocks over the ground. The hand of who jumps and the head of a tall mob ask lower down.
        if !by_face && back.a <= 0.0 {
            back = bounced(position - vec3<f32>(0.0, 1.25, 0.0), normal);
        }
//#end
    }
//#if super
    let far = abs(position);
    let near = (1.0 - smoothstep(48.0, 61.0, max(far.x, far.z))) * (1.0 - smoothstep(22.0, 29.0, far.y)) * f32(frame.has_ray_tracing) * min(bounce_light, 1.0);
    back *= bounce_light;
//#else
    let near = back.a * min(bounce_light, 1.0);
    // It knows which way it comes from: `shine` need not shade it once more by the face.
    if bounce_light > 1.0 {
        // Only what ground and walls throw back grows, not the sky's own light, which the probes hold too.
        let most = select(max(0.55 + 0.55 * normal.y, 0.0), mix(0.55, 1.0, normal.y), normal.y > 0.0);
        let sky_part = land_sky() * (TRACED_SKY * back.a * pow(level.y, 1.25) * most);
        back = vec4<f32>(back.rgb + max(back.rgb - sky_part, vec3<f32>(0.0)) * (bounce_light - 1.0), back.a);
    } else {
        back *= bounce_light;
    }
    back /= select(1.0, mix(face_shade(normal), 1.0, 0.42), by_face);
//#end
//#end
    if frame.dimension != 0 {
        // Vanilla's light, its lamp share remade warm.
        let lamps = smoothstep(0.0, 0.6, level.x);
        let plain = other_light(lightmap * 1.3, position, normal);
        out.around = mix(plain, max(plain * 0.45, lamp), lamps * 0.75);
//#if ultra rt
        out.around += back.rgb;
//#end
        return out;
    }
    let open = pow(level.y, 1.25);
    // What is always there, so that a dark cave is dark and not black.
    let least = mix(0.004, 0.028, frame.brightness) * vec3<f32>(0.80, 0.90, 1.12);
    // By a low sun the sky is gold on one side and violet on the other, and so are the walls that face them.
    let side = dot(normal.xz, frame.sun_direction.xz) * exp(-sq(frame.sun_direction.y / 0.22)) * (1.0 - frame.rain);
//#if super
    out.around = land_sky() * (open * (vec3<f32>(1.0) + side * vec3<f32>(0.55, 0.06, -0.34))) + lamp + least;
//#else
//#if ultra rt
    let sky = open * (1.0 - TRACED_SKY * near);
    out.around = land_sky() * (sky * (vec3<f32>(1.0) + side * vec3<f32>(0.55, 0.06, -0.34))) + lamp + least;
//#else
    out.around = land_sky() * (open * (vec3<f32>(1.0) + side * vec3<f32>(0.55, 0.06, -0.34))) + lamp + least;
//#end
//#end

    let beam = land_beam();
    if facing > 0.0 && light.y > 0.02 {
        if beam.g > 0.0005 {
            var lit = facing * smoothstep(0.0, 0.25, light.y);
            lit *= beam_visibility(position, normal, light.y);
//#if standard ultra rt
            if lit > 0.0 {
                lit *= cloud_shade(position);
            }
//#end
            out.beam = beam * lit;
//#if standard ultra rt
            if lit > 0.02 {
                out.beam *= through_glass(position, normal);
            }
//#end
        }
    }
    // Light thrown up from sunlit ground, on what stands in the open.
//#if ultra rt
    out.around += back.rgb + beam * (0.085 * open * (1.0 - near)) * vec3<f32>(1.0, 0.95, 0.80);
//#else
    out.around += beam * (0.085 * open) * vec3<f32>(1.0, 0.95, 0.80);
//#end

    if frame.night_vision > 0.0 {
        out.around = max(out.around, vec3<f32>(0.62, 0.66, 0.72) * frame.night_vision);
    }
    if frame.darkness > 0.0 {
        out.around *= 1.0 - 0.9 * frame.darkness;
        out.beam *= 1.0 - 0.9 * frame.darkness;
    }
    return out;
}

// A colour that carries vanilla's face shade under that light.
fn shine(base: vec3<f32>, normal: vec3<f32>, l: Lit) -> vec3<f32> {
    let shade = face_shade(normal);
    // Nothing in the game is brighter than white without its shade: where the quotient would be, vanilla gave the
    // face none (a torch, a flower), and there is none to take out.
    let bare = base / shade;
    let plain = select(bare, base, max(bare.r, max(bare.g, bare.b)) > 1.02);
    // The sky lights a wall more evenly than vanilla's shade says.
    let soft = mix(base, plain, 0.42);
    return plain * l.beam + soft * l.around;
}
