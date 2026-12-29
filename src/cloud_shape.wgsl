// The clouds' shape: how thick the cloud is at a point of cloud space (x and z as cloud_camera(), y the height).
override cloud_cover: f32 = 0.45;

// How far the sky above a place is clouded, 0..1.
fn cloud_gather(p: vec2<f32>) -> f32 {
    let cover = mix(cloud_cover, 1.0, frame.rain * 0.9);
    let g = textureSampleLevel(land, land_sampler, p / CLOUD_TILE, 0.0).r;
    return sat1((g - (1.0 - cover)) / 0.42);
}

fn cloud_density(p: vec3<f32>, gather: f32, fine: bool) -> f32 {
    let h = (p.y - CLOUD_BASE) / CLOUD_THICK;
    if h <= 0.0 || h >= 1.0 || gather <= 0.0 {
        return 0.0;
    }
    // A flat foot and a round top, taller where more has gathered.
    let top = 0.25 + 0.75 * gather;
    let body = gather * smoothstep(0.0, 0.08, h) * (1.0 - smoothstep(top * 0.35, top, h));
    let billow = textureSampleLevel(puffs, puffs_sampler, p / 341.33, 0.0).r;
    var d = body * 1.35 - (1.0 - billow) * 0.85;
    if fine && d > 0.0 {
        let detail = textureSampleLevel(puffs, puffs_sampler, p / 113.78, 0.0);
        d -= (1.0 - detail.b) * 0.30 * (1.0 - sat1(d * 1.6)) + (1.0 - detail.g) * 0.10;
    }
    return sat1(d * 2.6);
}
