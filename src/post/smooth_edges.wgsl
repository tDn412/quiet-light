// Smooths the stair steps on the outlines of blocks, plants and mobs. Horizon's own anti-aliasing
// does not run under a pack with post passes, so the pack brings its own.
//
// It looks for edges in brightness and walks along each to find where the step begins and ends, as
// FXAA does, but only where the depth bends or breaks too: block textures stay as sharp as they were.

// Brightness as the eye sees it, 0..1, with lamps brighter than white squeezed in.
fn edge_luma(uv: vec2<f32>) -> f32 {
    let l = dot(max(textureSampleLevel(previous, linear_sampler, uv, 0.0).rgb, vec3<f32>(0.0)), frame.luminance);
    return sqrt(l / (1.0 + l));
}
fn edge_depth(p: vec2<i32>, size: vec2<i32>) -> f32 {
    return textureLoad(scene_depth, clamp(p, vec2<i32>(0), size - vec2<i32>(1)), 0);
}

// The picture at this pixel, smoothed.
fn softened(input: PostInput) -> vec3<f32> {
    let size = vec2<i32>(textureDimensions(scene_depth));
    let p = vec2<i32>(input.uv * vec2<f32>(size));

    // Reversed depth runs in a straight line across a flat face, however slanted: what is left
    // after taking the line away is an outline or a corner.
    let d = edge_depth(p, size);
    let d_n = edge_depth(p + vec2<i32>(0, -1), size);
    let d_s = edge_depth(p + vec2<i32>(0, 1), size);
    let d_w = edge_depth(p + vec2<i32>(-1, 0), size);
    let d_e = edge_depth(p + vec2<i32>(1, 0), size);
    let near = max(d, max(max(d_n, d_s), max(d_w, d_e)));
    let bend = max(abs(d_n + d_s - 2.0 * d), abs(d_w + d_e - 2.0 * d)) * f32(size.y);
    if bend <= 0.4 * near {
        return input.color.rgb;
    }

    let t = 1.0 / vec2<f32>(size);
    let uv = input.uv;
    let m = edge_luma(uv);
    let n = edge_luma(uv + vec2<f32>(0.0, -t.y));
    let s = edge_luma(uv + vec2<f32>(0.0, t.y));
    let w = edge_luma(uv + vec2<f32>(-t.x, 0.0));
    let e = edge_luma(uv + vec2<f32>(t.x, 0.0));
    let top = max(m, max(max(n, s), max(w, e)));
    let range = top - min(m, min(min(n, s), min(w, e)));
    if range < max(0.03, top * 0.1) {
        return input.color.rgb;
    }
    let nw = edge_luma(uv - t);
    let se = edge_luma(uv + t);
    let ne = edge_luma(uv + vec2<f32>(t.x, -t.y));
    let sw = edge_luma(uv + vec2<f32>(-t.x, t.y));

    // Does the edge run across the screen or down it?
    let across = abs(nw + sw - 2.0 * w) + 2.0 * abs(n + s - 2.0 * m) + abs(ne + se - 2.0 * e);
    let down = abs(nw + ne - 2.0 * n) + 2.0 * abs(w + e - 2.0 * m) + abs(sw + se - 2.0 * s);
    let flat = across >= down;

    // The neighbour on the other side of the edge.
    let a = select(w, n, flat);
    let b = select(e, s, flat);
    let first = abs(a - m) >= abs(b - m);
    let step_out = select(vec2<f32>(t.x, 0.0), vec2<f32>(0.0, t.y), flat) * select(1.0, -1.0, first);
    let other = select(b, a, first);
    let middle = 0.5 * (m + other);
    let enough = 0.25 * abs(other - m);

    // Walk both ways along the line between the two pixels until the brightness changes.
    let along = select(vec2<f32>(0.0, t.y), vec2<f32>(t.x, 0.0), flat);
    let start = uv + step_out * 0.5;
    var back = 0.0;
    var ahead = 0.0;
    var back_end = 0.0;
    var ahead_end = 0.0;
    var back_done = false;
    var ahead_done = false;
    for (var i = 0; i < 8; i++) {
        let stride = select(select(1.0, 2.0, i > 2), 4.0, i > 5);
        if !back_done {
            back += stride;
            back_end = edge_luma(start - along * back) - middle;
            back_done = abs(back_end) >= enough;
        }
        if !ahead_done {
            ahead += stride;
            ahead_end = edge_luma(start + along * ahead) - middle;
            ahead_done = abs(ahead_end) >= enough;
        }
        if back_done && ahead_done {
            break;
        }
    }
    // The nearer end says how much of this pixel the other side should cover.
    let end = select(ahead_end, back_end, back < ahead);
    let crosses = (end < 0.0) != (m - middle < 0.0);
    let line = select(0.0, 0.5 - min(back, ahead) / (back + ahead), crosses);

    // Single pixels sticking out have no line to walk.
    let around = (2.0 * (n + s + w + e) + nw + ne + sw + se) / 12.0;
    let lone = smoothstep(0.0, 1.0, clamp(abs(around - m) / range, 0.0, 1.0));
    let shift = max(line, lone * lone * 0.6);
    return textureSampleLevel(previous, linear_sampler, uv + step_out * shift, 0.0).rgb;
}
