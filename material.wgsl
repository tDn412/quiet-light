// Blocks: vanilla's colour under directional light, glowing blocks a little brighter, and water.
override water_waves: bool = true;

// The slope of a few crossing waves at a world point.
fn wave_slope(p: vec2<f32>) -> vec2<f32> {
    let t = frame.time;
    var s = vec2<f32>(0.0);
    s += vec2<f32>(0.80, 0.60) * cos(dot(p, vec2<f32>(0.80, 0.60)) * 1.1 + t * 1.1) * 0.030;
    s += vec2<f32>(-0.45, 0.89) * cos(dot(p, vec2<f32>(-0.45, 0.89)) * 2.3 + t * 1.7) * 0.026;
    s += vec2<f32>(0.97, -0.24) * cos(dot(p, vec2<f32>(0.97, -0.24)) * 4.1 - t * 2.3) * 0.034;
    s += vec2<f32>(-0.71, -0.71) * cos(dot(p, vec2<f32>(-0.71, -0.71)) * 9.7 + t * 3.1) * 0.036;
    return s;
}

fn water(input: MaterialInput, base: vec3<f32>) -> vec4<f32> {
    let away = length(input.position);
    let view = input.position / max(away, 1e-3);
    // Small waves would shimmer far off: calm them with distance.
    let slope = wave_slope(input.position.xz + frame.camera_position.xz) / (1.0 + away * 0.03);
    let n = normalize(vec3<f32>(-slope.x, 1.0, -slope.y));
    var r = reflect(view, n);
    r.y = abs(r.y);

    let fresnel = 0.03 + 0.97 * pow(1.0 - clamp(dot(-view, n), 0.0, 1.0), 5.0);
    let sky = mix(frame.fog_color, frame.sky_color, smoothstep(0.0, 0.6, r.y));
    let mirror = fresnel * input.light.y;
    var color = mix(base * 0.8, sky, mirror);

    let glint = pow(max(dot(r, frame.light_direction), 0.0), 700.0) * beam_strength() * input.light.y;
    if glint > 0.001 {
        let day = select(0.6, 3.0, frame.sun_direction.y > 0.0);
        color += beam_color() * glint * day * beam_visibility(input.position, input.normal);
    }
    return vec4<f32>(color, clamp(mix(input.albedo.a * 0.85, 1.0, mirror) + glint, 0.0, 1.0));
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
        color *= relight(input.position, normal, facing, input.light, input.colored_light);
    }
    if water_waves && input.fluid == 1u && input.normal.y > 0.7 && frame.eye_in == 0u {
        return Surface(water(input, color));
    }
    return Surface(vec4<f32>(color, input.albedo.a));
}
