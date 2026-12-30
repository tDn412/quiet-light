// Works out an eighth of the light probes a frame (gi.wgsl): 16 rays from each, and what they meet gives back.
// Super Ultra's rays are the graphics card's own. In Ultra and RT they walk from block to block through Horizon's grid of
// the blocks around the camera, which any card can do.
const RAYS: i32 = 16;
const WAYS: f32 = 128.0; // eight turns make a round of 128 even directions, the same every time, so that the light stands still
override lamp_light: f32 = 1.0;
override light_colour: f32 = 0.8;

// Direction `k` of 16 in turn `j` of eight: each turn alone goes all the way round and from top to bottom.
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

//#if super
//#else
override shadows: bool = true;
override coloured_glass: bool = true;
const SUN_GAIN: f32 = 1.7;
const STEPS: i32 = 44; // the most blocks a ray passes through
var<private> under_clouds: f32 = 1.0; // how much of the beam the clouds let through here

// What stops a ray: anything but air, water, listed plants, small lamps, glass and the like (ids 2 to 29 and, for stained glass, from 100 in pack.toml).
fn stops(b: GridBlock) -> bool {
    return b.filled && b.fluid != BLOCK_FLUID_WATER && b.fluid != BLOCK_FLUID_OTHER && (b.material < 2u || (b.material >= 30u && b.material < 100u));
}

// What stained glass leaves of the light that passes it.
fn tinted(m: u32) -> vec3<f32> {
    var glass = array<vec3<f32>, 16>(
        vec3<f32>(0.96, 1.00, 0.99), vec3<f32>(1.00, 0.32, 0.13), vec3<f32>(1.00, 0.23, 0.91), vec3<f32>(0.17, 0.69, 1.00),
        vec3<f32>(1.00, 0.74, 0.16), vec3<f32>(0.45, 1.00, 0.13), vec3<f32>(1.00, 0.38, 0.52), vec3<f32>(0.46, 0.55, 0.59),
        vec3<f32>(0.82, 0.82, 0.76), vec3<f32>(0.13, 0.81, 0.81), vec3<f32>(0.55, 0.17, 0.95), vec3<f32>(0.20, 0.22, 0.88),
        vec3<f32>(0.72, 0.35, 0.19), vec3<f32>(0.43, 0.70, 0.13), vec3<f32>(0.91, 0.16, 0.15), vec3<f32>(0.43, 0.43, 0.53));
    return glass[min(m - 100u, 15u)];
}

// The sun or the moon at a lit face, coloured by the stained glass before it.
fn beam_at(there: vec3<f32>, normal: vec3<f32>, open: f32) -> vec3<f32> {
    if !shadows || frame.has_shadow == 0u {
        return vec3<f32>(smoothstep(0.7, 0.95, open));
    }
    let away = length(there.xz) / max(frame.shadow_distance, 1.0);
    let k = frame.shadow_distortion;
    let grow = 1.0 + away * k / (1.0 - k);
    let p = shadow_position(there + normal * min(0.03 + 1.6 * frame.shadow_center_texel * grow * grow, 0.4));
    if away > 0.95 || any(p < vec3<f32>(0.0)) || any(p > vec3<f32>(1.0)) {
        return vec3<f32>(smoothstep(0.7, 0.95, open));
    }
    let lit = textureSampleCompareLevel(shadow_map, shadow_sampler, p.xy, p.z - 0.0002);
    if lit <= 0.0 || !coloured_glass || textureSampleCompareLevel(shadow_map_translucent, shadow_sampler, p.xy, p.z - 0.0003) > 0.99 {
        return vec3<f32>(lit);
    }
    let c = textureLoad(shadow_color, vec2<i32>(p.xy * vec2<f32>(textureDimensions(shadow_color))), 0);
    if c.a > 0.995 {
        return vec3<f32>(lit);
    }
    return lit * mix(vec3<f32>(1.0), pow(c.rgb / max(max(c.r, max(c.g, c.b)), 0.02), vec3<f32>(1.35)), sat1(c.a * 2.0));
}

// What a ray from the middle of a cell brings back; a is 1 where it flew off into the sky. `outside`: how far the cell is
// known to lie in the open, so that a ray lost in a wide cave brings no daylight.
fn met(start: vec3<f32>, way: vec3<f32>, outside: f32) -> vec4<f32> {
    let from_corner = start - block_grid.xyz;
    var cell = vec3<i32>(floor(from_corner));
    let forward = vec3<i32>(select(vec3<f32>(-1.0), vec3<f32>(1.0), way > vec3<f32>(0.0)));
    let each = abs(vec3<f32>(1.0) / select(way, vec3<f32>(1e-6), abs(way) < vec3<f32>(1e-6)));
    let into = from_corner - floor(from_corner);
    var next = select(into, vec3<f32>(1.0) - into, way > vec3<f32>(0.0)) * each;
    var b: GridBlock;
    var axis = 0;
    var gone = 0.0;
    var found = false;
    var through = vec3<f32>(1.0);
    var last = 0u;
    for (var i = 0; i < STEPS; i++) {
        axis = select(select(2, 1, next.y < next.z), select(2, 0, next.x < next.z), next.x < next.y);
        // No store to a component picked at run time: DirectX's older compiler refuses it.
        let pick = vec3<i32>(0, 1, 2) == vec3<i32>(axis);
        gone = min(next.x, min(next.y, next.z));
        next += select(vec3<f32>(0.0), each, pick);
        cell += select(vec3<i32>(0), forward, pick);
        b = block_at(cell);
        if stops(b) {
            found = true;
            break;
        }
        // Panes of one colour side by side are one glass.
        if b.material >= 100u && b.material != last {
            through *= tinted(b.material);
        }
        last = b.material;
    }
    if !found {
        if way.y <= 0.0 {
            return vec4<f32>(0.0);
        }
        // Paler toward the horizon; even over all directions it makes `land_sky` on level ground.
        return vec4<f32>(through * land_sky() * ((1.30 - 0.45 * way.y) * TRACED_SKY * outside), 1.0);
    }
    if b.fluid == BLOCK_FLUID_LAVA {
        return vec4<f32>(through * vec3<f32>(1.0, 0.36, 0.07) * 1.3, 0.0);
    }
    let normal = select(vec3<f32>(0.0), -vec3<f32>(forward), vec3<i32>(0, 1, 2) == vec3<i32>(axis));
    let there = start + way * gone;
    let w = frame.camera_block + vec3<i32>(floor(there + frame.camera_fraction - normal * 0.5));
    let front = w + vec3<i32>(normal);

    let solid = seen_slot(w);
    var colour = select(vec3<f32>(0.26, 0.25, 0.23), vec3<f32>(0.10, 0.17, 0.05), b.material == 1u);
    if seen[solid] == probe_place(w) && seen[solid + select(2u, 1u, normal.y > 0.5)] != 0u {
        colour = seen_colour(seen[solid + select(2u, 1u, normal.y > 0.5)]);
    }
    // A little more colour and more sun than there is: the eye should see where the light has been.
    colour = clamp(mix(vec3<f32>(luma(colour)), colour, 1.25), vec3<f32>(0.0), vec3<f32>(0.85));
    // How open the place before it is: as drawn there last, or by the rays its own probe lost to the sky.
    let at = probe_slot(front);
    let known = probes[at + 6u] == probe_place(front);
    var open = 0.0;
    if known {
        open = sat1(f32((probes[at + 7u] >> 16u) & 255u) / 64.0 * 1.7);
    }
    var lamp = 0.0;
    let air = seen_slot(front);
    if seen[air + 3u] == probe_place(front) {
        let level = light_curve(unpack4x8unorm(seen[air + 4u]).xy);
        lamp = level.x;
        open = level.y;
    }
    var on = vec3<f32>(0.0);
    if lamp > 0.0 {
        on = lamp_tone(there + normal * 0.5) * (pow(lamp, 1.2) * 0.80 * lamp_light);
    }
    if known && probes[at] != PROBE_NONE {
        on += spread_out(probes[at + u32(axis) * 2u + select(1u, 0u, forward[axis] < 0)]);
    }
    on += land_sky() * ((1.0 - TRACED_SKY) * pow(open, 1.25));
    let facing = dot(normal, frame.light_direction);
    let beam = land_beam() * under_clouds;
    if facing > 0.0 && beam.g > 0.0005 {
        on += beam * (SUN_GAIN * facing) * beam_at(there, normal, open);
    }
    return vec4<f32>(clamp(through * colour * on, vec3<f32>(0.0), vec3<f32>(8.0)), 0.0);
}

// Whether a surface or somebody near one could ask this cell: a block touches it, or lies a little below.
fn wanted(cell: vec3<i32>) -> bool {
    for (var i = 0; i < 27; i++) {
        let b = block_at(cell + vec3<i32>(i % 3, (i / 3) % 3, i / 9) - vec3<i32>(1));
        if i != 13 && stops(b) {
            return true;
        }
    }
    return stops(block_at(cell - vec3<i32>(0, 2, 0)));
}
//#end

fn compute(input: ComputeInput) {
//#if super
    if !input.in_bounds || frame.has_ray_tracing == 0u {
        return;
    }
//#else
    // Elsewhere there is no sun, and lava's own glow did not show for what it cost.
    if !input.in_bounds || block_grid.w == 0.0 || frame.dimension != 0 {
        return;
    }
//#end
    let size = vec3<i32>(128, 64, 128);
    let c = vec3<i32>(i32(input.cell.x), i32(input.cell.y), i32(input.cell.z * 8u + (frame.frame_index & 7u)));
    let first = frame.camera_block - size / 2;
    let w = first + ((c - first) & (size - vec3<i32>(1)));
//#if super
//#else
    // The light fades out 46 blocks away (gi.wgsl). A few more are worked out ahead of a walker, the rest would never show.
    if any(abs(w.xz - frame.camera_block.xz) > vec2<i32>(54)) {
        // Forgotten, or the light of hours ago would show on the way back.
        probes[probe_slot(w) + 6u] = 0u;
        return;
    }
//#end
    let slot = probe_slot(w);
    let place = probe_place(w);
    // Nothing to work out inside a block. Listed plants, leaves (1 to 4) and small lamps (10 to 29) leave room for light.
    let own = block_cell(vec3<f32>(w - frame.camera_block) + vec3<f32>(0.5) - frame.camera_fraction);
    let b = block_at(own);
//#if super
    let shut = b.filled && b.fluid == BLOCK_FLUID_NONE && (b.material == 0u || b.material >= 30u);
//#else
    let shut = (b.filled && b.material != 1u && (stops(b) || b.fluid == BLOCK_FLUID_LAVA)) || !wanted(own);
//#end
    if shut {
        if probes[slot] == PROBE_NONE && probes[slot + 6u] == place {
            return;
        }
        for (var i = 0u; i < 6u; i++) {
            probes[slot + i] = PROBE_NONE;
        }
        probes[slot + 6u] = place;
        probes[slot + 7u] = 0u;
        return;
    }
    var times = 0u;
    var was_open = 0u; // rays lost to the sky: this round so far, then the last whole round
    if probes[slot + 6u] == place {
        times = probes[slot + 7u] & 255u;
        was_open = probes[slot + 7u] >> 8u;
    }
    // Off the middle: crossed plants and the tops of slabs run through it.
    let start = vec3<f32>(w - frame.camera_block) - frame.camera_fraction + vec3<f32>(0.59, 0.66, 0.43);

    var face: array<vec3<f32>, 6>;
//#if super
    let overworld = frame.dimension == 0;
    let beam = land_beam() * cloud_shade(start);
    let sky = land_sky();
//#end
    var lost = 0u;
//#if super
//#else
    // As seen in this cell or in one beside it; where nobody has looked yet, as where the player is.
    var outside = smoothstep(0.0, 0.3, frame.eye_light_smooth.y);
    var looked = false;
    for (var i = 0; i < 7; i++) {
        var q = w;
        if i > 0 {
            q += select(vec3<i32>(0), vec3<i32>(1 - 2 * ((i - 1) & 1)), vec3<i32>(0, 1, 2) == vec3<i32>((i - 1) / 2));
        }
        let here = seen_slot(q);
        if seen[here + 3u] == probe_place(q) {
            outside = smoothstep(0.0, 0.2, unpack4x8unorm(seen[here + 4u]).y);
            looked = true;
            break;
        }
    }
//#end
//#if super
    let dark = false;
//#else
    under_clouds = cloud_shade(start);
    // Taken for a cave until somebody looked: what was gathered in the dark must not fade out slowly. Only until then, as
    // what is seen at the edge of daylight wavers and would start it afresh for ever.
    let dark = !looked && outside < 0.5;
    if outside >= 0.5 && (was_open & 0x10000u) != 0u {
        times = 0u;
        was_open = 0u;
    }
//#end
    // Neighbours are at different turns, so what one turn sees more of evens out between them.
    let turn = (i32(times) + w.x + w.y * 3 + w.z * 5) & 7;
    for (var k = 0; k < RAYS; k++) {
        let way = way_of(k, turn);
//#if super
        let hit = trace(start, way, 48.0);
        var light = vec3<f32>(0.0);
        if hit.distance >= 0.0 {
            let shaded = hit.albedo.rgb * hit.shaded_tint.rgb;
            let bare = shaded / face_shade(hit.normal);
            let colour = select(bare, shaded, max(bare.r, max(bare.g, bare.b)) > 1.02);
            let level = light_curve(hit.light);
            let there = hit.position + hit.normal * 0.02;
            var on = lamp_tone(there + hit.normal * 0.5) * (pow(level.x, 1.2) * 0.80 * lamp_light) + bounced(there, hit.normal).rgb;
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
//#else
        let back = met(start, way, outside);
        let light = back.rgb;
        lost += u32(back.a);
//#end
        for (var a = 0; a < 3; a++) {
            let i = a * 2 + select(1, 0, way[a] > 0.0);
            face[i] += light * abs(way[a]);
        }
    }
    // Only whole rounds count, or the light would pulse with what each turn happens to meet.
    let n = times & 7u;
    let sixes = array<vec3<i32>, 6>(vec3<i32>(1, 0, 0), vec3<i32>(-1, 0, 0), vec3<i32>(0, 1, 0), vec3<i32>(0, -1, 0), vec3<i32>(0, 0, 1), vec3<i32>(0, 0, -1));
    var beside: array<u32, 6>;
    var others = 0;
    if times >= 8u {
        for (var k = 0; k < 6; k++) {
            let q = probe_slot(w + sixes[k]);
            if probes[q] != PROBE_NONE && probes[q + 6u] == probe_place(w + sixes[k]) && (probes[q + 7u] & 255u) >= 8u {
                beside[others] = q;
                others++;
            }
        }
    }
    for (var i = 0u; i < 6u; i++) {
        var sum = face[i];
        if n > 0u {
            sum += spread_out(probes[slot + 8u + i]);
        }
        probes[slot + 8u + i] = fold(sum);
        // A quarter of all rays' worth falls on each face.
        let mean = sum / (f32(n + 1u) * f32(RAYS) * 0.25);
        if n == 7u {
            probes[slot + 14u + i] = fold(mean);
        }
        var v = mean;
        if times >= 8u {
            // Evened out with the open cells beside it, then followed gently.
            v = spread_out(probes[slot + 14u + i]);
            for (var k = 0; k < others; k++) {
                v += spread_out(probes[beside[k] + 14u + i]) * 0.6;
            }
            v = mix(spread_out(probes[slot + i]), v / (1.0 + 0.6 * f32(others)), 0.25);
        }
        probes[slot + i] = fold(v);
    }
    probes[slot + 6u] = place;
    // 0 to 64 of the 64 rays that go up in a round.
    let so_far = select(was_open & 255u, 0u, n == 0u) + lost;
    let last = select((was_open >> 8u) & 255u, so_far, n == 7u || times < 8u);
    probes[slot + 7u] = select(times + 1u, 64u + ((times + 1u) & 7u), times >= 71u) | (so_far << 8u) | (last << 16u) | select(0u, 0x1000000u, dark);
}
