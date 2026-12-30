// Mobs, chests, items and particles: under the same light as the blocks.
fn entity(input: EntityInput) -> Surface {
//#if ultra rt
    let spot = floor(input.screen * frame.resolution) + vec2<f32>(5.588238 * f32(frame.frame_index & 31u));
//#if super
//#else
    by_face = false;
//#end
    grain = fract(52.9829189 * fract(dot(spot, vec2<f32>(0.06711056, 0.00583715))));
//#end
    let base = input.albedo.rgb * input.tint.rgb * input.shade;
    // Vanilla lays the hurt flash over the surface in display gamma, before the light.
    var color = base;
    if input.overlay.a > 0.0 {
        color = to_linear(mix(to_display(base), to_display(input.overlay.rgb), input.overlay.a));
    }
    let alpha = input.albedo.a * input.tint.a;
    if input.full_light && input.kind != 3u && frame.light_direction.y >= 0.0 && input.light.x > 0.99 {
        // Eyes and glowing layers.
        return Surface(vec4<f32>(fogged(color * 1.5, input.position, input.light.y), alpha));
    }
    if input.kind == 4u {
        // Particles have no surface to shade.
        let level = light_curve(input.light);
        var light = select(other_light(input.lightmap, input.position, vec3<f32>(0.0, 1.0, 0.0)), (land_sky() + land_beam() * 0.45) * pow(level.y, 1.5) + lamp_color(input.colored_light, input.position) * lamp_strength(level.x) + vec3<f32>(0.01), frame.dimension == 0);
        if frame.dimension == 0 {
            light = max(light, vec3<f32>(0.62, 0.66, 0.72) * frame.night_vision) * (1.0 - 0.9 * frame.darkness);
        }
        return Surface(vec4<f32>(fogged(color * light, input.position, input.light.y), alpha));
    }
    // Vanilla shades mobs by two lamps of its own; the beam brings its own shape.
    let hand = input.kind == 3u;
    let normal = select(input.normal, vec3<f32>(0.0, 1.0, 0.0), hand);
    let facing = select(max(dot(normal, frame.light_direction), 0.0), 0.75, hand);
    let l = light_at(select(input.position, vec3<f32>(0.0, -0.2, 0.0), hand), normal, facing, input.light, input.colored_light, input.lightmap);
    let bare = color / max(input.shade, 0.35);
    color = min(bare, vec3<f32>(1.0)) * l.beam * 0.92 + color * l.around;
    if hand {
        // Horizon draws the hand over the finished picture: it takes the look here.
        return Surface(vec4<f32>(to_linear(look(color, 1.0)), alpha));
    }
    return Surface(vec4<f32>(fogged(color, input.position, input.light.y), alpha));
}
