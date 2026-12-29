// Rain and snow in the light around them: thin drops the colour of the sky, warm beside a lamp.
fn weather(input: WeatherInput) -> vec4<f32> {
    let level = light_curve(input.light);
    let day = smoothstep(-0.18, 0.15, frame.sun_direction.y);
    let air = mix(vec3<f32>(0.022, 0.032, 0.056), vec3<f32>(0.50, 0.56, 0.64), day);
    let light = air * (0.2 + 0.8 * level.y) + vec3<f32>(1.0, 0.66, 0.36) * level.x * 0.6;
    // Streaks right before the eye would cover the view.
    let near = smoothstep(0.5, 4.0, length(input.position));
    if input.snow {
        return vec4<f32>(light * 1.7, input.color.a * 0.9 * near);
    }
    return vec4<f32>(light * vec3<f32>(1.05, 1.15, 1.30), input.color.a * 0.38 * near);
}
