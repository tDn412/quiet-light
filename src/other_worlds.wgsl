// The Nether and the End: the light, the haze and the sky they have of their own. Vanilla lights every side of a block
// there almost alike and hides what is far in one flat colour.
override other_worlds: bool = true;

fn is_other() -> bool {
    return other_worlds && (frame.dimension == -1 || frame.dimension == 1);
}

// The biome's own colour, as vanilla's fog tells it, at full brightness.
fn biome_hue() -> vec3<f32> {
    let c = to_display(frame.fog_color);
    return mix(vec3<f32>(1.0), c / max(max(c.r, max(c.g, c.b)), 0.02), 0.72);
}

// How near the lava sea is at a height: 1 at its shore, less the higher.
fn heat_at(height: f32) -> f32 {
    return exp(-max(height - 32.0, 0.0) / 38.0);
}

// The light on a face where vanilla's is `plain`.
fn other_light(plain: vec3<f32>, position: vec3<f32>, normal: vec3<f32>) -> vec3<f32> {
    if !is_other() {
        return plain;
    }
    let up = normal.y * 0.5 + 0.5;
    let much = luma(plain);
    if frame.dimension == -1 {
        // The biome's colour from above, embers from the lava below.
        let ember = vec3<f32>(2.5, 0.92, 0.26) * ((1.0 - up) * (0.25 + 1.35 * heat_at(position.y + frame.camera_position.y)));
        return (biome_hue() * mix(0.55, 1.75, up) + ember) * much * 1.6;
    }
    // Pale from above, violet from the void, a little teal from one side.
    let side = max(dot(normal, vec3<f32>(0.62, 0.20, -0.76)), 0.0);
    let flash = frame.end_flash * (0.15 + 0.85 * max(dot(normal, frame.end_flash_direction), 0.0));
    return (mix(vec3<f32>(0.40, 0.27, 0.80), vec3<f32>(1.28, 1.20, 1.36), up) + vec3<f32>(0.05, 0.36, 0.42) * side) * much
        + vec3<f32>(0.20, 0.13, 0.32) * flash;
}

// The air in direction `d`, without the End's stars.
fn other_sky(d: vec3<f32>) -> vec3<f32> {
    if frame.dimension == -1 {
        let hue = biome_hue();
        let low = 1.0 - smoothstep(-0.60, 0.45, d.y);
        return hue * hue * mix(0.030, 0.085, low) + vec3<f32>(0.34, 0.085, 0.014) * (low * low * heat_at(frame.camera_position.y));
    }
    let level = exp(-sq(d.y * 2.6));
    return vec3<f32>(0.006, 0.004, 0.017) + vec3<f32>(0.036, 0.017, 0.068) * level;
}
