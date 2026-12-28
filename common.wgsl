// Shared helpers for the Quiet Light pack. Horizon loads this before every stage.

// Luminance of a display-gamma colour (sRGB / BT.709 weights), for a "look".
// The look runs in display gamma on bt709 primaries, so these fixed weights are
// correct here; stages that need primaries-correct linear luminance use
// dot(c, frame.luminance) directly.
fn lum_display(c: vec3<f32>) -> f32 {
    return dot(c, vec3<f32>(0.2126, 0.7152, 0.0722));
}

// Linear light -> vanilla's display gamma (2.2) and back: the space a look is written in.
fn to_display(c: vec3<f32>) -> vec3<f32> {
    return pow(max(c, vec3<f32>(0.0)), vec3<f32>(1.0 / 2.2));
}
fn to_linear(c: vec3<f32>) -> vec3<f32> {
    return pow(max(c, vec3<f32>(0.0)), vec3<f32>(2.2));
}

// A cheap, stable hash in 0..1 from a 2D coordinate (for grain).
fn hash12(p: vec2<f32>) -> f32 {
    var p3 = fract(vec3<f32>(p.x, p.y, p.x) * 0.1031);
    p3 += dot(p3, p3.yzx + vec3<f32>(33.33));
    return fract((p3.x + p3.y) * p3.z);
}
