// Mobs, chests, items and particles: vanilla's colour under the same light as the blocks.
fn entity(input: EntityInput) -> Surface {
    let base = input.albedo.rgb * input.tint.rgb * input.shade;
    // Vanilla lays the hurt flash over the surface in display gamma, before the light.
    let flashed = to_linear(mix(to_display(base), to_display(input.overlay.rgb), input.overlay.a));
    var color = flashed * (input.lightmap + input.colored_light);
    // The hand has a projection of its own, and particles have no surface to shade.
    if input.kind < 3u {
        color *= relight(input.position, input.normal, dot(input.normal, frame.light_direction), input.light, input.colored_light, input.lightmap);
    }
    return Surface(vec4<f32>(color, input.albedo.a * input.tint.a));
}
