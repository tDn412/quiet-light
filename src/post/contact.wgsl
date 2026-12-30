// Contact darkness: how much of the open sky above a point its close surroundings hide. 0 none .. 1 all.
// This pass is smaller than the picture, so its pixels' middles lie right between the picture's, where rounding picks one
// row here and another there. So points are asked for by whole pixels, each at its own middle, or flat ground gets stripes.
fn point_of(pixel: vec2<i32>) -> vec3<f32> {
    let size = vec2<i32>(textureDimensions(scene_depth));
    let q = clamp(pixel, vec2<i32>(0), size - vec2<i32>(1));
    return view_position((vec2<f32>(q) + vec2<f32>(0.5)) / vec2<f32>(size), max(textureLoad(scene_depth, q, 0), 1e-6));
}

fn post(input: PostInput) -> vec4<f32> {
    let full = vec2<f32>(textureDimensions(scene_depth));
    // One pixel in from the picture's edge, so that there is a neighbour on every side.
    let at = clamp(vec2<i32>(input.uv * full + vec2<f32>(0.25)), vec2<i32>(1), vec2<i32>(full) - vec2<i32>(2));
    let depth = textureLoad(scene_depth, at, 0);
    if depth <= 0.0 {
        return vec4<f32>(0.0);
    }
    let p = point_of(at);
    let away = length(p);
    if away > 96.0 {
        return vec4<f32>(0.0);
    }
    // The face's normal, from the nearer neighbour on each side: the farther one may lie past an outline.
    let l = point_of(at - vec2<i32>(1, 0));
    let r = point_of(at + vec2<i32>(1, 0));
    let u = point_of(at - vec2<i32>(0, 1));
    let d = point_of(at + vec2<i32>(0, 1));
    let across = select(p - l, r - p, distance(r, p) < distance(l, p));
    let down = select(p - u, d - p, distance(d, p) < distance(u, p));
    var n = normalize(cross(down, across) + vec3<f32>(0.0, 1e-7, 0.0));
    n = select(n, -n, dot(n, p) > 0.0);
//#if standard
    // Sixteen turns in a square of four by four, which finish.wgsl averages away.
    let cell = vec2<u32>(input.pixel) & vec2<u32>(3u);
    let turn = (f32(((cell.x + cell.y * 4u) * 7u) & 15u) + 0.5) / 16.0;
//#else
    let turn = fract(52.9829189 * fract(dot(floor(input.pixel) + vec2<f32>(5.588238 * f32(frame.frame_index & 31u)), vec2<f32>(0.06711056, 0.00583715))));
//#end
    let fade = 1.0 - smoothstep(48.0, 96.0, away);
//#if rt
    if frame.has_ray_tracing == 1u {
        // One ray a pixel, spread as light from an even sky falls; the frames gather it. It starts farther off than the
        // wind moves a leaf, since rays meet leaves where they hang without wind.
        let q = hash12(input.pixel + vec2<f32>(f32(frame.frame_index & 63u) * 7.13, 3.7));
        let a = turn * 2.0 * PI;
        let z = 1.0 - 2.0 * q;
        let way = normalize(n * 1.001 + vec3<f32>(sqrt(max(1.0 - z * z, 0.0)) * vec2<f32>(cos(a), sin(a)), z));
        let far = 3.0;
        let hit = trace(p + n * (0.06 + 0.0006 * away), way, far);
        if hit.distance < 0.0 {
            return vec4<f32>(0.0, depth, 0.0, 0.0);
        }
        return vec4<f32>(fade * (1.0 - hit.distance / far), depth, 0.0, 0.0);
    }
//#end
//#if standard
    let reach = 1.1;
    let widest = 0.055;
    const POINTS = 6;
//#else
    let reach = 1.3;
    let widest = 0.16;
    const POINTS = 10;
//#end
    let size = clamp(reach * frame.projection[1][1] * 0.5 / max(away, 0.1), 0.004, widest);
    let shape = vec2<f32>(frame.resolution.y / frame.resolution.x, 1.0);
    var sum = 0.0;
    var side = vec2<f32>(cos(turn * 2.0 * PI), sin(turn * 2.0 * PI));
    for (var i = 0; i < POINTS; i++) {
        let along = (f32(i) + 0.3 + 0.7 * fract(turn * 7.0)) / f32(POINTS);
        let uv = input.uv + side * shape * size * along;
        side = next_turn(side);
        if any(uv < vec2<f32>(0.0)) || any(uv > vec2<f32>(1.0)) {
            continue;
        }
        let v = point_of(vec2<i32>(uv * full)) - p;
        let far = dot(v, v);
        sum += max(dot(v, n) - 0.02 - 0.0015 * away, 0.0) / (sqrt(far) + 0.05) * sat1(1.0 - far / (reach * reach));
    }
    return vec4<f32>(fade * sat1(sum / f32(POINTS) * 2.6), depth, 0.0, 0.0);
}
