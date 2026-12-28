// Rain and snow in the light around them: thin drops the colour of the sky, warm beside a lamp.
fn weather(input: WeatherInput) -> vec4<f32> {
    let level = input.light / (4.0 - 3.0 * input.light);
    let air = mix(frame.fog_color, frame.sky_color, 0.3);
    let light = air * (0.25 + 0.75 * level.y) + vec3<f32>(1.0, 0.66, 0.36) * level.x * 0.7
        + vec3<f32>(0.010, 0.012, 0.018);
    // Streaks right before the eye would cover the view.
    let near = smoothstep(0.5, 4.0, length(input.position));
    if input.snow {
        return vec4<f32>(min(light * 1.5, vec3<f32>(1.0)), input.color.a * 0.9 * near);
    }
    return vec4<f32>(light * vec3<f32>(1.15, 1.25, 1.40), input.color.a * 0.45 * near);
}
