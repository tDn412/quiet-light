// The sky, under Minecraft's own sun, moon, stars and clouds.
override sunset: f32 = 0.7;

fn sky(input: SkyInput) -> vec4<f32> {
    if frame.dimension != 0 {
        return input.color;
    }
    return vec4<f32>(paint_sky(input.color.rgb, input.direction, sunset), input.color.a);
}
