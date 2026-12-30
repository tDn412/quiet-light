# Performance

## If it runs slowly

Change one thing at a time, in this order:

1. **Horizon's own resolution scale** to 75%.
2. **The next lighter edition.**
3. **Water reflections → off.** They draw part of the world a second time (not in Super Ultra, where rays do it).
4. **Shadow distance** and **Shadow resolution**, one step down each.
5. **Light shafts**, **Glow** and **Contact darkness → 0.** At 0 their passes are skipped altogether.
6. **Shadows → off.** The largest change to the picture.

For even motion, cap the frame rate a little below what the machine reaches.

## Measurements

One machine only: a laptop with Radeon 680M graphics, Linux, Horizon nightly 0ee5716, 2560x1440, render distance 10, capped at 30 fps,
standing still by a lake at default options. The cap lets the graphics chip change its clock, so take a difference
under half a millisecond as none.

| Pack | GPU time per frame |
| --- | --- |
| none | 3.8 ms |
| Lite | 9.4 to 9.7 ms |
| 0.8.0 (the version before, its coloured lamps pack) | 12.2 and 12.3 ms; 17.7 ms in a third run, not explained |
| Quiet Light | 14.1 to 14.4 ms |
| Ultra | 25.8 and 25.9 ms |
| RT, rays on | 34.9 and 35.7 ms |
| Super Ultra | 118 ms, in a later run where RT took 51 ms |

- Quiet Light costs about 2 ms more than 0.8.0 on this laptop. No single part stands out: cloud shadows, puddles, fog in the sky's
  colour and wind took between 0.2 and 0.6 ms each when left out one at a time.
- Ultra, RT and Super Ultra are too heavy for a laptop like this one. **None of them has been measured on a strong graphics card yet.**
- Of Super Ultra's 118 ms, bounced light takes 49 and blocks with their lamps and mirrors 41. At 0 the **Bounced light** option skips the
  first altogether, and **Shiny blocks** the mirrors on blocks.

**1.1.0 against 1.0.0.** Same laptop, 2880x1666, render distance 10 to 12, a village by the water and a savanna, each measured in turn:

| Pack | 1.0.0 | 1.1.0 |
| --- | --- | --- |
| Lite, village | 11.7 ms | 12.4 ms |
| Quiet Light, village | 17.3 ms | 21.9 ms |
| Quiet Light, savanna | 14.2 ms | 17.1 ms |
| Ultra, village | 33.8 ms | 37.7 ms |

The new look of the Nether and the End costs nothing that shows: Quiet Light took 18.2 ms before it and 18.0 with it in the Nether, 11.2 and
10.5 in the End.

**Bounced light in Ultra.** Same laptop, 1920x1080, render distance 10. Runs differ by up to 4 ms, so these are rough:

| Place | without | with |
| --- | --- | --- |
| a village by the water | 32.3 and 39.3 ms | 37.1 and 37.1 ms |
| a savanna | 24.7 and 21.0 ms | 25.8 and 25.1 ms |
| a house, close up | 23.4 and 22.8 ms | 27.3 and 27.2 ms |
| a room with a hole in its roof | 20.9 and 20.1 ms | 22.6 and 24.0 ms |

The rays themselves take 0.9 to 2.6 ms of it; the rest is reading the probes at every pixel and noting its colour. **Bounced light → 0** skips the passes.

RT with this light has not been run in the game yet.

Before this light came, RT and Super Ultra were looked at but not measured again. Left out one at a time in the village, in an earlier build, relief took about 1.3 ms and light
through stained glass 0.4. To get most of the time back: **Relief → 0**, **Shadow distance → 64**, **Contact darkness → 0**.

**No hitch at the 16-block steps.** Flying 40 blocks in 8 seconds across them, no edition had a frame longer than 1.6 times
the median: at a 40 fps cap the longest was 25.5 ms for Lite and 26.6 ms for Quiet Light; Ultra and RT, capped at 25,
ran at an even 50 ms a frame.

**1.1.1 against 1.1.0, not measured in the game.** What Mesa's AMD compiler reckons a pixel costs on ordinary sunlit ground: blocks 8% less in
Quiet Light and 5% in Ultra, Quiet Light's last pass 19% less on most of the picture. A real frame gains less than that.

## Lessons for changing the pack

What helped:

- **Work out the sky once a frame**, in a `[[before_world]]` pass, and let every stage read it.
- **Spread the clouds over 16 frames** and show the last finished picture meanwhile.
- **Use `[[tags]]` rather than `input.material` in the material stage.** Horizon compares `input.material` with every listed
  sprite, at each pixel.
- **Skip work whose result is nothing**: no glint away from the sun.
- **Merge passes.** Each full-screen pass reads and writes the whole picture once more.

- **Turn a point by a fixed angle** (`next_turn`) instead of a sine and a cosine for every sample.

What costs more than it seems:

- **Naming `opaque_color` or `opaque_depth`** in code the material can reach makes Horizon copy the picture before drawing water, about
  1.5 ms, even when an option means the code never runs. Lite is built without the names.
- **`block_light_color`** stops a frame at every 16-block step while Horizon rebuilds its grid. Ultra spreads lamp colours itself,
  from `block_at`, whose grid is built off the drawing thread.
- **Long `[[materials]]` lists with a `[vertex]` stage that reads `input.material`.** Horizon compares the sprite of every corner with every
  name. Measured with the old 0.8.0 code on an RX 5700 XT at 1920x1080: 90 names took 0.35 ms a frame, 41 took 0.1.
- **A `[vertex]` stage** turns off Horizon's shadow cache for the pack, even with Wind at 0.
- **`tint`, `shade` and `ao`** make the world load again and take more memory. `shaded_tint` does not.

## How to measure

- Wait about 10 seconds after loading a pack. Horizon first times two ways of drawing and keeps the faster one.
- Stand in the same place, at the same time of day and in the same weather.
- Run each version more than once, in turn. A laptop that changes its power limit can halve the numbers.
- Look at the frame-time graph as well as the average: a hitch hardly moves the average.
