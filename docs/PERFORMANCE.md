# Performance

## If it runs slowly

Change one thing at a time, in this order:

1. **Quality → Low.** Hard shadow edges, no light shafts, and simpler water.
2. **Shadow distance → 48**, and **Shadow resolution → 1024** if you raised it. The defaults (64 and 1024) are already light.
3. **Water reflections → off.** They draw part of the world a second time.
4. **Horizon's own resolution scale** to 75%. This gave the largest gain in the table below.
5. **Light shafts → 0** and **Glow → 0.** At 0 their passes are skipped altogether.
6. **Shadows → off.** The largest single saving in the pack, and the largest change to the picture.

For even motion, cap the frame rate a little below what the machine reaches. With a 75% scale and a 60 fps cap,
every frame of the test flight took between 16.7 and 17.2 ms.

## Measurements

One machine only: a laptop with Radeon 680M graphics running at about 13 W, Linux, Horizon nightly 0ee5716,
2880x1666, uncapped, standing still by a lake. Compare rows within a table, not between tables or with another machine.

**0.7.1 against 0.8.0**, default options, measured one after the other:

| | Frame rate | GPU time per frame |
| --- | --- | --- |
| 0.7.1 | 52 fps | 18.6 ms |
| 0.8.0 | 54 fps | 17.8 ms |

**Resolution scale**, measured with the shadow settings that became the 0.7.1 defaults:

| Scale | Frame rate | GPU time per frame |
| --- | --- | --- |
| 100% | 53 fps | 17.9 ms |
| 75% | 71 fps | 13.2 ms |
| 60% | 86 fps | 11.0 ms |

**Where the time goes in 0.8.0**, the largest parts of the 17.8 ms:

| Part | Time |
| --- | --- |
| World: blocks, with light and shadows applied | 5.7 ms |
| World after the copy: water and other see-through blocks | 2.1 ms |
| Look: edge smoothing and colour | 1.9 ms |
| Shadow map | 1.3 ms |
| Sky | 1.2 ms |
| Water mirror | 1.0 to 1.4 ms |
| Tone mapping (Horizon's own) | 0.6 ms |
| Glow, first step | 0.5 ms |

## The hitch in the coloured lamps pack

`quiet_light_lamps` drops one long frame, about 48 to 60 ms on the test laptop, each time the camera crosses 16 blocks.
The main pack has no such frame at the crossings. Of three test flights at the same speed, two had no long frame at all and one had a
single stray one of 46.5 ms. A fourth, faster flight had two, the longest 40.5 ms.

The cause is in how Horizon serves the colours. A pack that calls `block_light_color` makes the game rebuild a
64x64x64 grid of light colours, on the thread that draws, at every 16-block step. In a profile, that rebuild took about
30 ms of a slow frame, most of it spent getting fresh zeroed memory. The number of lamps does not matter: one entry
in the lamp list, with none of those lamps in the world, gave the same hitch. A pack cannot work around it except by not asking for the grid.

A faster machine should show a shorter hitch. That has not been measured.

## Lessons for changing the pack

What helped:

- **Use `[[tags]]` rather than `input.material` in the material stage.** Horizon compares `input.material` with every listed
  sprite, at each pixel. With this pack's plant list that cost 0.7 to 0.9 ms.
- **Skip work whose result is nothing**: no sunset colour at noon, no glint away from the sun.
- **Merge passes.** Each full-screen pass reads and writes the whole picture once more.

What costs more than it seems:

- **Naming `opaque_color` or `opaque_depth`** makes Horizon copy the picture before drawing water, about 1.5 ms, even when an
  option means the code never reads them.
- **A `[vertex]` stage** turns off Horizon's shadow cache for the pack, even with Wind at 0. That matters only
  while the camera is still: about 1.4 ms.

What gave no clear gain and was left out: drawing the sky at half size, `textureGather` for depth, leaving the
shadow test early, linear blending, and Horizon's upscaling anti-aliasing.

## How to measure

- Wait about 10 seconds after loading a pack. Horizon first times two ways of drawing and keeps the faster one.
- Stand in the same place, at the same time of day and in the same weather. Turn off the frame cap.
- Run each version more than once, in turn. A laptop that changes its power limit can halve the numbers.
- Look at the frame-time graph as well as the average: a hitch hardly moves the average.
- `tools/preview.py` is not a speed test.
