// The sky as it is drawn: the sky map, the sun, the moon, the stars, and the clouds before them.
override stars: f32 = 1.0;
override sun_size: f32 = 1.0;

// Directions as the heavens turn: y toward the sun, z along the axis they turn about.
fn heaven_axis() -> vec3<f32> {
    let tilt = SUN_TILT * PI / 180.0;
    let a = vec3<f32>(0.0, sin(tilt), cos(tilt));
    let b = vec3<f32>(0.0, -sin(tilt), cos(tilt));
    return select(b, a, abs(dot(a, frame.sun_direction)) < abs(dot(b, frame.sun_direction)));
}

fn star_light(d: vec3<f32>) -> vec3<f32> {
    let axis = heaven_axis();
    let sun = frame.sun_direction;
    let side = cross(axis, sun);
    let h = vec3<f32>(dot(d, side), dot(d, axis), dot(d, sun));
    // A grid on each face of a cube.
    let m = abs(h);
    var q = h.xy / m.z;
    var face = select(0.0, 1.0, h.z > 0.0);
    if m.x >= m.y && m.x >= m.z {
        q = h.yz / m.x;
        face = select(2.0, 3.0, h.x > 0.0);
    } else if m.y >= m.z {
        q = h.xz / m.y;
        face = select(4.0, 5.0, h.y > 0.0);
    }
    let g = q * 62.0;
    let cell = floor(g);
    let r = hash32(cell + vec2<f32>(face * 131.0 + 7.0, face * 57.0));
    // The band of the galaxy crosses the axis.
    let band = exp(-sq(dot(h, normalize(vec3<f32>(0.5, 0.75, 0.2))) * 3.2));
    var c = vec3<f32>(0.0);
    if r.z < 0.10 + 0.16 * band {
        let size = 0.045 + 0.075 * fract(r.z * 91.7);
        let off = length(g - cell - (vec2<f32>(0.18) + 0.64 * r.xy));
        let glint = 0.75 + 0.25 * sin(frame.time * (1.5 + 3.0 * r.x) + r.y * 40.0);
        let hue = mix(vec3<f32>(1.0, 0.80, 0.62), vec3<f32>(0.70, 0.84, 1.0), fract(r.x * 17.3));
        c = hue * (1.0 - smoothstep(size * 0.4, size, off)) * glint * (0.25 + 1.6 * fract(r.y * 23.1) * fract(r.y * 23.1));
    }
//#if standard ultra rt
    let dust = textureSampleLevel(puffs, puffs_sampler, h * 0.9 + vec3<f32>(0.3), 0.0);
    c += band * band * dust.r * dust.r * mix(vec3<f32>(0.014, 0.017, 0.036), vec3<f32>(0.034, 0.022, 0.038), dust.g);
//#end
    return c;
}

// Now and then a star falls: for a second, along a short line.
fn falling_star(d: vec3<f32>) -> f32 {
    let turn = frame.time / 6.0;
    let r = hash32(vec2<f32>(floor(turn), 11.0));
    let u = fract(turn) * 6.0 / 0.9;
    if r.z > 0.55 || u > 1.0 {
        return 0.0;
    }
    let round = r.x * 2.0 * PI;
    let high = 0.35 + 0.5 * r.y;
    let from_ = vec3<f32>(cos(round) * sqrt(1.0 - high * high), high, sin(round) * sqrt(1.0 - high * high));
    let side = normalize(vec3<f32>(-from_.z, 0.0, from_.x)) * select(-1.0, 1.0, r.x * 7.0 - floor(r.x * 7.0) > 0.5);
    let way = normalize(side * 0.85 - cross(from_, side) * sign(cross(from_, side).y) * 0.5);
    let along = dot(d - from_, way);
    let off = abs(dot(d, cross(from_, way)));
    let behind = 0.42 * u - along;
    if off > 0.004 || behind < 0.0 || behind > 0.16 || dot(d, from_) < 0.0 {
        return 0.0;
    }
    return (1.0 - smoothstep(0.0004, 0.0016, off)) * sq(1.0 - behind / 0.16) * (1.0 - u * u) * 2.2;
}

fn moon_light(d: vec3<f32>, m: vec3<f32>) -> vec4<f32> {
    let across = normalize(cross(vec3<f32>(0.0, 0.0, 1.0), m));
    let up = cross(m, across);
    let radius = 0.052;
    let q = vec2<f32>(dot(d, across), dot(d, up)) / radius;
    let r2 = dot(q, q);
    if r2 > 1.0 {
        return vec4<f32>(0.0);
    }
    let n = vec3<f32>(q, sqrt(1.0 - r2));
    // Full at phase 0, new at 4: the sunlit side goes round.
    let turn = f32(frame.moon_phase) * PI / 4.0;
    let lit = smoothstep(-0.05, 0.25, dot(n, vec3<f32>(-sin(turn), 0.0, cos(turn))));
    let seas = textureSampleLevel(land, land_sampler, q * 0.055 + vec2<f32>(0.31, 0.62), 0.0).g;
    let pits = textureSampleLevel(puffs, puffs_sampler, n * 0.32 + vec3<f32>(0.5), 0.0).b;
    let ground = mix(0.45, 1.0, smoothstep(0.30, 0.62, seas)) * (0.78 + 0.3 * pits);
    let edge = 1.0 - smoothstep(0.93, 1.0, r2);
    return vec4<f32>(vec3<f32>(1.0, 0.98, 0.90) * (ground * lit * 1.15 + 0.012), edge);
}

// The End's sky: a torn band of violet and teal light, and stars.
fn end_lights(d: vec3<f32>) -> vec3<f32> {
    let wide = textureSampleLevel(puffs, puffs_sampler, d * 0.23 + vec3<f32>(0.5), 0.0);
    let fine = textureSampleLevel(puffs, puffs_sampler, d * 0.71 + wide.rgb * 0.18, 0.0);
    let band = exp(-sq(dot(d, vec3<f32>(0.36, 0.66, 0.66)) * 2.3 + (wide.g - 0.5) * 1.3));
    let much = band * smoothstep(0.25, 0.95, fine.r * 0.6 + wide.r * 0.5);
    let hue = mix(vec3<f32>(0.34, 0.10, 0.62), vec3<f32>(0.05, 0.42, 0.46), smoothstep(0.35, 0.70, fine.g));
    return hue * (much * 0.55) + star_light(d) * (0.7 * stars);
}

fn sky(input: SkyInput) -> vec4<f32> {
    if frame.dimension == 0 && frame.eye_in == 1u {
        return vec4<f32>(murk(), input.color.a);
    }
    if is_other() && frame.eye_in == 0u {
        var c = other_sky(input.direction);
        if frame.dimension == 1 {
            c += end_lights(input.direction);
        }
        return vec4<f32>(c * (1.0 - max(frame.blindness, frame.darkness)), input.color.a);
    }
    if frame.dimension != 0 || frame.eye_in != 0u {
        return input.color;
    }
    let d = input.direction;
    var c = sky_color(d);
    let cover = clouds_toward(d);
    if cover.a < 0.95 {
        let high = high_clouds(d);
        c = mix(c, high.rgb, high.a);
    }
    let clear = (1.0 - frame.rain) * smoothstep(-0.02, 0.03, d.y);
    if cover.a < 0.99 && clear > 0.0 {
        let night = 1.0 - smoothstep(-0.20, -0.02, frame.sun_direction.y);
        if night > 0.0 && stars > 0.0 {
            c += (star_light(d) + vec3<f32>(0.85, 0.95, 1.0) * falling_star(d)) * night * stars * clear * smoothstep(0.0, 0.25, d.y);
        }
        let toward = dot(d, frame.sun_direction);
        if toward > 0.9 {
            let low = 1.0 - smoothstep(0.0, 0.35, frame.sun_direction.y);
            let tone = mix(vec3<f32>(1.0, 0.93, 0.78), vec3<f32>(1.0, 0.50, 0.18), low);
            let edge = 1.0 - 0.00095 * sun_size * sun_size;
            c += tone * (smoothstep(edge, edge + 0.00016, toward) * 14.0 + pow(toward, 900.0) * 0.9 + pow(toward, 90.0) * 0.16) * clear;
        }
        let near_moon = dot(d, frame.moon_direction);
        if near_moon > 0.99 && night > 0.0 {
            let m = moon_light(d, frame.moon_direction);
            c = mix(c, m.rgb + c * 0.5, m.a * night * clear) + vec3<f32>(0.10, 0.13, 0.19) * pow(near_moon, 700.0) * night * clear;
        }
    }
    c = mix(c, cover.rgb, cover.a);
    // Blindness and darkness close in on the sky too.
    return vec4<f32>(c * (1.0 - max(frame.blindness, frame.darkness)), input.color.a);
}
