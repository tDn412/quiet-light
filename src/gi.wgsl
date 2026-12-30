// Reads the bounced light the probes hold (gi_places.wgsl, before/probes.wgsl).

// The light a probe holds for a surface turned this way; `share`: how much of it each axis has.
fn face_light(at: u32, normal: vec3<f32>, share: vec3<f32>) -> vec3<f32> {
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
    return c;
}

// The bounced light on a surface at a camera-relative point, and in w how sure that is: 0 past the grid and where no probe is.
fn bounced(position: vec3<f32>, normal: vec3<f32>) -> vec4<f32> {
    let far = abs(position);
//#if super
    let fade = (1.0 - smoothstep(48.0, 61.0, max(far.x, far.z))) * (1.0 - smoothstep(22.0, 29.0, far.y));
//#else
    // Horizon's grid of blocks moves in steps of 16 and may end 48 blocks away.
    let fade = (1.0 - smoothstep(34.0, 46.0, max(far.x, far.z))) * (1.0 - smoothstep(22.0, 29.0, far.y));
//#end
    if fade <= 0.0 {
        return vec4<f32>(0.0);
    }
    // Half a block out from a block's face lies the middle of the cell before it.
    let q = position + normal * 0.5 + frame.camera_fraction - vec3<f32>(0.5);
    let lo = floor(q);
    let f = q - lo;
    let w = frame.camera_block + vec3<i32>(lo);
    let share = normal * normal;
    var sum = vec3<f32>(0.0);
    var total = 0.0;
//#if super
    for (var i = 0; i < 8; i++) {
        let o = vec3<i32>(i & 1, (i >> 1u) & 1, (i >> 2u) & 1);
        let part = select(vec3<f32>(1.0) - f, f, o == vec3<i32>(1));
        // Never quite nothing: in the middle of a floor tile a fence stands on, the cells beside it still count.
        let much = max(part.x * part.y * part.z, 0.0005);
        let at = probe_slot(w + o);
        if probes[at] == PROBE_NONE || probes[at + 6u] != probe_place(w + o) {
            continue;
        }
        sum += face_light(at, normal, share) * much;
        total += much;
    }
//#else
    // A block's face looks one way and needs one number of each probe.
    let straight = max(share.x, max(share.y, share.z)) > 0.9999;
    let side = select(select(select(5u, 4u, normal.z > 0.0), select(3u, 2u, normal.y > 0.0), share.y > 0.5), select(1u, 0u, normal.x > 0.0), share.x > 0.5);
    for (var i = 0; i < 16; i++) {
        let o = vec3<i32>(i & 1, (i >> 1u) & 1, (i >> 2u) & 1);
        let part = select(vec3<f32>(1.0) - f, f, o == vec3<i32>(1));
        // In the middle of a floor tile a fence stands on, no cell with a share has light: then those beside it count.
        var much = part.x * part.y * part.z;
        if i >= 8 {
            if i == 8 && total > 0.0 {
                break;
            }
            much = 0.0005;
        } else if much < 0.002 {
            continue;
        }
        let at = probe_slot(w + o);
        let v = probes[at + side];
        if v == PROBE_NONE || probes[at + 6u] != probe_place(w + o) {
            continue;
        }
        if straight {
            sum += spread_out(v) * much;
        } else {
            sum += face_light(at, normal, share) * much;
        }
        total += much;
    }
//#end
    return vec4<f32>(sum / max(total, 0.0005), select(0.0, 1.0, total > 0.0)) * fade;
}
