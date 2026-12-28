// Shared helpers for the Quiet Light pack. Horizon loads this before every stage.

// Luminance of a display-gamma colour (sRGB / BT.709 weights), for a "look".
// The look runs in display gamma on bt709 primaries, so these fixed weights are
// correct here; stages that need primaries-correct linear luminance use
// dot(c, frame.luminance) directly.
fn lum_display(c: vec3<f32>) -> f32 {
    return dot(c, vec3<f32>(0.2126, 0.7152, 0.0722));
}

// Linear light -> vanilla's display gamma (2.2) and back: the space a look is written in.
fn to_display(c: vec3<f32>) -> vec3<f32> {
    return pow(max(c, vec3<f32>(0.0)), vec3<f32>(1.0 / 2.2));
}
fn to_linear(c: vec3<f32>) -> vec3<f32> {
    return pow(max(c, vec3<f32>(0.0)), vec3<f32>(2.2));
}

// A cheap, stable hash in 0..1 from a 2D coordinate (for grain).
fn hash12(p: vec2<f32>) -> f32 {
    var p3 = fract(vec3<f32>(p.x, p.y, p.x) * 0.1031);
    p3 += dot(p3, p3.yzx + vec3<f32>(33.33));
    return fract((p3.x + p3.y) * p3.z);
}

// How bright the sky lights the world: 1 by day, a little by night, less in rain.
fn sky_level() -> f32 {
    let day = smoothstep(-0.18, 0.15, frame.sun_direction.y);
    return mix(0.12, 1.0, day) * (1.0 - 0.35 * frame.rain);
}
// 1 while the sun is near the horizon, 0 at noon and by night.
fn sun_low() -> f32 {
    let y = frame.sun_direction.y;
    return smoothstep(-0.12, 0.04, y) * (1.0 - smoothstep(0.12, 0.55, y));
}
// How much a smooth surface mirrors, by the cosine of the angle it is seen at (Schlick, for water).
fn mirror_share(cosine: f32) -> f32 {
    let x = 1.0 - clamp(cosine, 0.0, 1.0);
    let x2 = x * x;
    return 0.03 + 0.97 * x2 * x2 * x;
}
// The colour of direct light, about 1 in brightness: warm sun, golden when low, pale blue moon.
fn beam_color() -> vec3<f32> {
    let sun = mix(vec3<f32>(1.04, 1.0, 0.93), vec3<f32>(1.35, 0.86, 0.48), sun_low());
    return select(vec3<f32>(0.85, 1.0, 1.3), sun, frame.sun_direction.y > 0.0);
}
// Direct light fades out while the sun and the moon change places at the horizon, and in rain.
fn beam_strength() -> f32 {
    if frame.dimension != 0 {
        return 0.0;
    }
    return smoothstep(0.02, 0.14, frame.light_direction.y) * (1.0 - 0.85 * frame.rain);
}

// Vanilla's sky colour in direction `d`, painted: a deeper blue overhead, and gold around a low
// sun. The sky and its reflection in water share it.
fn paint_sky(sky_color: vec3<f32>, d: vec3<f32>, sunset: f32) -> vec3<f32> {
    let clear = 1.0 - frame.rain;
    let day = smoothstep(-0.05, 0.2, frame.sun_direction.y);
    let high = smoothstep(0.0, 0.8, d.y) * day * clear;
    let c = sky_color * mix(vec3<f32>(1.0), vec3<f32>(0.55, 0.74, 0.97), high);

    // Most of the day and all night there is no gold to paint.
    let golden = sun_low() * clear * sunset;
    if golden <= 0.0 {
        return c;
    }
    let toward = max(dot(d, frame.sun_direction), 0.0);
    let band = exp(-abs(d.y) * 5.0);
    // Mixed, not added: over a bright sky an added gold would only burn out to white.
    let near = clamp(0.85 * pow(toward, 6.0) + 0.75 * band * (0.25 + 0.75 * toward * toward), 0.0, 0.92);
    let gold = mix(vec3<f32>(0.80, 0.30, 0.16), vec3<f32>(1.0, 0.56, 0.20), pow(toward, 4.0));
    return mix(c, gold, near * golden);
}
