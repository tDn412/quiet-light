// Shared helpers for every edition and every stage.
//
// Colours are linear light, 1.0 is vanilla's white. "Sky map" and "clouds" are worked out once a frame
// by before/sky.wgsl and before/clouds.wgsl; sky_read.wgsl reads them.

const PI: f32 = 3.14159265;

fn luma(c: vec3<f32>) -> f32 {
    return dot(c, vec3<f32>(0.2126, 0.7152, 0.0722));
}
// x squared: WGSL leaves pow() of a negative number undefined.
fn sq(x: f32) -> f32 {
    return x * x;
}
fn sat1(x: f32) -> f32 {
    return clamp(x, 0.0, 1.0);
}
// Linear light -> vanilla's display gamma (2.2) and back: the space a look is written in.
fn to_display(c: vec3<f32>) -> vec3<f32> {
    return pow(max(c, vec3<f32>(0.0)), vec3<f32>(1.0 / 2.2));
}
fn to_linear(c: vec3<f32>) -> vec3<f32> {
    return pow(max(c, vec3<f32>(0.0)), vec3<f32>(2.2));
}

// Stable hashes in 0..1.
fn hash12(p: vec2<f32>) -> f32 {
    var p3 = fract(vec3<f32>(p.x, p.y, p.x) * 0.1031);
    p3 += dot(p3, p3.yzx + vec3<f32>(33.33));
    return fract((p3.x + p3.y) * p3.z);
}
fn hash32(p: vec2<f32>) -> vec3<f32> {
    var p3 = fract(vec3<f32>(p.x, p.y, p.x) * vec3<f32>(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yxz + vec3<f32>(33.33));
    return fract((p3.xxy + p3.yzz) * p3.zyx);
}

// The next point of a spiral that spreads points evenly over a disc: turned by the golden angle, without a sine for each.
fn next_turn(v: vec2<f32>) -> vec2<f32> {
    return vec2<f32>(-0.7373688 * v.x - 0.6754903 * v.y, 0.6754903 * v.x - 0.7373688 * v.y);
}

// The upper half of all directions as one square, and back: the horizon is the square's border.
fn dome_uv(d: vec3<f32>) -> vec2<f32> {
    let p = d.xz / (abs(d.x) + abs(d.z) + max(d.y, 0.0));
    return vec2<f32>(p.x + p.y, p.x - p.y) * 0.5 + vec2<f32>(0.5);
}
fn dome_direction(uv: vec2<f32>) -> vec3<f32> {
    let e = uv * 2.0 - vec2<f32>(1.0);
    let p = vec2<f32>(e.x + e.y, e.x - e.y) * 0.5;
    return normalize(vec3<f32>(p.x, max(1.0 - abs(p.x) - abs(p.y), 0.0), p.y));
}

// Vanilla's brightness curve for a light level.
fn light_curve(level: vec2<f32>) -> vec2<f32> {
    return level / (4.0 - 3.0 * level);
}

// How much a smooth surface mirrors, by the cosine of the angle it is seen at (Schlick, for water).
fn mirror_share(cosine: f32) -> f32 {
    let x = 1.0 - clamp(cosine, 0.0, 1.0);
    let x2 = x * x;
    return 0.02 + 0.98 * x2 * x2 * x;
}

// 1 while the view is the open Overworld's, 0 in water, lava, powder snow, blindness, darkness and other dimensions.
fn open_air() -> bool {
    return frame.dimension == 0 && frame.eye_in == 0u && frame.blindness <= 0.0 && frame.darkness_factor <= 0.0; // `darkness` beats, this holds
}

// The clouds' place and drift. The noise repeats every CLOUD_TILE blocks, and the wind carries it a whole number of
// tiles an hour, which is when `frame.time` starts over.
const CLOUD_TILE: f32 = 4096.0;
const CLOUD_BASE: f32 = 330.0;
const CLOUD_THICK: f32 = 130.0;

fn cloud_drift() -> vec2<f32> {
    return vec2<f32>(frame.time * (CLOUD_TILE * 3.0 / 3600.0), frame.time * (CLOUD_TILE / 3600.0));
}
// The camera's place among the clouds: exact far from the world's origin too.
fn cloud_camera() -> vec3<f32> {
    let b = vec2<f32>(vec2<i32>(frame.camera_block.x, frame.camera_block.z) & vec2<i32>(4095));
    let p = fract((b + frame.camera_fraction.xz + cloud_drift()) / CLOUD_TILE) * CLOUD_TILE;
    return vec3<f32>(p.x, frame.camera_position.y, p.y);
}

// What lights the clouds: the sun until it stands well below the horizon, then the moon.
fn cloud_light() -> vec3<f32> {
    return select(frame.moon_direction, frame.sun_direction, frame.sun_direction.y > -0.09);
}

// How far the sun's path leans from straight overhead, in degrees: `sun_path_rotation` in pack.toml.
const SUN_TILT: f32 = 25.0;

// The share of vanilla's light a face keeps for the way it faces, in linear light.
fn face_shade(n: vec3<f32>) -> f32 {
    let m = abs(n);
    if m.y >= m.x && m.y >= m.z {
        // The Nether's ceilings are nearly as light as its floors.
        return select(select(0.2176, 0.7931, frame.dimension == -1), 1.0, n.y > 0.0);
    }
    return select(0.3250, 0.6121, m.z > m.x);
}
