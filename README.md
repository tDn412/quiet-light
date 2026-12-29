# Quiet Light

Sun and moon shadows, warm light and a natural colour grade for
[Horizon](https://playhorizon.dev), written for shader API 0.2. No ray tracing needed.

![Day: off and on](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/day.jpg)
![Evening: off and on](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/evening.jpg)

*In-game screenshots, default settings.*

- **Shadows** from the sun and the moon, cast by blocks and mobs, with soft edges
- **Warm sunlight**, cool shade, and torches that keep their light inside a shadow
- **Coloured light** in your hand: a soul torch glows blue, a redstone torch red. Lamps you place are warm;
  a second pack, `quiet_light_lamps`, colours those too but hitches every 16 blocks (see `lamps.wgsl`)
- **Smooth edges** on outlines, while block textures stay sharp
- **Light shafts**, a soft **glow**, and a golden sky around a low sun
- **Water** that mirrors the land and the sky, with waves and sun glints, clear in the shallows and dark in the deep
- **Wind** in leaves, grass and flowers; softer rain and snow, and wet ground with puddles
- **Colour**: exposure, white balance, contrast, vibrance, saturation, vignette, film grain

Every part has its own option. If it runs slowly, set **Quality** to Low, then lower **Shadow resolution** and
**Shadow distance**. **Water reflections** draw part of the world twice,
so they are the next to turn off. Turning **Light shafts** and **Glow** to 0 skips their passes altogether.

## Install

0.8.0 is not released yet: build it with `tools/pack.sh`, which writes it to `dist/`.

1. In Horizon, open **Options → Video Settings → Shaders → Open Pack Folder** and put
   `quiet_light-0.8.0.hshader` there.
2. In **Shader Packs…**, pick **Quiet Light**, then tune it on its options page.

## Documentation

- [Hướng dẫn tiếng Việt](docs/HUONG-DAN.md): installing, every option explained, and common questions, in Vietnamese
- [Performance](docs/PERFORMANCE.md): what to turn down first, measurements, and the hitch in the coloured lamps pack
- [How it works](docs/HOW-IT-WORKS.md): the stages, light, water, wind and colour
- [Developing](docs/DEVELOPING.md): building, testing and changing the pack
- [Changelog](CHANGELOG.md)

## Files

| File | What it does |
| --- | --- |
| `horizon-shaders.toml` | the manifest: stages, passes and options |
| `common.wgsl` | colour helpers and the colour of the sun and the moon |
| `lighting.wgsl` | shadows and directional light, for blocks and mobs |
| `lamps.wgsl` | coloured lamps: none in the main pack, `tools/pack.sh lamps` packs the version with them |
| `material.wgsl`, `entity.wgsl`, `sky.wgsl` | blocks and water, mobs and items, the sky |
| `vertex.wgsl`, `weather.wgsl` | wind, rain and snow |
| `post/` | smooth edges, light shafts, glow, and the colour grade |
| `tools/pack.sh` | builds the `.hshader` |
| `tools/render_test.py` | checks the colour pass on the GPU (needs `wgpu`, `numpy`) |
| `tools/wind_test.py` | checks that the wind tears nothing apart |
| `tools/preview.py` | draws a small block scene with the pack's own code, without the game |
