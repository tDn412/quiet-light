# Changelog

Released: 0.1.0, 1.0.0, 1.1.0, 1.1.1 and 1.1.2. The versions between the first two were steps on the way.

## 1.1.2 (2026-12-30)

- Fixed: faint stripes across water and other flat ground, one row dark and the next not, in every edition but Lite. Which window
  sizes had them differs by edition; 1920x1080 had them in all. They came from contact darkness.

## 1.1.1 (2026-12-30)

- **Lighter, with the same picture**: shadow edges, light shafts, contact darkness and bounced light do less work for the same result.
- **Nights look like night**: moonlight shows shapes and little colour. Lamplight keeps all of its own.
- **Rain is moodier**: darker clouds with a pale rim, quieter colours, slate water.
- **Dusk**: rose light in the shade and on the clouds, and a clear deep blue overhead once the sun has gone.
- Relief on blocks ends 15 blocks away instead of 18.
- Fixed in RT: water mirrored shaded land in full sun, lost the far shore, and lit plants too brightly; shadows ended in a hard line 128
  blocks away; your own shadow was missing in first person; mirrors in the End and under Night Vision had the wrong light.
- Fixed in Ultra and RT: code that DirectX 12's older compiler may refuse; old light shown on the way back to a place; a bright disc around you with
  Bounced light above 1; the light on your hand jumping with you; land staying dark for a second when you leave a cave.
- Fixed everywhere: clouds and their shadows no longer jump at sunset, at great heights and over the horizon; the Darkness effect no
  longer flashes the sky in; the Nether's ceilings keep their texture; no stars through the moon; no glow around a new moon; no sudden
  northern lights after a teleport; leaves stay calm far from the world's origin; the light on a lake's bottom stays put with Water clarity.
- Fixed in Super Ultra: plants in mirrors stood in their own shadow.
- Clouds cost nothing when they are turned off, nor in the Nether and the End.

## 1.1.0 (2026-12-30)

- **Light that bounces, on any graphics card** (Ultra and RT; option: Bounced light). Sunlight on a red carpet warms the walls, and a room is as
  bright as the sky it really sees. The rays walk from block to block, so no ray tracing hardware is needed.
- **Shadows with weight.** Shade is deeper beside sunlit ground (new option: Shadow depth). In Quiet Light shadows reach 96 blocks
  instead of 64, are sharp at the foot of what casts them and softer farther off, and corners have contact darkness too.
- **Relief on blocks near you**: small bumps made from their own textures, and the sun's sheen on them (not in Lite).
- **Skies**: thin high clouds that glow last after sunset, purple light over the setting sun, a rainbow after rain, northern
  lights over cold lands and on nights without a moon, and falling stars.
- **Sunlight takes the colour of stained glass** it comes through (not in Lite).
- **The Nether and the End have a look of their own** (new option: Nether and End). In the Nether smoke drifts in each biome's own
  colour and embers light things from below. The End is pale from above and violet from the void, under a sky of violet and teal
  threads with stars (Lite keeps Minecraft's sky there).
- Mist lies on low ground in the morning, in the evening and after rain, in every edition.
- By a low sun, walls that face it are gold and walls that face away are violet.
- Stronger wind in leaves, grass and flowers. Leaves and grass glow against the sun. A sunflower's head moves with its stem.
- Lamps are brighter. Bushy leaves from resource packs sway and are lit as leaves.
- Costs more: see [Performance](docs/PERFORMANCE.md).

## 1.0.0 (2026-12-30)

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
