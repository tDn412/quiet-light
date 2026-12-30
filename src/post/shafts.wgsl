// Light shafts: walks from the camera toward the pixel and counts how much of the way lies in the beam.
//#if standard
const STEPS: i32 = 8;
//#else
//#if super
const STEPS: i32 = 24;
//#else
const STEPS: i32 = 14;
//#end
override mist: f32 = 1.0;
//#end

fn post(input: PostInput) -> vec4<f32> {
    let beam = textureLoad(skymap, vec2<i32>(0, 258), 0).rgb;
    if frame.has_shadow == 0u || beam.g < 0.002 || !open_air() {
        return vec4<f32>(0.0);
    }
    let end = view_position(input.uv, max(input.depth, 1e-5));
    let long = max(length(end), 1e-3);
    let dir = end / long;
    //#if standard
    let reach = min(long, min(frame.shadow_distance * 0.7, 45.0));
//#else
    let reach = min(long, frame.shadow_distance * 0.7);
//#end
    // Each pixel starts at its own offset, which later passes blur away.
//#if standard
    let start = fract(52.9829189 * fract(dot(floor(input.pixel), vec2<f32>(0.06711056, 0.00583715))));
//#else
    let start = fract(52.9829189 * fract(dot(floor(input.pixel) + vec2<f32>(5.588238 * f32(frame.frame_index & 31u)), vec2<f32>(0.06711056, 0.00583715))));
    // Low ground gathers mist in the morning, in the evening and after rain.
    let damp = mist * max(1.0 - smoothstep(0.05, 0.5, abs(frame.light_direction.y)), 0.7 * frame.wetness);
//#end
    var sum = 0.0;
    for (var i = 0; i < STEPS; i++) {
        let at = dir * reach * (f32(i) + start) / f32(STEPS);
        let p = shadow_position(at);
//#if standard
        sum += textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy, p.z);
//#else
        let thick = 1.0 + 1.6 * damp * exp(-max(at.y + frame.camera_position.y - 62.0, 0.0) / 14.0);
        sum += textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy, p.z) * thick;
//#end
    }
    // Shafts show most looking toward the light.
    let toward = 0.5 + 0.5 * dot(dir, frame.light_direction);
    let amount = sum / f32(STEPS) * (reach / 64.0) * (0.06 + 0.94 * pow(toward, 6.0));
    // By a high sun the air is clear.
    let low = mix(1.0, 0.35, smoothstep(0.25, 0.8, frame.light_direction.y));
    return vec4<f32>(beam * amount * low * smoothstep(0.1, 0.7, frame.eye_light_smooth.y), 1.0);
}
