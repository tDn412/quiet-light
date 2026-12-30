// The stars, for the sky (sky.wgsl) and the End's (post/other_sky.wgsl).
override stars: f32 = 1.0;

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
