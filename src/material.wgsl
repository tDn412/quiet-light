// Blocks: their texture under the pack's light, lamps that shine, wet ground, water and fog.
override wet_ground: bool = true;

const LEAF_TAG: u32 = 1u; // [[tags]], in the manifest's order
//#if super
const GRASS_TAG: u32 = 8u;
//#else
const GRASS_TAG: u32 = 2u;
//#end
//#if super
const POLISHED_TAG: u32 = 2u;
const METAL_TAG: u32 = 4u;
override shiny_blocks: f32 = 1.0;
var<private> mirror_much: f32 = 0.0; // how much of a mirror the surface is, and which way it is turned
var<private> mirror_turn: vec3<f32> = vec3<f32>(0.0, 1.0, 0.0);
//#end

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
    let turned = normalize(vec3<f32>(ripple.x, 1.0, ripple.y));
//#if super
    if frame.has_ray_tracing == 1u && shiny_blocks > 0.0 && frame.eye_in == 0u {
        mirror_much = mirror_share(-view.y) * (0.10 * rain + 0.75 * puddle) + 0.05 * puddle;
        mirror_turn = turned;
        let wet = dry * (1.0 - 0.28 * rain - 0.22 * puddle);
        // Past the mirrors' reach the sky alone, as in the other editions.
        let far = smoothstep(72.0, 96.0, away);
        if far <= 0.0 {
            return wet;
        }
        let up = reflect(view, turned);
        return mix(wet, sky_and_clouds(vec3<f32>(up.x, abs(up.y), up.z)), mirror_much * far);
    }
//#end
    let r = reflect(view, turned);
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

//#if super
//#else
//#if ultra rt
// Leaves a note of the block's colour and of the light before it, for post/learn.wgsl. Whole numbers up to 2^24 stay exact.
fn noted(input: MaterialInput, base: vec3<f32>, axis: f32) {
    var light = 0.0;
    if axis > 0.9 && input.fluid == 0u {
        let l = vec2<u32>(round(clamp(input.light, vec2<f32>(0.0), vec2<f32>(1.0)) * 255.0));
        light = f32(1u + l.x + (l.y << 8u));
    }
    let bare = min(base / face_shade(input.normal), vec3<f32>(1.0));
    let c = vec3<u32>(round(sqrt(max(bare, vec3<f32>(0.0))) * 255.0));
    set_surface(input.normal, light, f32(c.x + c.y * 256u + c.z * 65536u));
}
//#end
//#end

//#if standard ultra rt
override relief: f32 = 1.0;
// Small bumps from the texture itself: a bright texel stands higher than a dark one, and its edges lean. The normal
// of the face, leaned at this point; w how much there is of it here.
fn bumps(input: MaterialInput) -> vec4<f32> {
    let much = relief * (1.0 - smoothstep(6.0, 15.0, length(input.position)));
    if much <= 0.0 {
        return vec4<f32>(input.normal, 0.0);
    }
    // Vanilla's texels: Horizon blows every texture up to the largest one's size, so its own size says nothing.
    let size = vec2<f32>(16.0);
    let lod = block_texture_lod();
    let at = input.uv * size;
    let to = select(vec2<f32>(-1.0), vec2<f32>(1.0), fract(at) > vec2<f32>(0.5));
    let here = clamp((floor(at) + vec2<f32>(0.5)) / size, vec2<f32>(0.0), vec2<f32>(1.0));
    let last = vec2<f32>(1.0) - vec2<f32>(0.5) / size;
    let beside = clamp(here + to / size, vec2<f32>(0.5) / size, last);
    // Green and red say how bright a texel is; blue would cost Horizon's gamma once more and tell next to nothing.
    let tell = vec2<f32>(0.25, 0.75);
    let own = sqrt(dot(block_texture_level(here, lod).rg, tell));
    let x = sqrt(dot(block_texture_level(vec2<f32>(beside.x, here.y), lod).rg, tell));
    let y = sqrt(dot(block_texture_level(vec2<f32>(here.x, beside.y), lod).rg, tell));
    // Flat in the middle of a texel, leaning toward its edges.
    let slope = smoothstep(vec2<f32>(0.08), vec2<f32>(0.42), abs(fract(at) - vec2<f32>(0.5)));
    let lean = clamp((vec2<f32>(x, y) - vec2<f32>(own)) * to * slope * 2.0, vec2<f32>(-0.7), vec2<f32>(0.7)) * much;
    let across = input.tangent.xyz;
    let down = cross(input.normal, across) * input.tangent.w;
    return vec4<f32>(normalize(input.normal - across * lean.x - down * lean.y), much);
}
//#end

fn material(input: MaterialInput) -> Surface {
//#if ultra rt
    grain = pixel_grain(input.screen);
//#end
//#if rt
    let leaf = (input.tags & LEAF_TAG) != 0u;
    let up = !leaf && max(abs(input.normal.x), max(abs(input.normal.y), abs(input.normal.z))) < 0.9;
    let face = select(input.normal, vec3<f32>(0.0, 1.0, 0.0), up);
    let soft = up || leaf;
    // Rays meet a leaf where it hangs without wind: start farther off than the wind moves it.
    let lift = face * select(0.0, 0.07, leaf);
    if shadows && frame.has_ray_tracing == 1u && frame.dimension == 0 && input.light.y > 0.02 && (soft || dot(face, frame.light_direction) > 0.0)
        && length(input.position) < 0.95 * min(frame.ray_distance, 128.0) && beam_color().g > 0.0005 {
        sun_seen = trace_sun(input.position + lift, face, select(select(0.0, 0.08, soft), 0.6, up));
    }
//#if super
    if shadows && frame.has_ray_tracing == 1u && input.emission <= 0.0 && input.fluid != 2u && length(input.position) < 60.0 {
        lamps_seen = lamps_traced(input.position + select(lift, vec3<f32>(0.0, 0.15, 0.0), up), face, up, input.light.x, input.colored_light);
    }
//#end
//#end
//#if rt
    plain_light = input.lightmap * 1.3;
//#end
    if input.fluid == 1u && water_waves > 0.0 && input.normal.y > 0.7 && frame.eye_in == 0u {
        let w = water(input);
        return Surface(vec4<f32>(fogged(w.rgb, input.position, input.light.y), w.a));
    }
    // Crossed plants have slanted normals that turn with the camera: light them as if from above.
    let axis = max(abs(input.normal.x), max(abs(input.normal.y), abs(input.normal.z)));
    let plant = axis < 0.9 && input.fluid == 0u && (input.tags & LEAF_TAG) == 0u; // some resource packs give leaves slanted cards
    let normal = select(input.normal, vec3<f32>(0.0, 1.0, 0.0), plant);
    var facing = max(dot(normal, frame.light_direction), 0.0);
    // The beam passes through a leaf, and a plant catches it from any side.
    if plant {
        facing = 0.30 + 0.55 * sat1(frame.light_direction.y);
    } else if (input.tags & LEAF_TAG) != 0u {
        facing = max(facing, 0.22) * 0.9 + 0.1;
    }

//#if standard ultra rt
    var bump = vec4<f32>(normal, 0.0);
    if relief > 0.0 && !plant && (input.tags & LEAF_TAG) == 0u && input.fluid == 0u && !input.translucent && input.emission <= 0.0 {
        bump = bumps(input);
        if facing > 0.0 {
            facing = max(dot(bump.xyz, frame.light_direction), 0.0);
        }
    }
//#end

    let base = input.albedo.rgb * input.shaded_tint.rgb;
//#if super
//#else
//#if ultra rt
    if bounce_light > 0.0 && !input.translucent && frame.dimension == 0 {
        noted(input, base, axis);
    }
//#end
//#end
    var color: vec3<f32>;
    if input.emission > 0.0 && input.fluid != 2u {
        // Only the bright texels of a lamp shine, not a torch's handle.
        let hot = smoothstep(0.12, 0.60, dot(input.albedo.rgb, frame.luminance)) * input.emission;
        let l = light_at(input.position, normal, facing, input.light, input.colored_light, input.lightmap);
        color = mix(shine(base, normal, l), input.albedo.rgb * input.albedo.rgb * (1.0 + 1.9 * input.emission) + input.albedo.rgb * 0.4, hot);
    } else if input.fluid == 2u {
        color = input.albedo.rgb * vec3<f32>(2.1, 1.75, 1.35);
    } else {
        var l = light_at(input.position, normal, facing, input.light, input.colored_light, input.lightmap);
        if plant && (input.tags & GRASS_TAG) != 0u {
            // Little light finds its way down between the stems.
            let foot = 1.0 - smoothstep(0.0, 0.75, fract(input.position.y + frame.camera_fraction.y + 0.001));
            l.around *= 1.0 - 0.50 * foot;
            l.beam *= 1.0 - 0.38 * foot;
        }
        if plant || (input.tags & LEAF_TAG) != 0u {
            // Against the light, leaves and blades of grass glow with what shines through them.
            let through = pow(max(dot(normalize(input.position), frame.light_direction), 0.0), 5.0);
            l.beam *= vec3<f32>(1.0) + vec3<f32>(1.15, 1.25, 0.45) * through;
        }
//#if standard ultra rt
        if bump.w > 0.0 {
            // In the shade the light comes from above and a little from one side.
            l.around *= clamp(1.0 + dot(bump.xyz - normal, vec3<f32>(0.35, 0.80, 0.50)) * 0.75, 0.6, 1.4);
        }
//#end
        color = shine(base, normal, l);
//#if standard ultra rt
        if bump.w > 0.0 && l.beam.g > 0.01 {
            // The sun's sheen, clearest on pale smooth blocks and on wet ones.
            let h = normalize(frame.light_direction - normalize(input.position));
            let wet = frame.wetness * step(0.85, input.light.y);
            let edge = 0.35 + 2.2 * pow(1.0 - max(dot(h, frame.light_direction), 0.0), 3.0);
            color += l.beam * (pow(max(dot(bump.xyz, h), 0.0), 26.0) * edge * bump.w * (0.05 + 0.30 * luma(input.albedo.rgb) + 0.25 * wet));
        }
//#end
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
//#if super
    var alpha = input.albedo.a;
    if shiny_blocks > 0.0 && frame.has_ray_tracing == 1u && input.fluid == 0u && !plant && frame.eye_in == 0u {
        let view = normalize(input.position);
        let edge = mirror_share(-dot(view, normal));
        if (input.tags & METAL_TAG) != 0u {
            mirror_much = shiny_blocks * (0.34 + 0.5 * edge);
            mirror_turn = normal;
        } else if (input.tags & POLISHED_TAG) != 0u {
            mirror_much = shiny_blocks * (0.05 + 0.60 * edge);
            mirror_turn = normal;
        } else if input.translucent {
            mirror_much = shiny_blocks * (0.03 + 0.85 * edge);
            mirror_turn = normal;
        }
    }
    if mirror_much > 0.012 && length(input.position) < 96.0 {
        let view = normalize(input.position);
        var way = reflect(view, mirror_turn);
        // Never into the face itself.
        way = normalize(way + normal * max(0.02 - dot(way, normal), 0.0));
        let met = trace_mirror(input.position + normal * 0.015 - vec3<f32>(0.0, 0.01, 0.0), way);
        var shown = met.rgb;
        if met.a == 0.0 {
            shown = frame.fog_color;
            if frame.dimension == 0 {
                // What lies past the rays' reach is sky only where sky can be seen.
                shown = sky_and_clouds(vec3<f32>(way.x, max(way.y, 0.0), way.z)) * smoothstep(0.1, 0.8, input.light.y);
            }
        }
        let much = min(mirror_much, 1.0) * (1.0 - smoothstep(72.0, 96.0, length(input.position)));
        if (input.tags & METAL_TAG) != 0u {
            shown *= min(base / max(luma(base), 0.05), vec3<f32>(1.8)) * 0.9;
        }
        // Glass is seen through, its mirror is not: the mirror lies over what the glass itself covers.
        let whole = much + alpha * (1.0 - much);
        color = mix(color * alpha, shown, much) / max(whole, 1e-3);
        alpha = whole;
    }
    return Surface(vec4<f32>(fogged(color, input.position, input.light.y), alpha));
//#else
    return Surface(vec4<f32>(fogged(color, input.position, input.light.y), input.albedo.a));
//#end
}
