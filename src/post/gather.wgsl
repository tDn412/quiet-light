// Gathers frames: each is drawn a fraction of a pixel aside (`[frame] jitter`), and together they show smooth outlines,
// calm leaves, and soft shadows out of a few samples a frame.

// Weighs bright pixels less, so that a single one does not flicker.
fn calm(c: vec3<f32>) -> vec3<f32> {
    return c / (1.0 + luma(c));
}
fn wake(c: vec3<f32>) -> vec3<f32> {
    return c / max(1.0 - luma(c), 1e-3);
}
fn split(c: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(0.25 * c.r + 0.5 * c.g + 0.25 * c.b, 0.5 * (c.r - c.b), 0.5 * c.g - 0.25 * (c.r + c.b));
}
fn join(c: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(c.x + c.y - c.z, c.x + c.z, c.x - c.y - c.z);
}

// Last frame's picture between texels, sharper than bilinear.
fn earlier(uv: vec2<f32>, size: vec2<f32>) -> vec3<f32> {
    let at = uv * size;
    let mid = floor(at - vec2<f32>(0.5)) + vec2<f32>(0.5);
    let f = at - mid;
    let w0 = f * (vec2<f32>(-0.5) + f * (vec2<f32>(1.0) - 0.5 * f));
    let w1 = vec2<f32>(1.0) + f * f * (vec2<f32>(-2.5) + 1.5 * f);
    let w2 = f * (vec2<f32>(0.5) + f * (vec2<f32>(2.0) - 1.5 * f));
    let w3 = f * f * (vec2<f32>(-0.5) + 0.5 * f);
    let w = w1 + w2;
    let a = (mid - vec2<f32>(1.0)) / size;
    let b = (mid + w2 / w) / size;
    let c = (mid + vec2<f32>(2.0)) / size;
    var sum = textureSampleLevel(gathered_previous, linear_sampler, b, 0.0).rgb * (w.x * w.y);
    sum += textureSampleLevel(gathered_previous, linear_sampler, vec2<f32>(b.x, a.y), 0.0).rgb * (w.x * w0.y);
    sum += textureSampleLevel(gathered_previous, linear_sampler, vec2<f32>(a.x, b.y), 0.0).rgb * (w0.x * w.y);
    sum += textureSampleLevel(gathered_previous, linear_sampler, vec2<f32>(c.x, b.y), 0.0).rgb * (w3.x * w.y);
    sum += textureSampleLevel(gathered_previous, linear_sampler, vec2<f32>(b.x, c.y), 0.0).rgb * (w.x * w3.y);
    let total = w.x * w.y + w.x * w0.y + w0.x * w.y + w3.x * w.y + w.x * w3.y;
    return max(sum / total, vec3<f32>(0.0));
}

fn post(input: PostInput) -> vec4<f32> {
    let size = vec2<i32>(textureDimensions(previous));
    let p = clamp(vec2<i32>(input.uv * vec2<f32>(size)), vec2<i32>(0), size - vec2<i32>(1));
    // The picture around the pixel: its mean and spread bound what the past may say. The nearest of the
    // surfaces there says how the pixel moved, so that an outline takes its own past along.
    var mean = vec3<f32>(0.0);
    var square = vec3<f32>(0.0);
    var here = vec3<f32>(0.0);
    var near = -1.0;
    var spot = p;
    for (var i = 0; i < 9; i++) {
        let q = clamp(p + vec2<i32>(i % 3 - 1, i / 3 - 1), vec2<i32>(0), size - vec2<i32>(1));
        let c = split(calm(max(textureLoad(previous, q, 0).rgb, vec3<f32>(0.0))));
        mean += c;
        square += c * c;
        if i == 4 {
            here = c;
        }
        let d = textureLoad(scene_depth, q, 0);
        if d > near {
            near = d;
            spot = q;
        }
    }
    mean /= 9.0;
    let spread = sqrt(max(square / 9.0 - mean * mean, vec3<f32>(0.0)));
    let motion = motion_at(spot);
    let uv = input.uv + motion.delta;
    if motion.kind >= 2u || (frame.reset_reasons != 0u) || any(uv < vec2<f32>(0.0)) || any(uv > vec2<f32>(1.0)) {
        return vec4<f32>(wake(join(here)), 1.0);
    }
    let past = split(calm(earlier(uv, vec2<f32>(size))));
    // Pull the past toward the middle until it fits.
    let pixels = length(motion.delta * vec2<f32>(size));
    let room = spread * mix(1.6, 1.0, sat1(pixels * 0.2)) + vec3<f32>(0.002);
    let off = abs((past - mean) / room);
    let over = max(off.x, max(off.y, off.z));
    var kept = select(past, mean + (past - mean) / over, over > 1.0);
    // A broken number in the past would stay for good: it fails every comparison.
    if !(abs(kept.x) + abs(kept.y) + abs(kept.z) < 100.0) {
        kept = here;
    }
    let fresh = mix(0.07, 0.16, sat1(pixels * 0.05));
    return vec4<f32>(max(wake(join(mix(kept, here, fresh))), vec3<f32>(0.0)), 1.0);
}
