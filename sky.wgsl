// A deeper blue overhead, and gold around a low sun.
override sunset: f32 = 0.7;

fn sky(input: SkyInput) -> vec4<f32> {
    if frame.dimension != 0 {
        return input.color;
    }
    let d = input.direction;
    let clear = 1.0 - frame.rain;
    let day = smoothstep(-0.05, 0.2, frame.sun_direction.y);
    let high = smoothstep(0.0, 0.8, d.y) * day * clear;
    var c = input.color.rgb * mix(vec3<f32>(1.0), vec3<f32>(0.55, 0.74, 0.97), high);

    let toward = max(dot(d, frame.sun_direction), 0.0);
    let band = exp(-abs(d.y) * 5.0);
    // Mixed, not added: over a bright sky an added gold would only burn out to white.
    let near = clamp(0.85 * pow(toward, 6.0) + 0.75 * band * (0.25 + 0.75 * toward * toward), 0.0, 0.92);
    let gold = mix(vec3<f32>(0.80, 0.30, 0.16), vec3<f32>(1.0, 0.56, 0.20), pow(toward, 4.0));
    c = mix(c, gold, near * sun_low() * clear * sunset);
    return vec4<f32>(c, input.color.a);
}
