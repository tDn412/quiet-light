// Blocks: their texture under the pack's light, lamps that shine, wet ground, water and fog.
override wet_ground: bool = true;

const LEAF_TAG: u32 = 1u; // [[tags]], in the manifest's order

// Smooth noise, 0..1, for where puddles gather.
fn hollow(p: vec2<f32>) -> f32 {
    return textureSampleLevel(land, land_sampler, p * (87.0 / 4096.0), 0.0).g * 0.6 + textureSampleLevel(land, land_sampler, p * (19.0 / 4096.0), 0.0).g * 0.4;
}

// Ground the rain falls on: darker, with the sky in it where the water stands.
fn soak(input: MaterialInput, dry: vec3<f32>) -> vec3<f32> {
    let open = smoothstep(0.88, 0.97, input.light.y);
    let rain = max(frame.rain, frame.wetness) * open * textureLoad(skymap, vec2<i32>(4, 258), 0).r;
    if rain <= 0.0 {
        return dry;
    }
    let p = vec2<f32>(vec2<i32>(frame.camera_block.x, frame.camera_block.z) & vec2<i32>(4095)) + frame.camera_fraction.xz + input.position.xz;
    let puddle = smoothstep(0.50, 0.66, hollow(p)) * rain;
    let away = length(input.position);
    let view = input.position / max(away, 1e-3);
    let ripple = (textureSampleLevel(land, land_sampler, p * (455.0 / 4096.0) + vec2<f32>(frame.time * 0.05, 0.0), 0.0).ba - vec2<f32>(0.5)) * 0.10 * frame.rain / (1.0 + 0.05 * away);
    let r = reflect(view, normalize(vec3<f32>(ripple.x, 1.0, ripple.y)));
    let shown = sky_and_clouds(vec3<f32>(r.x, abs(r.y), r.z));
    let share = mirror_share(-view.y);
    return mix(dry * (1.0 - 0.28 * rain - 0.22 * puddle), shown, share * (0.10 * rain + 0.75 * puddle) + 0.05 * puddle);
}

//#if ultra rt
fn pixel_grain(screen: vec2<f32>) -> f32 {
    let p = floor(screen * frame.resolution) + vec2<f32>(5.588238 * f32(frame.frame_index & 31u));
    return fract(52.9829189 * fract(dot(p, vec2<f32>(0.06711056, 0.00583715))));
}
//#end

fn material(input: MaterialInput) -> Surface {
//#if ultra rt
    grain = pixel_grain(input.screen);
//#end
//#if rt
    let up = max(abs(input.normal.x), max(abs(input.normal.y), abs(input.normal.z))) < 0.9;
    let face = select(input.normal, vec3<f32>(0.0, 1.0, 0.0), up);
    let soft = up || (input.tags & LEAF_TAG) != 0u;
    if shadows && frame.has_ray_tracing == 1u && frame.dimension == 0 && input.light.y > 0.02 && (soft || dot(face, frame.light_direction) > 0.0)
        && length(input.position) < min(frame.ray_distance, 128.0) && beam_color().g > 0.0005 {
        sun_seen = trace_sun(input.position, face, select(select(0.0, 0.08, soft), 0.6, up));
    }
//#end
    if input.fluid == 1u && water_waves > 0.0 && input.normal.y > 0.7 && frame.eye_in == 0u {
        let w = water(input);
        return Surface(vec4<f32>(fogged(w.rgb, input.position, input.light.y), w.a));
    }
    // Crossed plants have slanted normals that turn with the camera: light them as if from above.
    let axis = max(abs(input.normal.x), max(abs(input.normal.y), abs(input.normal.z)));
    let plant = axis < 0.9 && input.fluid == 0u;
    let normal = select(input.normal, vec3<f32>(0.0, 1.0, 0.0), plant);
    var facing = max(dot(normal, frame.light_direction), 0.0);
    // The beam passes through a leaf, and a plant catches it from any side.
    if plant {
        facing = 0.30 + 0.55 * sat1(frame.light_direction.y);
    } else if (input.tags & LEAF_TAG) != 0u {
        facing = max(facing, 0.22) * 0.9 + 0.1;
    }

    let base = input.albedo.rgb * input.shaded_tint.rgb;
    var color: vec3<f32>;
    if input.emission > 0.0 && input.fluid != 2u {
        // Only the bright texels of a lamp shine, not a torch's handle.
        let hot = smoothstep(0.12, 0.60, dot(input.albedo.rgb, frame.luminance)) * input.emission;
        let l = light_at(input.position, normal, facing, input.light, input.colored_light, input.lightmap);
        color = mix(shine(base, normal, l), input.albedo.rgb * input.albedo.rgb * (1.0 + 1.9 * input.emission) + input.albedo.rgb * 0.4, hot);
    } else if input.fluid == 2u {
        color = input.albedo.rgb * vec3<f32>(2.1, 1.75, 1.35);
    } else {
        let l = light_at(input.position, normal, facing, input.light, input.colored_light, input.lightmap);
        color = shine(base, normal, l);
        // The waves above throw moving light on what lies under water.
        if frame.eye_in == 1u && normal.y > 0.5 && input.light.y > 0.3 {
            let p = vec2<f32>(vec2<i32>(frame.camera_block.x, frame.camera_block.z) & vec2<i32>(4095)) + frame.camera_fraction.xz + input.position.xz;
            color += base * l.beam * (caustics(p) - 1.0) * 0.9;
        }
    }
    // Leaves shed the rain; plants have no level top.
    if wet_ground && max(frame.rain, frame.wetness) > 0.0 && frame.dimension == 0 && input.normal.y > 0.99
        && input.fluid == 0u && (input.tags & LEAF_TAG) == 0u && input.emission <= 0.0 && !input.translucent {
        color = soak(input, color);
    }
    return Surface(vec4<f32>(fogged(color, input.position, input.light.y), input.albedo.a));
}
