// Learns what the blocks in view look like, a few thousand pixels a frame: the light probes (before/probes.wgsl) ask for the
// colour of what their rays meet, seen or not in this frame.
fn compute(input: ComputeInput) {
    if !input.in_bounds {
        return;
    }
    let chance = hash32(vec2<f32>(input.cell.xy) + vec2<f32>(f32(frame.frame_index & 255u) * 1.37, 0.71));
    let uv = (vec2<f32>(input.cell.xy) + chance.xy) / vec2<f32>(input.size.xy);
    let size = vec2<i32>(textureDimensions(scene_depth));
    let texel = vec2<i32>(uv * vec2<f32>(size));
    let s = surface_at(texel);
    // The material stage marks a square face with more than 0 (`noted`).
    if !s.present || s.smoothness <= 0.0 {
        return;
    }
    let p = view_position((vec2<f32>(texel) + vec2<f32>(0.5)) / vec2<f32>(size), textureLoad(scene_depth, texel, 0));
    let off = 0.03 + 0.001 * length(p);
    if any(abs(p) > vec3<f32>(62.0, 30.0, 62.0)) {
        return;
    }
    let inside = frame.camera_block + vec3<i32>(floor(p - s.normal * off + frame.camera_fraction));
    let before = frame.camera_block + vec3<i32>(floor(p + s.normal * off + frame.camera_fraction));

    let packed = u32(s.data);
    let root = vec3<f32>(f32(packed & 255u), f32((packed >> 8u) & 255u), f32(packed >> 16u)) / 255.0;
    var colour = root * root;
    // Grass is green above and brown beside.
    let at = seen_slot(inside);
    let side = at + select(2u, 1u, s.normal.y > 0.5);
    var looks = 0u;
    if seen[at] != probe_place(inside) {
        seen[at] = probe_place(inside);
        seen[at + 1u] = 0u;
        seen[at + 2u] = 0u;
    } else if seen[side] != 0u {
        let old = seen[side];
        looks = min(old >> 27u, 30u);
        colour = mix(seen_colour(old), colour, 1.0 / f32(looks + 1u));
    }
    // Rounded by chance, or small steps would never add up.
    let v = vec3<u32>(min(sqrt(colour) * 511.0 + vec3<f32>(chance.z), vec3<f32>(511.0)));
    seen[side] = v.x | (v.y << 9u) | (v.z << 18u) | ((looks + 1u) << 27u);

    if any(before != inside) {
        let light = u32(s.smoothness) - 1u;
        let air = seen_slot(before);
        seen[air] = probe_place(before) | SEEN_AIR;
        seen[air + 1u] = light;
    }
}
