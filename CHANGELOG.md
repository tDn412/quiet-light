# Changelog

Only 0.1.0 has been released. The later versions are development steps on the way to the next release.

## 1.0.0 (not released)

- **Five editions of one look**: Quiet Light Lite, Quiet Light, Quiet Light Ultra, Quiet Light RT and Quiet Light Super Ultra.
- **New sky**: a real atmosphere's colours, soft drifting clouds that shade the land, a round sun, a moon with phases, stars.
- **New light**: sun, moon, sky and lamps are made anew in the Overworld. Colours are fresher, and nights and shade easier to see in.
- **New water**: turquoise shallows, moving light on the bottom, and a clear view under water.
- Fog takes the sky's own colour, so far land fades into the sky behind it.
- Ultra: shadows that soften with distance, contact darkness, morning mist, a wide glow, colours for every lamp without a hitch, and
  frames gathered into smooth edges.
- RT: traced sun shadows, water reflections and contact darkness.
- Super Ultra, for GeForce RTX 40 series cards and up: light that bounces off walls and ground in their colour, lamps that cast
  shadows, and mirrors in glass, ice, metal, polished stone and puddles.
- The second pack, `quiet_light_lamps`, ends. Ultra takes its place.
- The Quality, Shadow strength, Tint and Grain options are gone. Choose an edition instead of a quality.

## 0.8.0 (2026-12-28)

- **Fixed a hitch every 16 blocks.** The main pack no longer reads Horizon's grid of placed lamp colours.
  Placed lamps are now warm; a light in your hand keeps its own colour.
- **New second pack, `quiet_light_lamps`**, which still colours placed lamps and still has the hitch.
- About 4% less GPU time with the same picture: leaves are found by a small tag instead of a lookup through
  every plant, and the sunset colour and sun glint are skipped where they would be nothing.

## 0.7.1 (2026-12-28)

- Lighter defaults: shadow resolution 1024 (was 1536) and shadow distance 64 (was 80).

## 0.7.0 (2026-12-28)

- Default shadow resolution 1536 (was 2048) and distance 80 (was 96), with new choices of 1536, 48 and 80.
- Edge smoothing runs inside the last pass instead of in a pass of its own.
- Light shafts are drawn at a quarter of the width and height (was half). Water is cheaper.

## 0.6.1 (2026-12-28)

- Lamp colours reach as far as the lamp's light. Far water is calmer.

## 0.6.0 (2026-12-28)

- **Wind** in leaves, grass and flowers.
- Softer rain and snow, and **wet ground** with puddles.

## 0.5.0 (2026-12-28)

- **Water reflections** of land and buildings.
- Water is clear in the shallows and dark in the deep.

## 0.4.0 (2026-12-28)

- **Quality** option: Low, Medium, High.
- Fewer texture reads, and white balance moved into the last pass.

## 0.3.0 (2026-12-28)

- **Coloured light** from lamps: soul fire blue, redstone red.
- **Smooth edges** on outlines.
- `tools/preview.py` draws a test scene without the game.

## 0.2.0 (2026-12-28)

- Sun and moon **shadows**, directional light, light shafts, glow, a golden sunset sky, and water with waves.

## 0.1.0 (2026-12-28)

- First release: exposure, white balance, contrast, vibrance, saturation, vignette and film grain.
