// Works out an eighth of the light probes a frame (gi.wgsl): eight rays from each, and what they meet gives back.
const RAYS: i32 = 8;
const WAYS: f32 = 64.0; // each probe goes through the same 64 even directions, so that its light stands still

fn way_of(i: f32) -> vec3<f32> {
    let y = 1.0 - (2.0 * i + 1.0) / WAYS;
    let r = sqrt(max(1.0 - y * y, 0.0));
    let a = i * 2.399963;
    return vec3<f32>(cos(a) * r, y, sin(a) * r);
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
    // Which 128-block stretch of the world the numbers there are from.
    let g = vec3<u32>((w >> vec3<u32>(7u, 6u, 7u)) & vec3<i32>(1023));
    let place = (g.x | (g.y << 10u) | (g.z << 20u)) + 1u;
    var times = 0u;
    if probes[slot + 6u] == place {
        times = probes[slot + 7u];
    }
    // Off the middle: crossed plants and the tops of slabs run through it.
    let start = vec3<f32>(w - frame.camera_block) - frame.camera_fraction + vec3<f32>(0.59, 0.66, 0.43);

    var face: array<vec3<f32>, 6>;
    var weight: array<f32, 6>;
    var inside = 0;
    let overworld = frame.dimension == 0;
    let beam = beam_color();
    let sky = sky_light();
    for (var k = 0; k < RAYS; k++) {
        let way = way_of(f32(k * 8 + i32(times & 7u)));
        let hit = trace(start, way, 48.0);
        var light = vec3<f32>(0.0);
        if hit.distance >= 0.0 {
            // Plants and leaves have no inside.
            if hit.back && hit.distance < 1.2 && (hit.material == 0u || hit.material > 4u) {
                inside++;
            }
            let shaded = hit.albedo.rgb * hit.shaded_tint.rgb;
            let bare = shaded / face_shade(hit.normal);
            let colour = select(bare, shaded, max(bare.r, max(bare.g, bare.b)) > 1.02);
            let level = light_curve(hit.light);
            let there = hit.position + hit.normal * 0.02;
            var on = vec3<f32>(1.36, 0.94, 0.52) * (pow(level.x, 1.35) * 0.55) + bounced(there, hit.normal);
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
    let solid = inside * 2 > RAYS;
    // At first a plain average, then a slow one: about a second at 60 frames.
    let fresh = max(1.0 / f32(times + 1u), clamp(1.0 - exp(-frame.delta_time * 8.0 / 1.0), 0.04, 0.35));
    for (var i = 0u; i < 6u; i++) {
        var v = PROBE_NONE;
        if !solid {
            let now = face[i] / max(weight[i], 1e-3);
            let was = probes[slot + i];
            v = fold(select(mix(spread_out(was), now, fresh), now, times == 0u || was == PROBE_NONE));
        }
        probes[slot + i] = v;
    }
    probes[slot + 6u] = place;
    probes[slot + 7u] = select(times + 1u, 64u + ((times + 1u) & 7u), times >= 71u);
}
