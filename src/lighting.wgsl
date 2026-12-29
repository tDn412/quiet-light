// The light on a surface, shared by blocks (material.wgsl) and mobs (entity.wgsl).
//
// In the Overworld it is made anew: sun or moon with shadows, the sky's own light, lamps, and a little that is
// always there. Elsewhere it is vanilla's light with warmer lamps.
override shadows: bool = true;
override shadow_softness: f32 = 1.0;
override light_colour: f32 = 0.8;
override lamp_light: f32 = 1.0;
override cloud_shadows: bool = true;

// How much of the beam reaches a point, 0..1.
fn beam_visibility(position: vec3<f32>, normal: vec3<f32>, open: f32) -> f32 {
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
    if any(p < vec3<f32>(0.0)) || any(p > vec3<f32>(1.0)) {
        return guess;
    }
    let z = p.z - 0.0002;
//#if lite
    let lit = textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy, z);
//#end
//#if standard
    var lit = 0.0;
    if away > 0.5 {
        // Far off a soft edge is thinner than a pixel: one comparison looks the same as four.
        lit = textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy, z);
    } else {
        // Each comparison already blends two by two texels, so four of them cover four by four.
        let r = shadow_softness / frame.shadow_resolution;
        lit = 0.25 * (textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(-r, -r), z)
            + textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(r, -r), z)
            + textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(-r, r), z)
            + textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy + vec2<f32>(r, r), z));
    }
//#end
    return mix(lit, guess, smoothstep(0.75, 0.95, away));
}

//#if standard ultra rt
// How much of the beam the clouds overhead let through.
fn cloud_shade(position: vec3<f32>) -> f32 {
    if !cloud_shadows || clouds_on != 1u || frame.light_direction.y < 0.08 {
        return 1.0;
    }
    let eye = cloud_camera();
    let rise = CLOUD_BASE + 20.0 - eye.y - position.y;
    let p = eye.xz + position.xz + frame.light_direction.xz * (rise / frame.light_direction.y);
    let cover = mix(cloud_cover, 1.0, frame.rain * 0.9);
    let g = textureSampleLevel(land, land_sampler, p / CLOUD_TILE, 0.0).r;
    return 1.0 - 0.62 * smoothstep(1.0 - cover + 0.10, 1.0 - cover + 0.34, g);
}
//#end

// The colour of lamplight at a point: warm, or that of a light in a hand (its `[[lights]]` colour). Only the hue
// changes: how bright a lamp is and where walls stop it stay vanilla's.
fn lamp_color(held: vec3<f32>) -> vec3<f32> {
    let warm = vec3<f32>(1.36, 0.94, 0.52);
    let strong = max(held.r, max(held.g, held.b));
    if light_colour <= 0.0 || strong <= 0.0 {
        return warm;
    }
    let hue = min(held / max(luma(held), 1e-4), vec3<f32>(2.2));
    return mix(warm, hue, smoothstep(0.0, 0.15, strong) * light_colour);
}

// The share of vanilla's light a face keeps for the way it faces, in linear light.
fn face_shade(n: vec3<f32>) -> f32 {
    let m = abs(n);
    if m.y >= m.x && m.y >= m.z {
        return select(0.2176, 1.0, n.y > 0.0);
    }
    return select(0.3250, 0.6121, m.z > m.x);
}

struct Lit {
    beam: vec3<f32>,   // the sun's or the moon's share, on the colour without face shade
    around: vec3<f32>, // all the rest, on the colour with it
}

// `facing`: how squarely the surface meets the beam. `light`: block and sky light.
fn light_at(position: vec3<f32>, normal: vec3<f32>, facing: f32, light: vec2<f32>, held: vec3<f32>, lightmap: vec3<f32>) -> Lit {
    var out: Lit;
    let level = light_curve(light);
    let lamp = lamp_color(held) * (pow(level.x, 1.35) * 1.15 * lamp_light);
    if frame.dimension != 0 {
        // Vanilla's light, its lamp share remade warm.
        let lamps = smoothstep(0.0, 0.6, level.x);
        out.around = mix(lightmap, max(lightmap * 0.55, lamp), lamps * 0.75);
        return out;
    }
    let open = pow(level.y, 1.25);
    // What is always there, so that a dark cave is dark and not black.
    let least = mix(0.004, 0.028, frame.brightness) * vec3<f32>(0.80, 0.90, 1.12);
    out.around = sky_light() * open + lamp + least;

    if facing > 0.0 && light.y > 0.02 {
        let beam = beam_color();
        if beam.g > 0.0005 {
            var lit = facing * smoothstep(0.0, 0.25, light.y);
            lit *= beam_visibility(position, normal, light.y);
//#if standard ultra rt
            if lit > 0.0 {
                lit *= cloud_shade(position);
            }
//#end
            out.beam = beam * lit;
        }
    }
    // Light thrown up from sunlit ground, on what stands in the open.
    out.around += beam_color() * (0.085 * open) * vec3<f32>(1.0, 0.95, 0.80);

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
