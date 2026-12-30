// What a block gives off, by its [[materials]] id: the entries from 10 on in pack.toml; from 30 on, whole blocks.
fn gives(m: u32) -> vec3<f32> {
    switch select(m, m - 20u, m >= 30u) {
        case 10u: { return vec3<f32>(1.0, 0.60, 0.26); }
        case 11u: { return vec3<f32>(0.12, 0.62, 1.0); }
        case 12u: { return vec3<f32>(0.34, 1.0, 0.36); }
        case 13u: { return vec3<f32>(1.0, 0.13, 0.07); }
        case 14u: { return vec3<f32>(1.0, 0.74, 0.40); }
        case 15u: { return vec3<f32>(0.46, 0.88, 1.0); }
        case 16u: { return vec3<f32>(0.42, 1.0, 0.50); }
        case 17u: { return vec3<f32>(1.0, 0.45, 0.82); }
        case 18u: { return vec3<f32>(0.58, 0.24, 1.0); }
        case 19u: { return vec3<f32>(0.86, 0.80, 1.0); }
        case 20u: { return vec3<f32>(0.14, 0.64, 0.82); }
        default: { return vec3<f32>(0.0); }
    }
}
