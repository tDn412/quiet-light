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
| Lamp colours | held lamps | held lamps | every lamp, flood filled on the graphics card | as Ultra |

`quiet_light_lamps` (0.8.0's second pack) ends: the flood fill replaces it without its hitch.

## What is shared

- **`[[before_world]]` passes** work out once a frame what every stage then reads:
  `light` (a small buffer: sun and moon colour, sky light from above, sides and below, haze) and `skymap` (256x128,
  the sky's colour by direction). The sky formula is a fit, three exponentials, to a numeric model of the atmosphere
  (`tools/fits/`), about 12% off on average.
- **`clouds`**: a kept map of the upper half of the sky in one square (octahedral), so sky, water and wet ground read
  clouds with one texture read. A sixteenth of it is worked out afresh each frame; the rest is moved along with
  the camera and the wind. A coarse full pass fills it after a reset.
- **Light model** in the Overworld: colour without vanilla's face shade (known from the face's direction, so the costly
  `tint`/`shade`/`ao` inputs are not read), times sun or moon by angle and shadow, plus sky light by direction,
  plus lamps, plus a floor from the Brightness option. Night vision, darkness and blindness keep working. The Nether, the End and other
  dimensions keep vanilla's light with a tint.
- **Fog** is the pack's: vanilla's distances, coloured by `skymap` in the view direction, plus a light haze.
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
  stage counts even when idle, so every edition has wind.
- `input.material` costs per listed sprite at each pixel: only `input.tags`, with short lists, in the material stage.
- The mirror shows vanilla's fog and no clouds: the pack paints its own sky where the mirror's alpha is 0.
- Kept fixed-size textures: 32 MiB for both versions together. `clouds` 1024 is 16 MiB, `lamps` 528 is 4.3 MiB.

## Order of work, each step committed

1. Build tool, light, sky, clouds, fog, tone curve: Lite complete.
2. Standard: water, mirror, shafts, glow, edges, and speed against 0.8.0.
3. Ultra: soft shadows, temporal pass, contact darkness, fog volume, screen reflections, lamps.
4. RT: traced shadows, reflections, contact darkness, checked for correctness on the laptop only.
5. Pictures, README, guide, changelog.

## Proof

For every edition: the registry's checker, a preview run on the processor, the colour tests, and screenshots in the
game (day, evening, night, cave, rain, under water, Nether). Speed for Lite and Standard on the laptop. Ultra's speed waits for
the owner's PC. Pushing, releasing and the registry entry wait for the owner's word.
