# Quiet Light

Vibrant light for [Horizon](https://playhorizon.dev): deep blue skies with drifting clouds, sun shadows, golden evenings and
clear turquoise water. One look in five editions, from old laptops to the newest graphics cards. Written for shader API 0.2.

![Day: off and on](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/day.jpg)
![Evening: off and on](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/evening.jpg)
![Ultra: a lake, and coloured lamps](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/water-lamps.jpg)
![Super Ultra: mirrors, and lamps that cast shadows](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/super-ultra.jpg)

*In-game screenshots at default settings: Quiet Light Ultra, the last one Super Ultra. Left of each of the first two: without a pack.*

## Which edition

| | Lite | Quiet Light | Ultra | RT | Super Ultra |
| --- | --- | --- | --- | --- | --- |
| Meant for | old and integrated graphics | a good laptop | a strong graphics card | a card with ray tracing | GeForce RTX 40 series and up |
| Sky, clouds, stars, colours, wind, rain | yes | yes | yes, finer clouds | as Ultra | the finest clouds |
| Sun and moon shadows | sharp | soft | softer the farther they fall | traced | traced |
| Water | waves, sky and sun in it | + clear depth, the land mirrored | + mirrors what is on screen | + traced mirror | traced mirror, lit by its own sun ray |
| Light shafts and glow | | yes | wider, with morning mist | as Ultra | as Ultra, finer shafts |
| Contact darkness | | | yes | traced | traced |
| Coloured lamps | in your hand | in your hand | everywhere | everywhere | everywhere, and they cast shadows |
| Light that bounces off walls and ground | | | | | yes, in their colour |
| Mirrors in glass, ice, metal, polished stone, puddles | | | | | yes |
| Smooth edges | turn on the game's TAA or FXAA | built in | built in, over several frames | as Ultra | as Ultra |

Not sure? Take **Quiet Light**, and go down to **Lite** if it runs slowly. On a card without
ray tracing, RT looks like Ultra, and so does Super Ultra, though its water then
mirrors only what is on screen. **Super Ultra has not been run on an RTX 40 card yet**: it was made and checked
on a laptop, where it looks right but is far too slow to play.

## Install

1.0.0 is not released yet: build it with `python tools/build.py`, which writes the five packs to `dist/`.

1. In Horizon, open **Options → Video Settings → Shaders → Open Pack Folder** and put a `.hshader` there.
2. In **Shader Packs…**, pick it, then tune it on its options page.
3. For RT and Super Ultra, restart the game after picking it: Horizon turns ray tracing on only at the start.

## Documentation

- [Hướng dẫn tiếng Việt](docs/HUONG-DAN.md): choosing an edition, every option, and common questions, in Vietnamese
- [Performance](docs/PERFORMANCE.md): what to turn down first, and measurements
- [How it works](docs/HOW-IT-WORKS.md): sky, clouds, light, water, and how frames are gathered
- [Developing](docs/DEVELOPING.md): building, testing and changing the pack
- [Changelog](CHANGELOG.md)

## Thanks

All code here is written for this pack. It stands on published ideas:

- The sky's formula is fitted to an atmosphere model after Sébastien Hillaire, *A Scalable and Production Ready Sky and Atmosphere
  Rendering Technique* (2020).
- Edge smoothing follows the idea of FXAA by Timothy Lottes (NVIDIA).
- Shadows that soften with distance follow Randima Fernando, *Percentage-Closer Soft Shadows* (2005).
- Gathering frames follows Brian Karis, *High Quality Temporal Supersampling* (2014).
- The interleaved noise is Jorge Jimenez's (2014), and the small hashes are Dave Hoskins's.

MIT licence.
