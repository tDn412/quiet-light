# How it works

Quiet Light is a set of small WGSL files and a manifest, `horizon-shaders.toml`. Horizon runs each file at one stage of
drawing a frame. `common.wgsl` is loaded before all of them.

## The order of a frame

| Step | File | Result |
| --- | --- | --- |
| Shadow map | `vertex.wgsl` for wind | the world as the sun or moon sees it |
| Water mirror | the block stage | the world upside down, for reflections |
| Sky | `sky.wgsl` | vanilla's sky with a deeper blue and a golden sunset |
| Blocks and water | `vertex.wgsl`, `material.wgsl`, `lighting.wgsl`, `lamps.wgsl` | lit blocks, wet ground, water |
| Mobs, items, particles | `entity.wgsl`, `lighting.wgsl`, `lamps.wgsl` | the same light as the blocks |
| Rain and snow | `weather.wgsl` | drops coloured by the light around them |
| Light shafts | `post/rays.wgsl` | a picture a quarter as wide and high |
| Glow | `post/glow_bright.wgsl`, `glow_x.wgsl`, `glow_y.wgsl` | bright parts, blurred across, then down |
| Look | `post/grade.wgsl`, `post/smooth_edges.wgsl` | everything put together and graded |

## Light and shadows

Vanilla gives each surface one brightness with no direction. `relight` in `lighting.wgsl` uses the two light levels, sky
and block, to work out how much of that brightness came from the sky and how much from lamps. Only the sky's share is
remade, as a direct beam plus a cool ambient light. So:

- a torch keeps its light inside a shadow;
- a cave looks the same by day and by night;
- **Shadow strength** at 0 gives vanilla's sky light back.

`beam_visibility` asks the shadow map whether the beam reaches a point. It takes one comparison on Low, four on Medium, and up to
nine on High, where the last five are spent only on shadow edges. On Medium, the far half of the shadow distance
uses one. Shadows fade out towards the end of their distance, so no line shows.

Direct light also fades at the horizon while the sun and moon change places, and in rain. It is used in the Overworld only.

## Lamps

Lamp light is warm unless something gives it another colour. `lamp_color` changes only its hue: how bright a lamp is, and
where walls stop it, stay vanilla's. The `[[lights]]` list in the manifest holds the colours.

A light in your hand arrives with the pixel at almost no cost. The colours of placed lamps need Horizon's grid, which causes a
hitch, so `lamps_near` in `lamps.wgsl` returns nothing in the main pack. `tools/pack.sh lamps` swaps in the version that reads
the grid. See [Performance](PERFORMANCE.md#the-hitch-in-the-coloured-lamps-pack).

## Water

- **Waves** are four crossing sine waves that tilt the surface for light only; the water itself stays flat. Each fades with
  distance, or far water would show stripes.
- **Depth**: on Medium and High the ground below shows through, tinted more the deeper it lies. Low skips this.
- **Reflections** show the painted sky, and the land from Horizon's water mirror. The mirror is one level plane, so water at another height
  reflects only the sky.

## Wind and rain

Leaves tremble, and plants bend from the root up. How a corner moves depends only on where it is, so blocks that share a corner
stay joined. The movement fades between 40 and 64 blocks away. It runs in the Overworld only.

In rain, level ground open to the sky turns darker, and puddles gather in fixed places set by smooth noise. Leaves stay as they are.

## The last pass

`grade.wgsl` does its work in one pass, in this order: edge smoothing, glow, light shafts, exposure and white balance, contrast,
vibrance, saturation, grain, vignette.

Edge smoothing works like FXAA, but only where the depth changes too, so block textures stay sharp.

Pixels brighter than white are scaled down by their brightest channel, graded, and scaled back up, which keeps their hue.
With the effects off and every colour slider at neutral, the pass returns the picture unchanged. `tools/render_test.py` checks this.
