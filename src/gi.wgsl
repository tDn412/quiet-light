// Reads the bounced light the probes hold (gi_places.wgsl, before/probes.wgsl).

// The bounced light on a surface at a camera-relative point; nothing past the grid.
fn bounced(position: vec3<f32>, normal: vec3<f32>) -> vec3<f32> {
    let far = abs(position);
    let fade = (1.0 - smoothstep(48.0, 61.0, max(far.x, far.z))) * (1.0 - smoothstep(22.0, 29.0, far.y));
    if fade <= 0.0 {
        return vec3<f32>(0.0);
    }
    // Half a block out from a block's face lies the middle of the cell before it.
    let q = position + normal * 0.5 + frame.camera_fraction - vec3<f32>(0.5);
    let lo = floor(q);
    let f = q - lo;
    let w = frame.camera_block + vec3<i32>(lo);
    let share = normal * normal;
    var sum = vec3<f32>(0.0);
    var total = 0.0;
    for (var i = 0; i < 16; i++) {
        let o = vec3<i32>(i & 1, (i >> 1u) & 1, (i >> 2u) & 1);
        let part = select(vec3<f32>(1.0) - f, f, o == vec3<i32>(1));
        // In the middle of a floor tile a fence stands on, no cell with a share has light: then those beside it count.
        var much = part.x * part.y * part.z;
        if i >= 8 {
            if total > 0.0 {
                break;
            }
            much = 0.0005;
        } else if much < 0.002 {
            continue;
        }
        let at = probe_slot(w + o);
        if probes[at] == PROBE_NONE || probes[at + 6u] != probe_place(w + o) {
            continue;
        }
        var c = vec3<f32>(0.0);
        if share.x > 0.01 {
            c += spread_out(probes[at + select(1u, 0u, normal.x > 0.0)]) * share.x;
        }
        if share.y > 0.01 {
            c += spread_out(probes[at + select(3u, 2u, normal.y > 0.0)]) * share.y;
        }
        if share.z > 0.01 {
            c += spread_out(probes[at + select(5u, 4u, normal.z > 0.0)]) * share.z;
        }
        sum += c * much;
        total += much;
    }
    return sum / max(total, 0.0005) * fade;
}
