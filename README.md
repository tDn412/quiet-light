# Quiet Light

[![Release](https://img.shields.io/github/v/release/tDn412/quiet-light)](https://github.com/tDn412/quiet-light/releases/latest)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue)](LICENSE)
![Shader API 0.2](https://img.shields.io/badge/Horizon_shader_API-0.2-6a5acd)

Vibrant light for [Horizon](https://playhorizon.dev): deep blue skies with drifting clouds, soft sun shadows, golden evenings and clear
turquoise water. One look in five editions, from old laptops to the newest graphics cards.

**[Download](https://github.com/tDn412/quiet-light/releases/latest)** · **[Hướng dẫn tiếng Việt](docs/HUONG-DAN.md)** · [Performance](docs/PERFORMANCE.md) · [Changelog](CHANGELOG.md)

![Day: off and on](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/day.jpg)
*Day, without a pack and with Quiet Light Ultra.*

![Ultra: a village by the water](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/ultra-village.jpg)
*Quiet Light Ultra: a village by the water.*

![Ultra: a savanna](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/ultra-savanna.jpg)
*Quiet Light Ultra: a savanna under high clouds.*

![Super Ultra: mirrors, and lamps that cast shadows](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/super-ultra.jpg)
*Quiet Light Super Ultra: mirrors, and lamps that cast shadows.*

![Sunset, and northern lights](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/skies.jpg)
*A sunset, and northern lights on a night without a moon.*

![A rainbow, and sunlight through stained glass](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/rainbow-glass.jpg)
*A rainbow after rain, and sunlight through stained glass.*

![The End and the Nether](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/other-worlds.jpg)
*The End and a warped forest in the Nether.*

![Bounced light: off and on](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/bounced-light.jpg)
*Bounced light in Ultra, off and on. No ray tracing hardware needed.*

<details>
<summary>More pictures</summary>

![Evening: off and on](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/evening.jpg)
*Evening, without a pack and with Quiet Light Ultra.*

![Ultra: a lake, and coloured lamps](https://raw.githubusercontent.com/tDn412/quiet-light/main/images/water-lamps.jpg)
*Quiet Light Ultra: a lake, and coloured lamps.*

</details>

In-game screenshots from 1.0.0 and from builds made on the way to 1.1.0.

**New in 1.1.2:** no more faint stripes across water and other flat ground.

**New in 1.1.1:** less work for the same picture, calmer nights, moodier rain, rosier dusk, and many faults fixed.

**New in 1.1.0:** bounced light in Ultra and RT, relief on blocks, light through stained glass, rainbows, northern lights, and the look of the
Nether and the End. The [changelog](CHANGELOG.md) lists it all.

## Which edition

| | Lite | Quiet Light | Ultra | RT | Super Ultra |
| --- | --- | --- | --- | --- | --- |
| Meant for | old and integrated graphics | a good laptop | a strong graphics card | a card with ray tracing | GeForce RTX 40 series and up |
| Sky, clouds, stars, rainbow, northern lights, wind, rain, mist | yes | yes | yes, finer clouds | as Ultra | the finest clouds |
| Sun and moon shadows | sharp | softer the farther they fall | the same, finer | traced | traced |
| Water | waves, sky and sun in it | + clear depth, the land mirrored | + mirrors what is on screen | + traced mirror | traced mirror, lit by its own sun ray |
| Relief on blocks, light through stained glass | | yes | yes | yes | yes |
| Own light and haze in the Nether and the End | yes | yes | yes | yes | yes |
| Own sky in the End | | yes | yes | yes | yes |
| Light shafts and glow | | yes | wider, thicker in mist | as Ultra | as Ultra, finer shafts |
| Contact darkness | | yes | yes, finer | traced | traced |
| Coloured lamps | in your hand | in your hand | everywhere | everywhere | everywhere, and they cast shadows |
| Light that bounces off walls and ground | | | yes, in their colour | as Ultra | traced, and lamps and the Nether too |
| Mirrors in glass, ice, metal, polished stone, puddles | | | | | yes |
| Smooth edges | turn on the game's TAA or FXAA | built in | built in, over several frames | as Ultra | as Ultra |

Not sure? Take **Quiet Light**, and go down to **Lite** if it runs slowly. On a card without ray tracing, RT looks like Ultra, and Super
Ultra nearly so, without the bounced light.

**What has been tested.** The pack was made on a laptop with Radeon 680M graphics, on Linux. Ultra, RT and Super Ultra have not been
measured on a strong graphics card yet, nor has Super Ultra been run on an RTX 40 card. Bounced
light in RT has passed the tests but has not been seen in the game. Reports from other machines
are [welcome](https://github.com/tDn412/quiet-light/issues).

## Install

1. Download your edition's `.hshader` from the [latest release](https://github.com/tDn412/quiet-light/releases/latest).
2. In Horizon, open **Options → Video Settings → Shaders → Open Pack Folder** and put the file there.
3. In **Shader Packs…**, pick it, then tune it on its options page.
4. For RT and Super Ultra, restart the game after picking it: Horizon turns ray tracing on only at the start.

- **Lite** leaves jagged edges to the game: turn on its TAA or FXAA.
- **Light from a torch in your hand** needs Horizon's own **Dynamic Lights**, which is off at first.
- **Too slow?** [Performance](docs/PERFORMANCE.md) says what to turn down first.

## Source code

Everything is here: the shaders in WGSL, the tool that builds the packs, and the tests. Building needs only Python 3.11 or newer.

```sh
git clone https://github.com/tDn412/quiet-light.git
cd quiet-light
python tools/build.py          # all five editions, to dist/
python tools/build.py ultra    # or one: lite, standard, ultra, rt, super
```

| Folder | What is in it |
| --- | --- |
| `src/` | one source for all five editions: `pack.toml` is the manifest, `before/` runs before the world is drawn, `post/` after it |
| `tools/` | the build, the checks, and `make_noise.py`, which makes the two noise textures |
| `docs/` | the documentation |
| `images/` | the pictures on this page |

- [How it works](docs/HOW-IT-WORKS.md): sky, clouds, light, water, and how frames are gathered
- [Developing](docs/DEVELOPING.md): testing and changing the pack
- [Contributing](CONTRIBUTING.md): reporting a problem, sending a change

## Credits

The code is written for this pack. It stands on published ideas:

- The sky's formula is fitted to an atmosphere model after Sébastien Hillaire, *A Scalable and Production Ready Sky and Atmosphere
  Rendering Technique* (2020).
- Edge smoothing follows the idea of FXAA by Timothy Lottes (NVIDIA).
- Shadows that soften with distance follow Randima Fernando, *Percentage-Closer Soft Shadows* (2005).
- Gathering frames follows Brian Karis, *High Quality Temporal Supersampling* (2014).
- The interleaved noise is Jorge Jimenez's (2014), and the small hashes are Dave Hoskins's.

## Licence

[MIT](LICENSE), © 2026 tDn412. It covers the shaders, the tools, the noise textures and the icon: use, change and share them, also in packs
of your own, as long as the copyright and licence notice goes along.

The screenshots show Minecraft's textures, which belong to Mojang. Quiet Light is not an official Minecraft product and is not approved by or
associated with Mojang or Microsoft.
