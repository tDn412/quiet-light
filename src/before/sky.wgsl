// The sky map: 256x256 of the sky's colour by direction, and below it one row of values the other stages share.
//
// The colour is one scattering of sunlight in air, haze and ozone, in closed form, plus an even share for the rest. Its
// constants were fitted to a numeric atmosphere (after Hillaire 2020); about 12% off on average.
override sky_depth: f32 = 1.0;
override sunset: f32 = 1.0;
override shadow_depth: f32 = 1.0;

const EXTINCTION = vec3<f32>(0.06149, 0.14201, 0.2714);
const RAYLEIGH = vec3<f32>(0.04642, 0.10846, 0.2648);
const HAZE: f32 = 0.0047952;

fn sunlight_through_air(height: f32) -> vec3<f32> {
    return exp(-EXTINCTION / (height + 0.028 / (1.0 + 6.0 * height)));
}

fn atmosphere(d: vec3<f32>, sun: vec3<f32>) -> vec3<f32> {
    let cosine = dot(d, sun);
    let s = max(sun.y, 0.0);
    let view = 1.0 / (max(d.y, 0.0) + 0.02148);
    let light = 1.0 / (s + 0.02672 / (1.0 + 11.57 * s));
    let g = 0.80258;
    let round = 1.0 + cosine * cosine;
    let toward = 0.01847 * round / pow(1.0 + g * g - 2.0 * g * cosine, 1.5);
    let a = exp(-EXTINCTION * light);
    let b = exp(-EXTINCTION * view);
    // Where view and light cross as much air the quotient is 0/0: its limit there.
    let gap = view - light;
    let near = abs(gap) < 0.02;
    let between = select((a - b) / select(gap, 1.0, near), EXTINCTION * sqrt(a * b), near);
    let once = (RAYLEIGH * 0.0596831 * round + vec3<f32>(HAZE * toward)) / EXTINCTION * view * between;
    let rest = (RAYLEIGH + vec3<f32>(HAZE)) / EXTINCTION * (vec3<f32>(1.0) - b) * (0.0563 * s + 0.00306) * vec3<f32>(1.0, 1.0, 1.127);
    // Below the horizon the light goes on rising from under the edge for a while.
    return 20.0 * (once + rest) * exp(min(sun.y, 0.0) * 20.0);
}

fn day_sky(d: vec3<f32>) -> vec3<f32> {
    let sun = frame.sun_direction;
    var c = atmosphere(d, sun);
    // Haze by day would wash the horizon out to white; near sunset it is what glows.
    let low = 1.0 - smoothstep(0.05, 0.45, sun.y);
    let bright = luma(c);
    // Richer colour, most of all overhead.
    let deep = smoothstep(0.0, 0.7, d.y);
    c = max(mix(vec3<f32>(bright), c, mix(1.28, 1.12, low * sunset)), vec3<f32>(0.0));
    c *= mix(vec3<f32>(1.0), vec3<f32>(0.70, 0.86, 1.06), deep * sky_depth * (1.0 - 0.6 * low));
    // Rolls the brightest part off, so that the horizon keeps its colour.
    let peak = max(c.r, max(c.g, c.b));
    c *= 0.62 / (1.0 + 0.30 * peak);
    // Air near the ground looks blue by day, not grey.
    c *= mix(vec3<f32>(1.0), vec3<f32>(0.80, 0.95, 1.10), (1.0 - deep) * (1.0 - low));
    // The pink belt that stands opposite a sun near the horizon.
    let away = 0.5 - 0.5 * dot(normalize(d.xz + vec2<f32>(1e-4)), normalize(sun.xz + vec2<f32>(1e-4)));
    let belt = exp(-sq((d.y - 0.16) / 0.12)) * away * exp(-sq(sun.y / 0.11));
    // The reddest part leans to orange.
    let red = max(c.r - 2.4 * c.g, 0.0);
    c += red * vec3<f32>(-0.14, 0.12, 0.05);
    // Dust high up scatters red light into the blue: the purple light over a sun that is setting.
    let near = 1.0 - away;
    let purple = exp(-sq((d.y - 0.26) / 0.19)) * (0.25 + 0.75 * near) * exp(-sq((sun.y + 0.01) / 0.10));
    // The blue hour: overhead the sky stays clear and deep for a while after the sun has gone.
    let blue = smoothstep(0.25, 0.85, d.y) * exp(-sq((sun.y + 0.06) / 0.08));
    return c + (vec3<f32>(0.20, 0.075, 0.12) * belt + vec3<f32>(0.120, 0.036, 0.095) * purple + vec3<f32>(0.016, 0.040, 0.120) * blue) * sunset;
}

fn night_sky(d: vec3<f32>) -> vec3<f32> {
    let night = 1.0 - smoothstep(-0.22, 0.02, frame.sun_direction.y);
    let low = exp(-max(d.y, 0.0) * 3.5);
    let toward = pow(max(dot(d, frame.moon_direction), 0.0), 8.0);
    return (mix(vec3<f32>(0.0055, 0.0110, 0.031), vec3<f32>(0.018, 0.034, 0.072), low) + vec3<f32>(0.006, 0.010, 0.019) * toward) * night;
}

fn whole_sky(d: vec3<f32>) -> vec3<f32> {
    let c = day_sky(d) + night_sky(d);
    // Rain clouds: a pale rim, dark overhead.
    let grey = luma(c) * vec3<f32>(0.84, 0.97, 1.16) * mix(0.82, 0.46, smoothstep(0.0, 0.6, d.y));
    return mix(c, grey * 1.25 * (1.0 - 0.55 * frame.thunder), frame.rain * 0.95);
}

// Light from the whole sky on a level surface.
fn sky_light() -> vec3<f32> {
    let s = max(frame.sun_direction.y, 0.0);
    var day = (pow(s, 0.55) * vec3<f32>(0.22, 0.46, 1.0) + vec3<f32>(0.095, 0.084, 0.120)) * exp(min(frame.sun_direction.y, 0.0) * 9.0);
    day = mix(vec3<f32>(luma(day)), day, 0.45);
    let night = vec3<f32>(0.064, 0.094, 0.160) * (1.0 - smoothstep(-0.25, 0.05, frame.sun_direction.y));
    // A low sun fills the shade with rose.
    let low = exp(-sq((frame.sun_direction.y - 0.05) / 0.09)) * sunset;
    let c = day * (1.35 + 0.35 * low) + night + vec3<f32>(0.230, 0.095, 0.115) * low;
    return mix(c, luma(c) * vec3<f32>(1.48, 1.68, 1.92), frame.rain * 0.9) * (1.0 - 0.35 * frame.thunder);
}

fn beam_light() -> vec3<f32> {
    // Both lights fade while the sun and the moon change places at the horizon.
    let up = smoothstep(0.0, 0.13, frame.light_direction.y);
    var c = vec3<f32>(0.150, 0.225, 0.380);
    if frame.sun_direction.y > 0.0 {
        let t = sunlight_through_air(frame.sun_direction.y);
        c = pow(t, vec3<f32>(0.80)) * vec3<f32>(1.90, 1.74, 1.52);
        // A low sun is dimmed by the air more than looks good: give some of it back.
        c *= 1.0 + 0.55 * (1.0 - smoothstep(0.1, 0.5, frame.sun_direction.y)) * sunset;
    }
    return c * up * (1.0 - 0.94 * frame.rain);
}

// How much stronger the sun and how much weaker the sky's light falls on the land, for shadows that stand out. Not in rain.
fn day_share() -> f32 {
    return shadow_depth * smoothstep(-0.02, 0.15, frame.sun_direction.y) * (1.0 - frame.rain);
}

fn compute(input: ComputeInput) {
    if !input.in_bounds {
        return;
    }
    let at = input.cell.xy;
    var c = vec4<f32>(0.0, 0.0, 0.0, 1.0);
    if at.y < 256u {
        let d = dome_direction((vec2<f32>(at) + vec2<f32>(0.5)) / 256.0);
        let memory = textureLoad(skymap_previous, vec2<i32>(7, 258), 0);
        c = vec4<f32>(whole_sky(d) + rainbow_light(d, memory.r) + aurora_light(d, memory.g), 1.0);
    } else if at.y == 258u {
        switch at.x {
            case 0u: { c = vec4<f32>(beam_light(), 1.0); }
            case 1u: { c = vec4<f32>(sky_light(), 1.0); }
            // What lights the clouds: the beam above them is a little purer than on the ground.
            case 2u: {
                let s = frame.sun_direction.y;
                let sun = pow(sunlight_through_air(max(s + 0.05, 0.0)), vec3<f32>(0.75)) * vec3<f32>(1.36, 1.26, 1.13) * smoothstep(-0.09, 0.06, s);
                let moon = vec3<f32>(0.060, 0.085, 0.140) * smoothstep(0.09, 0.25, frame.moon_direction.y);
                c = vec4<f32>((sun + moon) * (1.0 - 0.80 * frame.rain), 1.0);
            }
            case 3u: { c = vec4<f32>(sky_light() * mix(vec3<f32>(0.92, 0.92, 0.98), vec3<f32>(0.44), frame.rain * (0.6 + 0.4 * frame.thunder)), 1.0); }
            // How far the camera's biome is one it rains in, eased: puddles must not vanish at a border in one frame.
            case 4u: {
                let was = textureLoad(skymap_previous, vec2<i32>(4, 258), 0);
                let now = select(0.0, 1.0, frame.precipitation == 1u);
                c = vec4<f32>(select(now, mix(was.r, now, 1.0 - exp(-frame.delta_time * 0.7)), was.a > 0.5), 0.0, 0.0, 1.0);
            }
            case 5u: { c = vec4<f32>(beam_light() * (1.0 + 0.24 * day_share()), 1.0); }
            case 6u: { c = vec4<f32>(sky_light() * (vec3<f32>(1.0) - vec3<f32>(0.47, 0.43, 0.36) * day_share()), 1.0); }
            case 7u: { c = sky_memory(); }
            // What lights the high clouds: the sun reaches them for a while after it has set down here.
            case 8u: {
                let s = frame.sun_direction.y;
                let sun = pow(sunlight_through_air(max(s + 0.07, 0.004)), vec3<f32>(0.62)) * vec3<f32>(1.30, 1.22, 1.18) * smoothstep(-0.20, -0.02, s);
                let low = exp(-sq(s / 0.12)) * sunset;
                c = vec4<f32>(sun * (1.0 + 0.7 * low) + vec3<f32>(0.10, 0.00, 0.07) * low + vec3<f32>(0.020, 0.030, 0.052), mix(0.34, 0.62, exp(-sq(s / 0.16))));
            }
            default: {}
        }
    }
    textureStore(skymap, at, c);
}
