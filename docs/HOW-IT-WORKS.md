# How it works

One source tree, `src/`, makes five packs. `tools/build.py` keeps the lines meant for an edition and writes a manifest,
`horizon-shaders.toml`, with small WGSL files. Horizon runs each file at one stage of drawing a frame.

## The order of a frame

| Step | File | Editions |
| --- | --- | --- |
| Sky colours, rainbow, northern lights, and the light of sun, moon and sky | `before/sky.wgsl`, `before/shows.wgsl` | all |
| A sixteenth of the clouds | `before/clouds.wgsl`, `cloud_shape.wgsl` | all |
| Lamp colours, one step outward | `before/lamps.wgsl` | Ultra, RT, Super Ultra |
| Bounced light, an eighth of it | `before/probes.wgsl`, `gi_places.wgsl`, `gi.wgsl` | Ultra, RT, Super Ultra |
| Shadow map, with wind | `vertex.wgsl` | all |
| Water mirror | Horizon's own | all but Lite and Super Ultra |
| Sky, sun, moon, stars | `sky.wgsl`, `sky_read.wgsl` | all |
| Blocks and water | `material.wgsl`, `lighting.wgsl`, `water.wgsl`, in RT and Super Ultra `rays.wgsl` | all |
| Mobs, items, particles | `entity.wgsl`, `lighting.wgsl` | all |
| Rain and snow | `weather.wgsl` | all |
| Contact darkness | `post/contact.wgsl` | all but Lite |
| Colours of the blocks in view, for the next frame's bounced light | `post/learn.wgsl` | Ultra, RT |
| Light shafts | `post/shafts.wgsl` | all but Lite |
| Both laid over the picture (Quiet Light: in the last pass), then gathered over frames | `post/compose.wgsl`, `post/gather.wgsl` | Ultra, RT, Super Ultra |
| Glow | `post/glow_*.wgsl`, and `post/wide_*.wgsl` | all but Lite; wide in Ultra, RT, Super Ultra |
| Edges or sharpening, glow | `post/finish.wgsl`, `post/smooth_edges.wgsl` | all but Lite |
| The sky behind the Nether and the End | `post/other_sky.wgsl`, `stars.wgsl` | all but Lite |
| Tone curve and colour | `tonemap.wgsl`, `look.wgsl` | all |

Lite has no pass after the world, so the player's own TAA, FXAA and upscaling keep working.

## Sky and clouds

The sky is a formula: one scattering of sunlight in air, haze and ozone, plus an even share for the rest, fitted to a numeric model of
the atmosphere. It is worked out once a frame into a 256x256 picture of all directions. Fog, water and the light on the land read the
same picture, so far land fades into exactly the sky behind it.

The clouds are drawn by walking through a layer 130 blocks thick, with a few steps toward the sun at each point. A whole picture takes 16
frames. The buffer holds two: one is shown while the other is made. It stores how thick, how sunlit and how far a cloud
is, not its colour, so a jump in time recolours it at once. The reader corrects for how far camera and wind have moved.

The rainbow and the northern lights are added to that same picture, so they cost next to nothing and show in water. One texel of its last
row remembers how lately it rained. The thin high clouds are drawn with the sky itself; water shows only their glow.

## Light

In the Overworld the pack makes the light anew:

- the **beam** of the sun or the moon, by angle and shadow;
- **sky light**, by vanilla's sky level;
- **lamps**, by vanilla's block level, so walls stop them as they always did;
- a little light thrown up from sunlit ground, and a floor set by the Brightness option.

Vanilla paints its face shade into every block. It is taken out of the beam's share, which has a direction of its own, except where the
result would be brighter than white: those are faces vanilla never shaded, such as a torch.

In the Nether and the End (`other_worlds.wgsl`) vanilla's light says only how bright a place is, and the pack how that falls on each side of
a block: in the Nether the biome's colour from above and embers from below, stronger near the lava sea; in the End pale from above, violet
from the void. The biome's colour is vanilla's fog colour at full brightness. Horizon asks a pack for a sky only in the Overworld, so the
one behind everything there is painted in a post pass (`post/other_sky.wgsl`) where the depth is 0. Lite has no such pass, and its far haze
fades into Minecraft's own colour. Other dimensions, from mods or data packs, keep vanilla's light and fog.

**Shadows.** Lite asks the shadow map once. The others first look for what casts the shadow, then widen the edge with the distance to it:
Quiet Light within 44 blocks and with the same points at every pixel, Ultra with points that change and are gathered over frames. RT sends one ray toward a random spot on the sun's disc.

**Shadow depth** gives the land a stronger sun and a weaker sky than the air has, by day and out of rain. The sky itself keeps its colours.

**Relief** cuts a block's face into vanilla's 16 by 16 texels, compares each with its nearest neighbour across and down, and rounds the edge
between them. Three texture reads a pixel, within 18 blocks. Textures finer than 16 by 16 get the same coarse steps.

**Stained glass.** Horizon draws see-through blocks into a second shadow map with their colours. A lit point asks it once.

**Lamp colours** from Ultra up live in a grid of 64 blocks a side. Each frame a cell takes the strongest colour of its six neighbours, a
little weaker, so colour spreads one block a frame. Only the hue is used; brightness stays vanilla's (Super Ultra: see below), so a colour that leaks through
a wall does not show as light.

## Ultra and RT: light that bounces, without ray tracing hardware

The same grid of light probes as Super Ultra's (next section), filled another way:

- **The rays walk.** Horizon keeps a grid of the blocks around the camera, 128 a side, for packs to read. A ray steps from block to block
  through it, 44 at most. Plants, glass, rails, ladders and small lamps let it pass, stained glass colours it; slabs, stairs, carpets,
  thin snow, signs and pressure plates count as whole blocks.
- **Colours are learned.** The grid says where a block is, not what it looks like. The material stage leaves each solid pixel's colour and light
  in Horizon's surface target, and `post/learn.wgsl` takes about 32,000 pixels a frame of it into a kept table: one colour for a block's top, one for its sides.
  So biome colours, resource packs and mods come out right. A block nobody has looked at yet is taken for grey stone, or green if it is leaves.
- **The sun** where a ray ends is one look into the shadow map, with the colour of stained glass.
- **The sky** counts too: a ray that flies off upward brings the sky's light. It takes the place of four fifths of vanilla's sky light, which goes round
  every corner alike. In a place vanilla's sky level calls dark no such ray counts, so a wide cave stays dark; before anybody has looked there, the light where the player is decides.
- Only probes beside a block, or a little above the ground, are worked out. Bounced sunlight is made 1.7 times as strong as it is, for the look.

Past about 40 blocks sideways and 25 up or down it fades into plain light: Horizon's grid moves in steps of 16 blocks and may end 48 away. The Nether
and the End go without; lava's bounced glow cost 4 to 5 ms there and hardly showed.

## Super Ultra: light that bounces, lamps with shadows, mirrors

Everything in RT, and three more things done with rays. Without ray tracing they are left out, and the picture is close to
Ultra's: the clouds and the shadow map are finer, and water mirrors only what is on screen.

**Bounced light.** Around the camera stands a grid of light probes, one a block, 128x64x128, each tied to its place in the world. A probe
holds the light that arrives on six faces, as six numbers of 32 bits. Each frame an eighth of the probes sends 16 rays each. What a ray meets
gives back its colour times the light there: sky, sun (one more ray), lamps, and what the probes already hold, so light bounces on and on.
A probe goes through the same 128 directions round after round, and shows only whole rounds, evened out with the open cells beside it:
that keeps its light still. One inside a block counts for nothing.
The probes hold bounced light only: a ray that meets nothing adds nothing, because sky light still comes from vanilla's level as in the
other editions. That keeps the brightness close to theirs. Past about 50 blocks sideways and 25 up or down it fades into Ultra's light.

**Lamps.** Horizon lists the lamps near each point. As in vanilla the strongest rules, and the others together add no more than a third.
The four that would give most get a ray each. What a ray counts for fades toward the fifth lamp's share, so little changes where two
lamps trade places. A seventh of vanilla's lamp light always stays, so no lit corner
goes black, and where vanilla has light that no listed lamp explains, such as beside lava, vanilla's is used.

**Mirrors.** Water, puddles, glass, ice, metal and polished stone send one ray each. What it meets is lit by the probes and by a sun ray of its own.
Super Ultra has no need of Horizon's water mirror, so the world is not drawn a second time for it.

## Water

Waves tilt the surface for light only; the water stays flat. Beyond Lite, the ground shows through, bent by the waves, and water swallows red first,
so shallows are turquoise and depths blue. Moving light plays on the bottom. The surface mirrors the painted sky with its clouds, then
the land from Horizon's water mirror (one level plane), then in Ultra what a ray finds on screen, or in RT and Super Ultra what a traced ray meets.

## Gathering frames

Ultra, RT and Super Ultra draw each frame a fraction of a pixel aside and blend it into the ones before. That smooths outlines, and turns a few random
samples a frame into soft shadows. Each pixel looks up where its surface was last frame, and the old colour is kept only as far as it fits
what the new frame shows around that pixel, which stops moving things from leaving trails.

## The look

`look.wgsl` runs last. Bright colours bend toward white partly together, which keeps their hue, and partly each alone. Then come contrast,
vibrance and saturation. With the sliders at neutral, everyday light passes unchanged.
