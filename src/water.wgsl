// Water: waves, the sky and its clouds in it, the sun's glint, and clear shallows that turn to turquoise and then blue.
override water_waves: f32 = 1.0;
override water_clarity: f32 = 1.0;
//#if standard ultra rt
override reflections: bool = true;
//#end

// The world point given here starts over every 4096 blocks and the time every hour: whole waves must fit in both, or all
// water would jump there. So lengths are 4096 / n, and speeds n / 3600.
const TURN: f32 = 2.0 * PI / 4096.0;
const BEAT: f32 = 2.0 * PI / 3600.0;

// The slope of the water at a world point `away` blocks off. Each wave fades out where a pixel would hold too much of
// it: far water would show stripes.
fn wave_slope(p: vec2<f32>, away: f32) -> vec2<f32> {
    let t = frame.time;
    let far = away * away;
    var s = vec2<f32>(0.0);
    s += vec2<f32>(0.80, 0.60) * cos(dot(p, vec2<f32>(469.0, 352.0)) * TURN + t * 573.0 * BEAT) * 0.026 / (1.0 + far * 0.000204);
    s += vec2<f32>(-0.45, 0.89) * cos(dot(p, vec2<f32>(-616.0, 1218.0)) * TURN + t * 917.0 * BEAT) * 0.022 / (1.0 + far * 0.000494);
    // Ripples that cross each other.
    let near = 1.0 / (1.0 + far * 0.0016);
    let a = textureSampleLevel(land, land_sampler, p * (108.0 / 4096.0) + vec2<f32>(41.0, 26.0) * (t / 3600.0), 0.0).ba;
    let b = textureSampleLevel(land, land_sampler, p.yx * (178.0 / 4096.0) + vec2<f32>(-53.0, 33.0) * (t / 3600.0), 0.0).ba;
    s += (a - vec2<f32>(0.5)) * 0.17 * near + (b.yx - vec2<f32>(0.5)) * 0.15 * near;
    return s * water_waves;
}

//#if standard ultra rt
// How far ahead of the camera a point of this depth lies.
fn view_distance(depth: f32) -> f32 {
    return frame.projection[3][2] / max(depth + frame.projection[2][2], 1e-6);
}
//#end

//#if ultra rt
// Follows a mirrored ray over the picture: rgb what it meets, a how sure that is.
fn screen_mirror(position: vec3<f32>, way: vec3<f32>) -> vec4<f32> {
    let size = vec2<f32>(textureDimensions(opaque_depth));
    let start = (frame.view * vec4<f32>(position, 0.0)).xyz;
    let dir = (frame.view * vec4<f32>(way, 0.0)).xyz;
    if dir.z > 0.5 {
        return vec4<f32>(0.0); // back at the camera: nothing there is in the picture
    }
    var step = 0.35 + 0.03 * length(position);
    var t = step * (0.4 + grain);
    var before = 0.0;
    for (var i = 0; i < 20; i++) {
        let p = start + dir * t;
        let clip = frame.projection * vec4<f32>(p, 1.0);
        if clip.w <= 0.05 {
            break;
        }
        let uv = clip.xy / clip.w * vec2<f32>(0.5, -0.5) + vec2<f32>(0.5);
        if any(uv <= vec2<f32>(0.0)) || any(uv >= vec2<f32>(1.0)) {
            break;
        }
        let there = view_distance(textureLoad(opaque_depth, vec2<i32>(uv * size), 0));
        let past = -p.z - there;
        if past > 0.0 {
            if past < step * 1.6 + 0.4 {
                // Halve the way back to where the ray went in.
                var lo = before;
                var hi = t;
                var hit = uv;
                for (var k = 0; k < 4; k++) {
                    let mid = 0.5 * (lo + hi);
                    let q = start + dir * mid;
                    let c = frame.projection * vec4<f32>(q, 1.0);
                    let at = c.xy / c.w * vec2<f32>(0.5, -0.5) + vec2<f32>(0.5);
                    if -q.z > view_distance(textureLoad(opaque_depth, vec2<i32>(at * size), 0)) {
                        hi = mid;
                        hit = at;
                    } else {
                        lo = mid;
                    }
                }
                let rim = min(min(hit.x, 1.0 - hit.x) * 8.0, min(hit.y, 1.0 - hit.y) * 8.0);
                return vec4<f32>(textureLoad(opaque_color, vec2<i32>(hit * size), 0).rgb, sat1(rim) * sat1((0.5 - dir.z) * 4.0));
            }
        }
        before = t;
        step *= 1.22;
        t += step;
    }
    return vec4<f32>(0.0);
}
//#end

// The light the waves gather on the ground below, about 1 on average.
fn caustics(p: vec2<f32>) -> f32 {
    let t = frame.time;
    let a = textureSampleLevel(land, land_sampler, p * (132.0 / 4096.0) + vec2<f32>(43.0, 29.0) * (t / 3600.0), 0.0).ba - vec2<f32>(0.5);
    let b = textureSampleLevel(land, land_sampler, p.yx * (171.0 / 4096.0) + vec2<f32>(-50.0, 36.0) * (t / 3600.0) + a * 0.05, 0.0).ba - vec2<f32>(0.5);
    let l = 1.0 - sat1(length(a + b.yx) * 3.4);
    return 0.62 + 2.6 * l * l * l;
}

fn water(input: MaterialInput) -> vec4<f32> {
    let away = length(input.position);
    let view = input.position / max(away, 1e-3);
    let slope = wave_slope(input.position.xz + vec2<f32>(vec2<i32>(frame.camera_block.x, frame.camera_block.z) & vec2<i32>(4095)) + frame.camera_fraction.xz, away);
    let n = normalize(vec3<f32>(-slope.x, 1.0, -slope.y));
    var r = reflect(view, n);
    r.y = abs(r.y);
    let l = light_at(input.position, vec3<f32>(0.0, 1.0, 0.0), 1.0, input.light, input.colored_light, input.lightmap);
    let light = l.beam * 0.75 + l.around;

    // The biome's water, pulled toward a clear turquoise.
    let biome = input.shaded_tint.rgb / max(max(input.shaded_tint.r, max(input.shaded_tint.g, input.shaded_tint.b)), 1e-3);
    var hue = mix(vec3<f32>(0.02, 0.52, 0.66), biome, 0.38);
    // Under rain clouds it turns to slate.
    hue = mix(hue, luma(hue) * vec3<f32>(0.80, 1.00, 1.15), 0.45 * frame.rain);
    let deep = hue * vec3<f32>(0.13, 0.20, 0.30) * light;

    var body = deep;
//#if lite
    // Nothing is known of what lies below: the engine blends it, seen more from above than along the water.
    let steep = sat1(-view.y);
    body = hue * vec3<f32>(0.16, 0.34, 0.40) * light;
    var cover = mix(0.86, 0.66 / max(water_clarity, 0.3), steep);
    cover = clamp(cover, 0.3, 0.95);
//#else
    var cover = 1.0;
    // The waves' slope as seen on the screen, to bend what shows in and through the water.
    let lean = (frame.view * vec4<f32>(n.x, 0.0, n.z, 0.0)).xy * vec2<f32>(1.0, -1.0);
    let size = vec2<f32>(textureDimensions(opaque_depth));
    var spot = vec2<i32>(input.screen * size);
    let ground = textureLoad(opaque_depth, spot, 0);
    let own = max(-(frame.view * vec4<f32>(input.position, 0.0)).z, 1e-3);
    // A ray near the picture's edge is longer than its depth says.
    let stretch = away / own;
    var thick = max(view_distance(ground) - own, 0.0) * stretch;
    let bent = clamp(input.screen + lean * 0.22 * min(thick, 1.0) / (1.0 + 0.15 * away), vec2<f32>(0.0), vec2<f32>(0.999));
    let bent_spot = vec2<i32>(bent * size);
    let bent_thick = view_distance(textureLoad(opaque_depth, bent_spot, 0)) - own;
    // What stands in front of the water, or at its edge, must not smear into it.
    if bent_thick > 0.1 {
        spot = bent_spot;
        thick = bent_thick * stretch;
    }
    let floor_at = input.position + view * min(thick, 80.0);
    thick = min(thick, 80.0) / max(water_clarity, 0.2);
    // Water swallows red first, then green: shallows go turquoise, depths blue.
    let clear = exp(-thick * (vec3<f32>(0.36, 0.075, 0.050) + 0.05 * (vec3<f32>(1.0) - biome)));
    var below = textureLoad(opaque_color, spot, 0).rgb;
    if thick < 24.0 && l.beam.g > 0.01 {
        // The height leans in, or a wall under water would show stripes.
        let p = floor_at.xz + (floor_at.y + frame.camera_position.y) * vec2<f32>(0.62, 0.47) + vec2<f32>(vec2<i32>(frame.camera_block.x, frame.camera_block.z) & vec2<i32>(4095)) + frame.camera_fraction.xz;
        below *= mix(1.0, caustics(p), smoothstep(0.05, 0.8, thick) * exp(-thick * 0.12) * sat1(l.beam.g * 0.8));
    }
    body = below * clear + deep * (vec3<f32>(1.0) - exp(-thick * vec3<f32>(0.20, 0.13, 0.10)));
//#end

    // Off the surface: the sky with its clouds, and the world in the water's mirror.
    let fresnel = mirror_share(dot(-view, n));
    // Little sky light means a roof: there the sky must not show.
    var amount = fresnel * smoothstep(0.1, 0.9, input.light.y);
    var shown = frame.fog_color;
    if frame.dimension == 0 {
        shown = sky_and_clouds(r);
    }
//#if super
//#else
//#if standard ultra rt
    if reflections && frame.has_reflection == 1u {
        // The mirror is one level plane, right only for water at its height.
        let off = abs(input.position.y + frame.camera_position.y - frame.water_plane);
        let level = (1.0 - smoothstep(0.05, 0.2, off)) * step(0.99, input.normal.y);
        let uv = clamp(input.screen + lean * 0.45 / (1.0 + 0.05 * away), vec2<f32>(0.002), vec2<f32>(0.998));
        let seen = textureSampleLevel(reflection, reflection_sampler, uv, 0.0);
        let solid = clamp(seen.a, 0.0, 1.0) * level;
        // The mirror's land has vanilla's light: bring it to this pack's.
        let tone = mix(vec3<f32>(luma(sky_light()) * 1.2 + 0.03), beam_color() * 0.55 + sky_light(), 0.5);
        shown = mix(shown, min(seen.rgb * tone / max(luma(frame.sky_color) * 1.6 + 0.25, 0.25), vec3<f32>(4.0)), solid);
        amount = mix(amount, fresnel, solid);
    }
//#end
//#end
//#if ultra rt
    if reflections {
        var met = vec4<f32>(0.0);
//#if rt
        if frame.has_ray_tracing == 1u {
            // The rays' world ends some 130 blocks away: a ray that meets nothing leaves the sky and the far land of the level mirror.
            met = trace_mirror(input.position, r);
        } else {
            met = screen_mirror(input.position, r);
        }
//#else
        met = screen_mirror(input.position, r);
//#end
        shown = mix(shown, met.rgb, met.a);
        amount = mix(amount, fresnel, met.a);
    }
//#end
    var color = mix(body, shown, amount);

    // The sun on the waves. Away from the light the power below is nothing.
    var glint = 0.0;
    let mirrored = dot(r, frame.light_direction);
    if mirrored > 0.985 {
        glint = pow(mirrored, 900.0) * 9.0;
    }
    if glint > 0.001 {
        color += l.beam * glint;
    }
    return vec4<f32>(color, clamp(mix(cover, 1.0, amount) + glint, 0.0, 1.0));
}
