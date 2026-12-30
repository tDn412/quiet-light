// The clouds: a sixteenth of a picture of the sky's upper half each frame.
//
// The buffer holds two pictures. One is shown (sky_read.wgsl) while the other is worked out over 16 frames, all from
// where the camera stood at the first of them. A texel is four bytes: how much it hides, how much sun and how much
// sky light it shows, and how far off it is. The first 16 numbers say from where each picture was seen and
// whether it is whole.
//#if lite
const SIDE: u32 = 512u;
const STEPS: i32 = 24;
//#end
//#if standard
const SIDE: u32 = 1024u;
const STEPS: i32 = 24;
//#end
//#if ultra rt
//#if super
const SIDE: u32 = 2048u;
const STEPS: i32 = 64;
//#else
const SIDE: u32 = 1024u;
const STEPS: i32 = 40;
//#end
//#end

fn cloud_texel(at: vec2<u32>, eye: vec3<f32>) -> u32 {
    let d = dome_direction((vec2<f32>(at) + vec2<f32>(0.5)) / f32(SIDE));
    if d.y < 0.03 || eye.y > CLOUD_BASE - 5.0 {
        return 0u;
    }
    let first = (CLOUD_BASE - eye.y) / d.y;
    if first > 5200.0 {
        return 0u;
    }
    // Low over the horizon a ray stays in the layer for thousands of blocks: past some hundred it is hidden anyway.
    let length_in = min(CLOUD_THICK / d.y, 700.0);
    let stride = length_in / f32(STEPS);
    let light = normalize(vec3<f32>(cloud_light().x, max(cloud_light().y, 0.12), cloud_light().z));
    var t = first + stride * hash12(vec2<f32>(at));
    var clear = 1.0;
    var sun = 0.0;
    var air = 0.0;
    for (var i = 0; i < STEPS; i++) {
        let p = eye + d * t;
        t += stride;
        let gather = cloud_gather(p.xz);
        if gather <= 0.0 {
            continue;
        }
        let thick = cloud_density(p, gather, true);
        if thick <= 0.0 {
            continue;
        }
        // How much cloud the light crossed on its way here.
        var crossed = 0.0;
        var reach = 7.0;
        var q = p;
        for (var k = 0; k < 4; k++) {
            q += light * reach;
            crossed += cloud_density(q, cloud_gather(q.xz), k < 2) * reach;
            reach *= 1.9;
        }
        crossed *= 0.055;
        // Light that turned many times in the cloud reaches deeper than the straight beam.
        let lit = 0.72 * exp(-crossed) + 0.28 * exp(-crossed * 0.22);
        let h = (p.y - CLOUD_BASE) / CLOUD_THICK;
        let hidden = clear * (1.0 - exp(-thick * stride * 0.075));
        sun += hidden * lit;
        air += hidden * (0.64 + 0.36 * sat1(h * 1.4));
        clear -= hidden;
        if clear < 0.02 {
            clear = 0.0;
            break;
        }
    }
    let whole = 1.0 - clear;
    if whole < 0.03 {
        return 0u;
    }
    return pack4x8unorm(vec4<f32>(smoothstep(0.03, 0.5, whole) * whole, sun / whole, air / whole, sat1(first / 5200.0)));
}

override clouds_on: u32 = 1u;

fn compute(input: ComputeInput) {
    // Nobody looks at them with other clouds or none, nor in the Nether and the End.
    if !input.in_bounds || clouds_on != 1u || frame.dimension != 0 {
        return;
    }
    let part = frame.frame_index & 15u;
    let round = frame.frame_index >> 4u;
    let half = round & 1u;
    let head = 4u + half * 6u;
    var eye = cloud_camera();
    if part != 0u {
        // This picture was not begun (the buffer was cleared since): wait for the next.
        if clouds[head + 3u] != round + 2u {
            return;
        }
        eye = vec3<f32>(bitcast<f32>(clouds[head]), bitcast<f32>(clouds[head + 1u]), bitcast<f32>(clouds[head + 2u]));
    }
    let at = vec2<u32>(input.cell.x, input.cell.y + part * (SIDE / 16u));
    clouds[16u + half * SIDE * SIDE + at.y * SIDE + at.x] = cloud_texel(at, eye);
    if all(input.cell.xy == vec2<u32>(0u)) {
        if part == 0u {
            clouds[head] = bitcast<u32>(eye.x);
            clouds[head + 1u] = bitcast<u32>(eye.y);
            clouds[head + 2u] = bitcast<u32>(eye.z);
            clouds[head + 3u] = round + 2u;
        }
        if part == 15u {
            clouds[head + 4u] = round + 2u;
        }
    }
}
