// Wind: leaves tremble and plants sway from the root up, in the world and in the shadow map.
//
// Only a corner's place decides how it moves, so two blocks that share a corner never come apart.
override wind: f32 = 1.0;

const LEAVES: u32 = 1u;
const PLANT: u32 = 2u;
const TALL_LOWER: u32 = 3u;
const TALL_UPPER: u32 = 4u;

// The wind at a world point, about -1..1: a lean before the wind, a sway and a quicker flutter, all in gusts that
// cross the land.
fn wind_at(p: vec3<f32>) -> vec2<f32> {
    // Whole swings an hour, when the time starts over.
    let t = frame.time * (2.0 * 3.14159265 / 3600.0);
    let gust = 0.55 + 0.45 * sin(t * 258.0 - p.x * 0.06 - p.z * 0.04);
    let sway = vec2<f32>(sin(t * 917.0 + p.x * 0.7 + p.z * 0.4), sin(t * 745.0 + p.z * 0.8 - p.x * 0.3 + 1.7));
    let flutter = vec2<f32>(sin(t * 2235.0 + p.z * 1.9 + p.y), sin(t * 1948.0 + p.x * 2.1 + p.y * 1.3));
    return (vec2<f32>(0.25, 0.17) + sway * 0.55 + flutter * 0.20) * gust * (1.0 + 0.3 * frame.rain + 0.2 * frame.thunder);
}

fn vertex(input: VertexInput) -> vec3<f32> {
    let kind = input.material;
    if wind <= 0.0 || kind == 0u || kind > TALL_UPPER {
        return input.position;
    }
    // Far off it would only shimmer.
    let calm = 1.0 - smoothstep(40.0, 64.0, length(input.position));
    if calm <= 0.0 {
        return input.position;
    }
    let w = wind_at(input.position + frame.camera_position) * wind * calm;
    if kind == LEAVES {
        return input.position + vec3<f32>(w.x, 0.4 * (w.x + w.y), w.y) * 0.055;
    }
    // `uv.y` runs down the texture: 1 at the plant's foot, which stays put. A tall plant's halves
    // meet at half its bend.
    let up = 1.0 - clamp(input.uv.y, 0.0, 1.0);
    let bend = select(select(0.5 + 0.5 * up, 0.5 * up, kind == TALL_LOWER) * 0.13, up * 0.12, kind == PLANT);
    return input.position + vec3<f32>(w.x, 0.0, w.y) * bend;
}
