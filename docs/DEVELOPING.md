# Developing

## What you need

- To build: `sh`, `zip` and `sha256sum`.
- For the tools: Python 3.11 or newer with `wgpu`, `numpy` and, for the preview, `pillow`. Last run with Python 3.13, wgpu 0.33 and numpy 2.5.

```sh
python3 -m venv venv
venv/bin/pip install wgpu numpy pillow
```

Keep the `venv` folder outside the repository, or do not commit it.

To run the tools on the processor instead of the graphics card, on Linux with Mesa:

```sh
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json
```

Unset it before you start the game. With it set, Horizon falls back to OpenGL and does not draw the pack.

## Build

```sh
tools/pack.sh         # dist/quiet_light-<version>.hshader
tools/pack.sh lamps   # dist/quiet_light_lamps-<version>.hshader
```

The same sources give the same bytes, so the printed SHA-256 can be compared. `README.md`
is part of the pack, so changing it changes the sum; the files in `docs/` are not.

## Check

```sh
python tools/render_test.py
python tools/wind_test.py
python tools/preview.py out.png --time evening --rain 0.5 --set quality=High
```

| Tool | What it checks | What it does not |
| --- | --- | --- |
| `render_test.py` | colour maths: neutral changes nothing, no broken values at any slider's end | shadows, water, glow, shafts |
| `wind_test.py` | roots stay put, joined blocks stay joined, nothing moves too far | how the wind looks |
| `preview.py` | that every stage runs, and roughly how it looks | speed, or the game's exact picture |

`preview.py` takes `--time day|evening|night|cave`, `--size`, `--rain`, `--eye x,y,z`, `--look yaw,pitch`, `--clock` and
`--set option=value ...`.

Horizon's own checker reads a finished pack the way the registry does:

```sh
cargo horizon-mod check dist/quiet_light-<version>.hshader
```

None of these replaces a look in the game.

## Common changes

**Add an option.** Add an `[[options]]` entry, put its id in a `[[pages]]` list, and read it with `override <id>` in each
file that uses it. The default beside `override` should match the manifest. A `choice` arrives as the position in its list, starting from 0.

**Change a lamp's colour.** Edit its `[[lights]]` entry. A lamp takes the first entry that names it, so keep the torches in the list:
without them they took on a wrong, bluish colour in the coloured pack.

**Make another plant sway.** Add its sprite to the matching `[[materials]]` list: 1 leaves, 2 low plants, 3 and 4 the lower and
upper halves of tall plants.

**Change something in `lamps.wgsl`.** `tools/pack.sh` edits that file and the manifest by matching text. Build both packs after
any change to those lines, and check that the lamps pack still calls `block_light_color`.

Read [Performance](PERFORMANCE.md#lessons-for-changing-the-pack) before adding a pass or a texture read.

## Release checklist

1. Raise `version` in `horizon-shaders.toml`, and the file name in `README.md`.
2. Add the changes to `CHANGELOG.md`.
3. Run both tests, build both packs, and check both.
4. Look at them in the game: day, evening, night, a cave, rain, and by water.
5. Take new pictures for `images/` if the look has changed.

## Not tested yet

As of 0.8.0: a coloured light held in the hand in the main pack, long walks, natural caves, the Nether, and any machine other
than the laptop described in [Performance](PERFORMANCE.md).
