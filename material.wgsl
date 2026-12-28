// Blocks: vanilla's colour under directional light, glowing blocks a little brighter, and water.
override wet_ground: bool = true;
override water_waves: bool = true;
override reflections: bool = true;
override sunset: f32 = 0.7;

// The slope of a few crossing waves at a world point `away` blocks off. Each wave fades out where a
// pixel would hold too much of it: far water would show stripes.
fn wave_slope(p: vec2<f32>, away: f32) -> vec2<f32> {
    let t = frame.time;
    let far = away * away;
    var s = vec2<f32>(0.0);
    s += vec2<f32>(0.80, 0.60) * cos(dot(p, vec2<f32>(0.80, 0.60)) * 1.1 + t * 1.1) * 0.030 / (1.0 + far * 0.000204);
    s += vec2<f32>(-0.45, 0.89) * cos(dot(p, vec2<f32>(-0.45, 0.89)) * 2.3 + t * 1.7) * 0.026 / (1.0 + far * 0.000494);
    s += vec2<f32>(0.97, -0.24) * cos(dot(p, vec2<f32>(0.97, -0.24)) * 4.1 - t * 2.3) * 0.034 / (1.0 + far * 0.001276);
    s += vec2<f32>(-0.71, -0.71) * cos(dot(p, vec2<f32>(-0.71, -0.71)) * 9.7 + t * 3.1) * 0.036 / (1.0 + far * 0.005102);
    return s;
}

// How far ahead of the camera a point of this depth lies.
fn view_distance(depth: f32) -> f32 {
    return frame.projection[3][2] / max(depth + frame.projection[2][2], 1e-6);
}

fn water(input: MaterialInput, base: vec3<f32>) -> vec4<f32> {
    let away = length(input.position);
    let view = input.position / max(away, 1e-3);
    let slope = wave_slope(input.position.xz + frame.camera_position.xz, away);
    let n = normalize(vec3<f32>(-slope.x, 1.0, -slope.y));
    var r = reflect(view, n);
    r.y = abs(r.y);
    // The waves' slope as seen on the screen, to bend what shows in and through the water.
    let lean = (frame.view * vec4<f32>(n.x, 0.0, n.z, 0.0)).xy * vec2<f32>(1.0, -1.0);

    // Deep water's own colour, a little greyer than vanilla's flat blue.
    let deep = mix(vec3<f32>(dot(base, frame.luminance)), base, 0.75) * 0.8;

    // Through the surface: the ground below, tinted more the deeper it lies.
    var body = deep;
    var cover = input.albedo.a * 0.85;
    if quality > 0u {
        let size = vec2<f32>(textureDimensions(opaque_depth));
        var spot = vec2<i32>(input.screen * size);
        let ground = textureLoad(opaque_depth, spot, 0);
        let own = max(-(frame.view * vec4<f32>(input.position, 0.0)).z, 1e-3);
        // A ray near the picture's edge is longer than its depth says.
        let stretch = away / own;
        var thick = max(view_distance(ground) - own, 0.0) * stretch;
        let bent = clamp(input.screen + lean * 0.25 * min(thick, 1.0) / (1.0 + 0.15 * away), vec2<f32>(0.0), vec2<f32>(0.999));
        let bent_spot = vec2<i32>(bent * size);
        let bent_thick = view_distance(textureLoad(opaque_depth, bent_spot, 0)) - own;
        // What stands in front of the water, or at its edge, must not smear into it.
        if bent_thick > 0.1 {
            spot = bent_spot;
            thick = bent_thick * stretch;
        }
        // Water swallows the light its own colour lacks: red first in a blue lake.
        let hue = base / max(max(base.r, max(base.g, base.b)), 1e-4);
        let clear = exp(-min(thick, 60.0) * (0.03 + 0.22 * (vec3<f32>(1.0) - hue)));
        let murk = 1.0 - 0.8 * exp(-min(thick, 60.0) * 0.10);
        body = mix(textureLoad(opaque_color, spot, 0).rgb * clear, deep, murk);
        cover = 1.0;
    }

    // Off the surface: the painted sky, and the world in the water's mirror.
    let fresnel = mirror_share(dot(-view, n));
    var shown = mix(frame.fog_color, frame.sky_color, smoothstep(0.0, 0.35, r.y));
    if frame.dimension == 0 {
        shown = paint_sky(shown, r, sunset);
    }
    // Little sky light means a roof: there the sky must not show.
    var amount = fresnel * input.light.y;
    if reflections && frame.has_reflection == 1u {
        // The mirror is one level plane, right only for water at its height.
        let off = abs(input.position.y + frame.camera_position.y - frame.water_plane);
        let level = (1.0 - smoothstep(0.05, 0.2, off)) * step(0.99, input.normal.y);
        let uv = clamp(input.screen + lean * 0.5 / (1.0 + 0.05 * away), vec2<f32>(0.002), vec2<f32>(0.998));
        let seen = textureSampleLevel(reflection, reflection_sampler, uv, 0.0);
        let solid = clamp(seen.a, 0.0, 1.0) * level;
        shown = mix(shown, seen.rgb, solid);
        amount = mix(amount, fresnel, solid);
    }
    var color = mix(body, shown, amount);

    // Away from the light the power below is nothing.
    var glint = 0.0;
    let mirrored = dot(r, frame.light_direction);
    if mirrored > 0.99 {
        glint = pow(mirrored, 700.0) * beam_strength() * input.light.y;
    }
    if glint > 0.001 {
        let day = select(0.6, 3.0, frame.sun_direction.y > 0.0);
        color += beam_color() * glint * day * beam_visibility(input.position, input.normal);
    }
    return vec4<f32>(color, clamp(mix(cover, 1.0, amount) + glint, 0.0, 1.0));
}

// Smooth noise, 0..1, for where puddles gather.
fn hollow(p: vec2<f32>) -> f32 {
    let i = floor(p);
    let f = fract(p);
    let u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash12(i), hash12(i + vec2<f32>(1.0, 0.0)), u.x),
               mix(hash12(i + vec2<f32>(0.0, 1.0)), hash12(i + vec2<f32>(1.0, 1.0)), u.x), u.y);
}

// Ground the rain falls on: darker, with a sheen of sky where the water stands.
fn soak(input: MaterialInput, dry: vec3<f32>) -> vec3<f32> {
    let open = smoothstep(0.88, 0.97, input.light.y);
    let rain = max(frame.rain, frame.wetness) * open;
    if rain <= 0.0 {
        return dry;
    }
    let world = input.position.xz + frame.camera_position.xz;
    let puddle = smoothstep(0.45, 0.75, hollow(world * 0.23) * 0.7 + hollow(world * 0.9) * 0.3) * rain;
    let view = normalize(input.position);
    let fresnel = mirror_share(-view.y);
    let sky = mix(frame.fog_color, frame.sky_color, smoothstep(0.0, 0.6, -view.y));
    return mix(dry * (1.0 - 0.25 * rain - 0.15 * puddle), sky, fresnel * (0.12 * rain + 0.6 * puddle) + 0.16 * puddle);
}

fn material(input: MaterialInput) -> Surface {
    // Crossed plants have slanted normals that turn with the camera: light them as if from above.
    let axis = max(abs(input.normal.x), max(abs(input.normal.y), abs(input.normal.z)));
    let plant = axis < 0.9 && input.fluid == 0u;
    let normal = select(input.normal, vec3<f32>(0.0, 1.0, 0.0), plant);
    let facing = select(dot(normal, frame.light_direction), 0.8, plant);

    var color = input.albedo.rgb * input.lit_tint;
    if input.emission > 0.0 {
        // Only the bright texels of a lamp shine, not a torch's handle.
        let hot = smoothstep(0.25, 0.8, dot(input.albedo.rgb, frame.luminance));
        color *= 1.0 + input.emission * hot * 0.8;
    } else {
        color *= relight(input.position, normal, facing, input.light, input.colored_light, input.lightmap);
    }
    if water_waves && input.fluid == 1u && input.normal.y > 0.7 && frame.eye_in == 0u {
        return Surface(water(input, color));
    }
    // Leaves (the one tag) shed the rain; plants have no level top.
    if wet_ground && frame.precipitation == 1u && frame.dimension == 0 && input.normal.y > 0.99
        && input.fluid == 0u && input.tags == 0u && input.emission <= 0.0 && !input.translucent {
        color = soak(input, color);
    }
    return Surface(vec4<f32>(color, input.albedo.a));
}
