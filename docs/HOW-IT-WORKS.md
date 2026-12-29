# How it works

One source tree, `src/`, makes four packs. `tools/build.py` keeps the lines meant for an edition and writes a manifest,
`horizon-shaders.toml`, with small WGSL files. Horizon runs each file at one stage of drawing a frame.

## The order of a frame

| Step | File | Editions |
| --- | --- | --- |
| Sky colours, and the light of sun, moon and sky | `before/sky.wgsl` | all |
| A sixteenth of the clouds | `before/clouds.wgsl`, `cloud_shape.wgsl` | all |
| Lamp colours, one step outward | `before/lamps.wgsl` | Ultra, RT |
| Shadow map, with wind | `vertex.wgsl` | all |
| Water mirror | Horizon's own | all but Lite |
| Sky, sun, moon, stars | `sky.wgsl`, `sky_read.wgsl` | all |
| Blocks and water | `material.wgsl`, `lighting.wgsl`, `water.wgsl`, in RT `rays.wgsl` | all |
| Mobs, items, particles | `entity.wgsl`, `lighting.wgsl` | all |
| Rain and snow | `weather.wgsl` | all |
| Contact darkness | `post/contact.wgsl` | Ultra, RT |
| Light shafts | `post/shafts.wgsl` | all but Lite |
| Both laid over the picture, then gathered over frames | `post/compose.wgsl`, `post/gather.wgsl` | Ultra, RT |
| Glow | `post/glow_*.wgsl`, and `post/wide_*.wgsl` | all but Lite; wide in Ultra, RT |
| Edges or sharpening, glow | `post/finish.wgsl`, `post/smooth_edges.wgsl` | all but Lite |
| Tone curve and colour | `tonemap.wgsl`, `look.wgsl` | all |

Lite has no pass after the world, so the player's own TAA, FXAA and upscaling keep working.

## Sky and clouds

The sky is a formula: one scattering of sunlight in air, haze and ozone, plus an even share for the rest, fitted to a numeric model of
the atmosphere. It is worked out once a frame into a 256x256 picture of all directions. Fog, water and the light on the land read the
same picture, so far land fades into exactly the sky behind it.

The clouds are drawn by walking through a layer 130 blocks thick, with a few steps toward the sun at each point. A whole picture takes 16
frames. The buffer holds two: one is shown while the other is made. It stores how thick, how sunlit and how far a cloud
is, not its colour, so a jump in time recolours it at once. The reader corrects for how far camera and wind have moved.

## Light

In the Overworld the pack makes the light anew:

- the **beam** of the sun or the moon, by angle and shadow;
- **sky light**, by vanilla's sky level;
- **lamps**, by vanilla's block level, so walls stop them as they always did;
- a little light thrown up from sunlit ground, and a floor set by the Brightness option.

Vanilla paints its face shade into every block. It is taken out of the beam's share, which has a direction of its own, except where the
result would be brighter than white: those are faces vanilla never shaded, such as a torch.

The Nether and the End keep vanilla's light, a little brighter and with warm lamps, and vanilla's fog.

**Shadows.** Lite asks the shadow map once, Quiet Light four times near the camera. Ultra first looks for what casts the shadow, then widens
the edge with the distance to it. RT sends one ray toward a random spot on the sun's disc.

**Lamp colours** in Ultra and RT live in a grid of 64 blocks a side. Each frame a cell takes the strongest colour of its six neighbours, a
little weaker, so colour spreads one block a frame. Only the hue is used; brightness stays vanilla's, so a colour that leaks through
a wall does not show as light.

## Water

Waves tilt the surface for light only; the water stays flat. Beyond Lite, the ground shows through, bent by the waves, and water swallows red first,
so shallows are turquoise and depths blue. Moving light plays on the bottom. The surface mirrors the painted sky with its clouds, then
the land from Horizon's water mirror (one level plane), then in Ultra what a ray finds on screen, or in RT what a traced ray meets.

## Gathering frames

Ultra and RT draw each frame a fraction of a pixel aside and blend it into the ones before. That smooths outlines, and turns a few random
samples a frame into soft shadows. Each pixel looks up where its surface was last frame, and the old colour is kept only as far as it fits
what the new frame shows around that pixel, which stops moving things from leaving trails.

## The look

`look.wgsl` runs last. Bright colours bend toward white partly together, which keeps their hue, and partly each alone. Then come contrast,
vibrance and saturation. With the sliders at neutral, everyday light passes unchanged.
