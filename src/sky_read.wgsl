// Reads what before/sky.wgsl and before/clouds.wgsl worked out: for the sky, the blocks and the entities.

//#if lite
const CLOUD_SIDE: u32 = 512u;
//#else
//#if super
const CLOUD_SIDE: u32 = 2048u;
//#else
const CLOUD_SIDE: u32 = 1024u;
//#end
//#end

override clouds_on: u32 = 1u; // Off, Quiet Light's, Minecraft's

fn beam_color() -> vec3<f32> {
    return textureLoad(skymap, vec2<i32>(0, 258), 0).rgb;
}
// The same two as they fall on the land: by day the sun stronger and the shade deeper (before/sky.wgsl).
fn land_beam() -> vec3<f32> {
    return textureLoad(skymap, vec2<i32>(5, 258), 0).rgb;
}
fn land_sky() -> vec3<f32> {
    return textureLoad(skymap, vec2<i32>(6, 258), 0).rgb;
}
fn sky_light() -> vec3<f32> {
    return textureLoad(skymap, vec2<i32>(1, 258), 0).rgb;
}

// The clear sky in direction `d`; below the horizon, the horizon's.
fn sky_color(d: vec3<f32>) -> vec3<f32> {
    let uv = clamp(dome_uv(normalize(vec3<f32>(d.x, max(d.y, 0.0), d.z) + vec3<f32>(0.0, 1e-5, 0.0))), vec2<f32>(0.5 / 256.0), vec2<f32>(255.5 / 256.0));
    let c = textureSampleLevel(skymap, land_sampler, uv * vec2<f32>(1.0, 256.0 / 260.0), 0.0).rgb;
    // Lower down there is more shaded air and less glow.
    return c * mix(vec3<f32>(1.0), vec3<f32>(0.58, 0.68, 0.82), smoothstep(0.0, 0.45, -d.y));
}

// Thin streaks of cloud far above the others: by day a few white wisps, and the last to glow after sunset.
fn high_clouds(d: vec3<f32>) -> vec4<f32> {
    if clouds_on != 1u || d.y < 0.05 || frame.rain > 0.95 {
        return vec4<f32>(0.0);
    }
    let eye = cloud_camera();
    // In tiles; whole numbers, so that nothing jumps where the clouds' place starts over.
    let p = (eye.xz + d.xz * ((2600.0 - min(eye.y, 1000.0)) / d.y)) / CLOUD_TILE;
    let where_ = textureSampleLevel(land, land_sampler, p + vec2<f32>(0.37, 0.11), 0.0).g;
    let much = smoothstep(0.46, 0.92, where_);
    if much <= 0.0 {
        return vec4<f32>(0.0);
    }
    let bend = vec2<f32>(where_ * 0.35, 0.0);
    let streak = textureSampleLevel(land, land_sampler, vec2<f32>(p.x + p.y, 3.0 * p.y - 2.0 * p.x) + bend, 0.0).g;
    let fine = textureSampleLevel(land, land_sampler, vec2<f32>(2.0 * p.x + 3.0 * p.y, 9.0 * p.y - 5.0 * p.x) + bend * 3.0, 0.0).g;
    let a = much * smoothstep(0.38, 0.95, streak * 0.68 + fine * 0.42) * smoothstep(0.05, 0.30, d.y) * (1.0 - frame.rain);
    let lit = textureLoad(skymap, vec2<i32>(8, 258), 0);
    return vec4<f32>(lit.rgb, a * lit.a);
}

// The clouds in direction `d`: rgb their light, a how much of what lies behind they hide.
fn clouds_toward(d: vec3<f32>) -> vec4<f32> {
    if clouds_on != 1u || d.y < 0.03 {
        return vec4<f32>(0.0);
    }
    let round = frame.frame_index >> 4u;
    let half = 1u - (round & 1u);
    let head = 4u + half * 6u;
    if clouds[head + 4u] != round + 1u {
        return vec4<f32>(0.0);
    }
    let eye = cloud_camera();
    let rise = CLOUD_BASE + 0.3 * CLOUD_THICK - eye.y;
    if rise < 10.0 {
        return vec4<f32>(0.0);
    }
    // The picture was seen from a little way off: look at the same place in the clouds.
    let start = vec3<f32>(bitcast<f32>(clouds[head]), bitcast<f32>(clouds[head + 1u]), bitcast<f32>(clouds[head + 2u]));
    var moved = eye - start;
    let turn = moved.xz / CLOUD_TILE;
    moved = vec3<f32>((turn.x - round_near(turn.x)) * CLOUD_TILE, moved.y, (turn.y - round_near(turn.y)) * CLOUD_TILE);
    let place = d * (rise / d.y) + moved;
    let uv = dome_uv(normalize(vec3<f32>(place.x, max(place.y, 0.1), place.z))) * f32(CLOUD_SIDE) - vec2<f32>(0.5);
    let lo = floor(uv);
    let f = uv - lo;
    let a = vec2<u32>(clamp(vec2<i32>(lo), vec2<i32>(0), vec2<i32>(i32(CLOUD_SIDE) - 1)));
    let b = min(a + vec2<u32>(1u), vec2<u32>(CLOUD_SIDE - 1u));
    let at = 16u + half * CLOUD_SIDE * CLOUD_SIDE;
    let t00 = unpack4x8unorm(clouds[at + a.y * CLOUD_SIDE + a.x]);
    let t10 = unpack4x8unorm(clouds[at + a.y * CLOUD_SIDE + b.x]);
    let t01 = unpack4x8unorm(clouds[at + b.y * CLOUD_SIDE + a.x]);
    let t11 = unpack4x8unorm(clouds[at + b.y * CLOUD_SIDE + b.x]);
    let w = vec4<f32>((1.0 - f.x) * (1.0 - f.y), f.x * (1.0 - f.y), (1.0 - f.x) * f.y, f.x * f.y);
    let whole = dot(w, vec4<f32>(t00.x, t10.x, t01.x, t11.x));
    if whole < 0.004 {
        return vec4<f32>(0.0);
    }
    // Weighed by how much cloud each texel holds: an empty neighbour has no light to add.
    let lit = (t00.yzw * (w.x * t00.x) + t10.yzw * (w.y * t10.x) + t01.yzw * (w.z * t01.x) + t11.yzw * (w.w * t11.x)) / whole;
    let toward = max(dot(d, cloud_light()), 0.0);
    // Thin edges shine when the light stands behind them.
    let rim = 1.0 + 2.2 * pow(toward, 14.0) * (1.0 - whole * 0.7) + 0.35 * toward * toward;
    let sun = textureLoad(skymap, vec2<i32>(2, 258), 0).rgb;
    let air = textureLoad(skymap, vec2<i32>(3, 258), 0).rgb;
    let c = sun * (lit.x * rim) + air * lit.y;
    // Far clouds take the colour of the air before them.
    let far = smoothstep(0.12, 0.95, lit.z);
    // Gone before the camera is so high that before/clouds.wgsl draws none, and toward the horizon, where the picture ends.
    let thin = smoothstep(46.0, 80.0, rise) * smoothstep(0.03, 0.09, d.y);
    return vec4<f32>(mix(c, sky_color(d), far * 0.85), whole * thin * (1.0 - far * far));
}
fn round_near(x: f32) -> f32 {
    return floor(x + 0.5);
}

//#if standard ultra rt
override cloud_shadows: bool = true;
// How much of the beam the clouds overhead let through.
fn cloud_shade(position: vec3<f32>) -> f32 {
    if !cloud_shadows || clouds_on != 1u || frame.light_direction.y < 0.08 {
        return 1.0;
    }
    let eye = cloud_camera();
    let rise = CLOUD_BASE + 20.0 - eye.y - position.y;
    let p = eye.xz + position.xz + frame.light_direction.xz * (rise / frame.light_direction.y);
    let cover = mix(cloud_cover, 1.0, frame.rain * 0.9);
    let g = textureSampleLevel(land, land_sampler, p / CLOUD_TILE, 0.0).r;
    // By a low light the shade would race over the land: it fades out before that.
    return 1.0 - 0.48 * smoothstep(1.0 - cover + 0.10, 1.0 - cover + 0.34, g) * smoothstep(0.08, 0.20, frame.light_direction.y);
}
//#end

// The sky with its clouds, for what mirrors it.
fn sky_and_clouds(d: vec3<f32>) -> vec3<f32> {
    let c = clouds_toward(d);
    var sky = sky_color(d);
//#if standard ultra rt
    if clouds_on == 1u && c.a < 0.95 && d.y > 0.05 && frame.rain < 0.95 {
        // Of the high clouds the waves show the glow, not the streaks.
        let eye = cloud_camera();
        let p = (eye.xz + d.xz * ((2600.0 - min(eye.y, 1000.0)) / d.y)) / CLOUD_TILE;
        let much = smoothstep(0.46, 0.92, textureSampleLevel(land, land_sampler, p + vec2<f32>(0.37, 0.11), 0.0).g);
        let lit = textureLoad(skymap, vec2<i32>(8, 258), 0);
        sky = mix(sky, lit.rgb, much * lit.a * 0.5 * smoothstep(0.05, 0.30, d.y) * (1.0 - frame.rain));
    }
//#end
    return mix(sky, c.rgb, c.a);
}

// What fills the view past the fog where it is not the sky, linear: vanilla's colour, but clear turquoise under
// open water by day.
fn murk() -> vec3<f32> {
    let vanilla = frame.fog_color;
    if frame.eye_in != 1u || frame.dimension != 0 {
        return vanilla;
    }
    let light = (luma(sky_light()) + 0.35 * luma(beam_color())) * (0.12 + 0.88 * smoothstep(0.0, 0.85, frame.eye_light_smooth.y));
    let c = vec3<f32>(0.012, 0.150, 0.225) * light + vec3<f32>(0.0004, 0.0016, 0.0030) + vec3<f32>(0.008, 0.070, 0.100) * frame.night_vision;
    return mix(c, vanilla, max(frame.blindness, frame.darkness_factor));
}

// Fog over a lit colour at a camera-relative point that gets `open` of the sky's light.
override haze: f32 = 1.0;
override mist: f32 = 1.0;
// How much of the view mist hides: it lies on low ground in the morning, in the evening and after rain.
fn mist_before(position: vec3<f32>, away: f32) -> f32 {
    let damp = mist * max(1.0 - smoothstep(0.08, 0.42, abs(frame.sun_direction.y)), 0.7 * frame.wetness);
    if damp < 0.01 {
        return 0.0;
    }
    let a = max(frame.camera_position.y - 62.0, 0.0) / 14.0;
    let b = max(frame.camera_position.y + position.y - 62.0, 0.0) / 14.0;
    let rise = b - a;
    let thick = select((exp(-a) - exp(-b)) / select(rise, 1.0, abs(rise) < 0.01), exp(-a), abs(rise) < 0.01);
    return 0.8 * (1.0 - exp(-away * thick * 0.006 * damp));
}
// What the air of the Nether and the End does to a colour seen through it. `amount`: vanilla's fog there.
fn other_haze(color: vec3<f32>, position: vec3<f32>, amount: f32) -> vec3<f32> {
    let away = length(position);
    var thick = 0.0016;
    if frame.dimension == -1 {
        // Smoke that drifts, 256 blocks to a tile.
        let p = (cloud_camera().xz + position.xz * 0.6) * (16.0 / CLOUD_TILE);
        thick = 0.004 + 0.016 * smoothstep(0.35, 0.75, textureSampleLevel(land, land_sampler, p, 0.0).g);
    }
    let through = (1.0 - amount * amount) * exp(-away * thick * haze);
    var air = other_sky(position / max(away, 1e-3));
//#if lite
    // Without a last pass to paint what lies behind everything, the far edge fades into what Minecraft paints there.
    air = mix(air, frame.fog_color, smoothstep(0.4, 1.0, amount));
//#end
    return mix(air, color, through);
}

fn fogged(color: vec3<f32>, position: vec3<f32>, open: f32) -> vec3<f32> {
    let amount = vanilla_fog(position);
    if is_other() && frame.eye_in == 0u && frame.blindness <= 0.0 && frame.darkness_factor <= 0.0 {
        return other_haze(color, position, amount);
    }
    if !open_air() {
        return to_linear(mix(to_display(color), to_display(murk()), amount));
    }
    let away = length(position);
    // Air between here and there, thicker in rain; the far edge of the world fades into it wholly.
    let air = 1.0 - exp(-away * (0.0008 + 0.0022 * frame.rain) * haze);
    // In a cave there is no sky in the air, and no mist.
    let lit = smoothstep(0.0, 0.55, max(open, frame.eye_light_smooth.y));
    let total = 1.0 - (1.0 - amount * amount) * (1.0 - air) * (1.0 - mist_before(position, away) * lit);
    if total < 0.002 {
        return color;
    }
    return mix(color, sky_color(position / away) * lit, total);
}
