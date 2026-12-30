// What the sky map holds now and then: a rainbow after rain, and northern lights. In the map they cost next to nothing,
// and water and fog have them too.
override aurora: f32 = 1.0;
override rainbow: bool = true;

// What the sky remembers from frame to frame: r how lately it rained, g how strong northern lights are here.
fn sky_memory() -> vec4<f32> {
    let was = textureLoad(skymap_previous, vec2<i32>(7, 258), 0);
    // Strong over cold lands every night, and faint everywhere on nights without a moon.
    // All three are 0 while the place's chunk has not come yet.
    let known = frame.temperature != 0.0 || frame.downfall != 0.0 || frame.precipitation != 0u;
    let cold = select(0.0, 1.0 - smoothstep(0.15, 0.45, frame.temperature), known);
    let dark = select(0.0, 0.6, frame.moon_phase == 4u);
    let here = max(cold, dark);
    if was.a < 0.5 {
        return vec4<f32>(0.0, here, 0.0, 1.0);
    }
    let dry = was.r * exp(-frame.delta_time / 70.0);
    return vec4<f32>(max(dry, smoothstep(0.3, 0.9, frame.rain)), mix(was.g, here, 1.0 - exp(-frame.delta_time * 0.25)), 0.0, 1.0);
}

fn rainbow_light(d: vec3<f32>, wet: f32) -> vec3<f32> {
    let sun = frame.sun_direction;
    let much = smoothstep(0.08, 0.5, wet) * sq(1.0 - frame.rain) * smoothstep(0.0, 0.10, sun.y) * smoothstep(0.01, 0.12, d.y);
    if !rainbow || much <= 0.0 {
        return vec3<f32>(0.0);
    }
    // Degrees from the point opposite the sun. The bow stands at 42, the fainter second one at 52, its colours turned round.
    let off = acos(clamp(-dot(d, sun), -1.0, 1.0)) * 180.0 / PI;
    let first = (off - 39.4) / 4.2;
    let second = (54.6 - off) / 5.4;
    let bands = vec3<f32>(0.80, 0.50, 0.22);
    let one = exp(-(vec3<f32>(first) - bands) * (vec3<f32>(first) - bands) * 22.0);
    let two = exp(-(vec3<f32>(second) - bands) * (vec3<f32>(second) - bands) * 22.0);
    // The sky inside the bow is a little brighter.
    let inside = 0.10 * (1.0 - smoothstep(38.0, 41.0, off));
    return (one * vec3<f32>(0.30, 0.24, 0.34) + two * 0.055 + vec3<f32>(inside * 0.35)) * much;
}

fn aurora_light(d: vec3<f32>, here: f32) -> vec3<f32> {
    let night = 1.0 - smoothstep(-0.28, -0.12, frame.sun_direction.y);
    let much = aurora * here * night * (1.0 - frame.rain) * smoothstep(0.03, 0.22, d.y);
    if much <= 0.003 {
        return vec3<f32>(0.0);
    }
    // Curtains: walls of light over the lines where a slow noise is even, from their sharp foot up.
    let hour = frame.time / 3600.0;
    let way = d.xz / (d.y + 0.06);
    var sum = vec3<f32>(0.0);
    for (var i = 0; i < 28; i++) {
        let h = (f32(i) + 0.5) / 28.0;
        let p = way * (1.0 + 0.55 * h);
        let bend = textureSampleLevel(land, land_sampler, p * 0.021 + vec2<f32>(5.0, 3.0) * hour, 0.0).ba - vec2<f32>(0.5);
        let line = textureSampleLevel(land, land_sampler, p * 0.026 + bend * 0.02 + vec2<f32>(-3.0, 4.0) * hour, 0.0).g - 0.5;
        let wall = exp(-sq(line * 44.0));
        let folds = 0.15 + 2.6 * sq(textureSampleLevel(land, land_sampler, p * 0.21 + vec2<f32>(17.0, -11.0) * hour, 0.0).g);
        let tall = smoothstep(0.0, 0.07, h) * exp(-h * 2.6);
        sum += mix(vec3<f32>(0.05, 0.62, 0.26), vec3<f32>(0.34, 0.10, 0.62), smoothstep(0.12, 0.75, h)) * (wall * folds * tall);
    }
    return sum * (much * 0.26);
}
