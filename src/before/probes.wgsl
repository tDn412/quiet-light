// Works out an eighth of the light probes a frame (gi.wgsl): eight rays from each, and what they meet gives back.
const RAYS: i32 = 8;
const WAYS: f32 = 64.0; // each probe goes through the same 64 even directions, so that its light stands still
override lamp_light: f32 = 1.0;
override light_colour: f32 = 0.8;

// Direction `k` of eight in turn `j` of eight: each turn alone goes all the way round and from top to bottom.
fn way_of(k: i32, j: i32) -> vec3<f32> {
    let y = 1.0 - (2.0 * f32(k * 8 + j) + 1.0) / WAYS;
    let r = sqrt(max(1.0 - y * y, 0.0));
    let a = f32(k) * 2.399963 + f32((j * 5) & 7) * 0.785398;
    return vec3<f32>(cos(a) * r, y, sin(a) * r);
}

// The colour of the lamplight in a cell, as `lamp_color` in lighting.wgsl makes it.
fn lamp_tone(at: vec3<f32>) -> vec3<f32> {
    let warm = vec3<f32>(1.36, 0.94, 0.52);
    if any(abs(at) > vec3<f32>(30.0)) {
        return warm;
    }
    let c = vec3<u32>((frame.camera_block + vec3<i32>(floor(at + frame.camera_fraction))) & vec3<i32>(63));
    let v = lamps[select(262144u, 0u, (frame.frame_index & 1u) == 1u) + c.x + c.y * 64u + c.z * 4096u];
    let near = vec3<f32>(f32(v & 1023u), f32((v >> 10u) & 1023u), f32((v >> 20u) & 1023u)) / 1023.0;
    let much = smoothstep(0.004, 0.06, max(near.r, max(near.g, near.b))) * light_colour;
    return mix(warm, min(near / max(luma(near), 1e-4), vec3<f32>(2.2)), much);
}

fn compute(input: ComputeInput) {
    if !input.in_bounds || frame.has_ray_tracing == 0u {
        return;
    }
    let size = vec3<i32>(128, 64, 128);
    let c = vec3<i32>(i32(input.cell.x), i32(input.cell.y), i32(input.cell.z * 8u + (frame.frame_index & 7u)));
    let first = frame.camera_block - size / 2;
    let w = first + ((c - first) & (size - vec3<i32>(1)));
    let slot = probe_slot(w);
    let place = probe_place(w);
    // Nothing to work out inside a block. Plants, leaves (1 to 4) and lamps (10 on) leave room for light.
    let b = block_at(block_cell(vec3<f32>(w - frame.camera_block) + vec3<f32>(0.5) - frame.camera_fraction));
    if b.filled && b.fluid == BLOCK_FLUID_NONE && b.material == 0u {
        for (var i = 0u; i < 6u; i++) {
            probes[slot + i] = PROBE_NONE;
        }
        probes[slot + 6u] = place;
        probes[slot + 7u] = 0u;
        return;
    }
    var times = 0u;
    if probes[slot + 6u] == place {
        times = probes[slot + 7u];
    }
    // Off the middle: crossed plants and the tops of slabs run through it.
    let start = vec3<f32>(w - frame.camera_block) - frame.camera_fraction + vec3<f32>(0.59, 0.66, 0.43);

    var face: array<vec3<f32>, 6>;
    var weight: array<f32, 6>;
    let overworld = frame.dimension == 0;
    let beam = beam_color();
    let sky = sky_light();
    // Neighbours are at different turns, so what one turn sees more of evens out between them.
    let turn = (i32(times) + w.x + w.y * 3 + w.z * 5) & 7;
    for (var k = 0; k < RAYS; k++) {
        let way = way_of(k, turn);
        let hit = trace(start, way, 48.0);
        var light = vec3<f32>(0.0);
        if hit.distance >= 0.0 {
            let shaded = hit.albedo.rgb * hit.shaded_tint.rgb;
            let bare = shaded / face_shade(hit.normal);
            let colour = select(bare, shaded, max(bare.r, max(bare.g, bare.b)) > 1.02);
            let level = light_curve(hit.light);
            let there = hit.position + hit.normal * 0.02;
            var on = lamp_tone(there + hit.normal * 0.5) * (pow(level.x, 1.35) * 0.55 * lamp_light) + bounced(there, hit.normal);
            if overworld {
                on += sky * (0.45 * pow(level.y, 1.25));
                let facing = dot(hit.normal, frame.light_direction);
                if facing > 0.0 && hit.light.y > 0.05 && beam.g > 0.0005 {
                    on += beam * (facing * select(1.0, 0.0, trace_any(there, frame.light_direction, 160.0)));
                }
            }
            light = min(colour, vec3<f32>(0.85)) * on;
            // Lamps light the land by themselves (lamps_traced); lava lakes glow from here.
            if hit.fluid == 2u {
                light = hit.albedo.rgb * vec3<f32>(1.5, 1.1, 0.8);
            }
            light = clamp(light, vec3<f32>(0.0), vec3<f32>(8.0));
        }
        for (var a = 0; a < 3; a++) {
            let i = a * 2 + select(1, 0, way[a] > 0.0);
            face[i] += light * abs(way[a]);
            weight[i] += abs(way[a]);
        }
    }
    // At first a plain average, then a slow one: about a second at 60 frames.
    let fresh = max(1.0 / f32(times + 1u), clamp(1.0 - exp(-frame.delta_time * 8.0), 0.04, 0.20));
    for (var i = 0u; i < 6u; i++) {
        let now = face[i] / max(weight[i], 1e-3);
        let was = probes[slot + i];
        // About two of eight rays' worth falls on each face; one that got less says less.
        let say = fresh * min(weight[i] * 0.5, 1.0);
        probes[slot + i] = fold(select(mix(spread_out(was), now, say), now, times == 0u || was == PROBE_NONE));
    }
    probes[slot + 6u] = place;
    probes[slot + 7u] = select(times + 1u, 64u + ((times + 1u) & 7u), times >= 71u);
}
