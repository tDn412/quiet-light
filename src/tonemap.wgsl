// The last step in every edition: the look, a vignette, and a grain too fine to see that hides colour bands.
override vignette: f32 = 0.20;

fn tonemap(input: TonemapInput) -> vec3<f32> {
    var c = input.color;
    if vignette > 0.0 {
        let d = (input.uv - vec2<f32>(0.5)) * 1.414;
        c *= 1.0 - smoothstep(0.35, 1.1, dot(d, d)) * vignette;
    }
    var g = look(c, frame.headroom);
    g += vec3<f32>((hash12(input.pixel) - 0.5) / 255.0);
    return to_linear(g);
}
