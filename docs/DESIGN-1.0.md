# Quiet Light 1.0: design

Approved by the owner on 2026-12-29: one vibrant look (fresh colours, deep blue sky, clear turquoise water) in four
editions, from weak to strong machines, built from one source tree. The name Quiet Light stays.

## Editions

| | Lite | Standard | Ultra | RT |
| --- | --- | --- | --- | --- |
| id | `quiet_light_lite` | `quiet_light` | `quiet_light_ultra` | `quiet_light_rt` |
| Meant for | old and integrated graphics | Radeon 680M laptop, 60 fps at 75% scale | RX 5700 XT, 60 fps at 1440p | ray query hardware |
| Budget, extra GPU time | 3 ms at 1080p on a 680M | no more than 0.8.0 (17.8 ms whole frame, 2880x1666) | 12 ms whole frame at 1440p on the PC | none measurable: no machine to test it at speed |
| Own light model, sky, clouds, fog, tone curve | yes | yes | yes | yes |
| Sun shadows | 1024, 48 blocks, one read | 1024, 64 blocks, soft | 2048, 128 blocks, softness grows with distance to the caster | traced, map beyond reach |
| Clouds | 512 map | 1024 map | 1024 map, more steps, shadows on the ground | as Ultra |
| Water | waves, painted sky and clouds, glint | + see-through depth, mirror, caustics | + screen reflections | + traced reflections |
| Light shafts | no | quarter size | half size, with height fog | as Ultra |
| Glow | no | yes | wide, two sizes | as Ultra |
| Edge smoothing | the player's own TAA, FXAA, upscaling (no `[[post]]`) | in the last pass | own temporal pass with `[frame] jitter` | as Ultra |
| Contact darkness | vanilla's | vanilla's | + screen space, half size | + traced |
| Lamp colours | held lamps | held lamps | hue of every lamp, flood filled on the graphics card; brightness stays vanilla's | as Ultra |

`quiet_light_lamps` (0.8.0's second pack) ends: the flood fill replaces it without its hitch.

## What is shared

- **`skymap`**, a `[[before_world]]` pass: the sky's colour by direction (256x256), and below it a row of values every
  stage needs once a frame: sun or moon colour, sky light, haze. The sky formula is a fit, three
  exponentials, to a numeric model of the atmosphere, about 12% off on average.
- **`clouds`**, a second one: a buffer with two pictures of the upper half of the sky (octahedral). One is shown while the next is
  worked out over 16 frames, a sixteenth each, so nothing is copied and nothing is blurred by copying. A reader corrects
  for how far the camera and the wind moved since the picture's start. It holds how lit and how thick the cloud
  is, not its colour, so a jump in time recolours it at once. Clouds fade out as the camera climbs into them.
- **Light model** in the Overworld: sun or moon by angle and shadow, plus sky light by direction, plus lamps, plus a
  floor from the Brightness option. Only the sun's share has vanilla's face shade divided out, by the face's direction,
  and not where the result would be brighter than any texture allows (faces vanilla does not shade). Night vision, darkness and
  blindness keep working. The Nether, the End and other dimensions keep vanilla's light with a tint.
- **Fog** is the pack's: vanilla's distances, coloured by `skymap` in the view direction, plus a light haze.
  In lava, powder snow, and under blindness or darkness it is vanilla's colour; under water a clear turquoise.
- **`[tonemap]`** holds the tone curve and the colour sliders. It runs in every edition at no extra pass.

## Build

`tools/build.py [edition...]` reads `src/pack.toml` and `src/**/*.wgsl`, keeps the lines meant for the edition
(`//#if ultra rt` ... `//#else` ... `//#end`, `#` instead of `//#` in the manifest) and writes `dist/<id>-<version>.hshader`,
byte for byte the same each time. A name such as `opaque_color` costs time by standing in the text at all, even in a
comment, which is why the build cuts lines instead of using constants.

## Known limits this design works around

- `block_light_color` stalls a frame every 16 blocks: not used.
- `[frame] antialiasing = "engine"` is refused by the registry's current checker: not used.
- A `[vertex]` stage turns off the shadow cache: accepted, wind is worth it. The
  stage counts even when idle. Lite is measured with and without it before it is decided there.
- `input.material` costs per listed sprite at each pixel: only `input.tags`, with short lists, in the material stage.
- The mirror shows vanilla's fog and no clouds: the pack paints its own sky where the mirror's alpha is 0.
- Kept fixed-size textures: 32 MiB for both versions together.
- Horizon binds up to 19 textures for a pack before its own: a device that allows a stage only 16 refuses every such pack.
- `[sky] sun`, `moon` and `stars` of Horizon draw over the sky stage, so over the pack's clouds: the pack draws its own.
- Lite has jagged edges until the player turns on TAA or FXAA, which are off by default: the guide says so.

## Order of work, each step committed

1. Build tool, light, sky, clouds, fog, tone curve: Lite complete, and measured on the laptop before step 2.
2. Standard: water, mirror, shafts, glow, edges, and speed against 0.8.0.
3. Ultra: soft shadows, temporal pass, contact darkness, fog volume, screen reflections, lamps.
4. RT: traced shadows, reflections, contact darkness, checked for correctness on the laptop only.
5. Pictures, README, guide, changelog.

## Proof

For every edition: the registry's checker, a preview run on the processor, the colour tests, and screenshots in the
game (day, evening, night, cave, rain, under water, Nether). Speed for Lite and Standard on the laptop. Ultra's speed waits for
the owner's PC. Pushing, releasing and the registry entry wait for the owner's word.

## Super Ultra, the fifth edition

Asked for by the owner on 2026-12-29: one more edition above RT, for GeForce RTX 40 series cards and up. id `quiet_light_super_ultra`,
edition key `super`. It contains everything marked for `rt`. How it works is told in [How it works](HOW-IT-WORKS.md); the choices were:

- **Probes carry bounced light only.** Sky light and vanilla's face shade stay as in the other editions, so the brightness stays theirs, the
  world need not be built again (`shaded_tint`, not `tint`), and a wrong probe cannot turn the open land dark.
- **Fixed directions**, not random ones: a probe's light stands still instead of crawling.
- **Lamps are picked by strength, not by lot.** Drawing lots needs a strong noise filter over many frames; four rays to the strongest do not.
- **Vanilla's lamp light stays as a small floor**: players place lamps by the light level, and a corner safe from monsters must not look black.
- **No Horizon water mirror**: rays replace it at every height.
- Clouds 2048 wide with 64 steps, light shafts 24 steps, shadow map 4096 over 192 blocks for mobs, mist and the far land.
- Checked on a laptop's Radeon 680M for correctness only. Its speed on an RTX 40 card is unknown until someone runs it there.
