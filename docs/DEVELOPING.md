# Developing

## What you need

Python 3.11 or newer. Building needs nothing else. The tests need `wgpu` and `numpy`; `tools/make_noise.py` needs `numpy` and `pillow`.

```sh
python3 -m venv venv
venv/bin/pip install wgpu numpy pillow
```

Keep the `venv` folder outside the repository, or do not commit it. Put it on `PATH`: the tools call `python`.

The tests ask for a processor-only driver and never touch the graphics card. On Linux with Mesa, this also hides the card from them:

```sh
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json
```

Unset it before you start the game. With it set, Horizon falls back to OpenGL and does not draw the pack.

## Build

```sh
python tools/build.py                    # all five to dist/
python tools/build.py standard           # one: lite, standard, ultra, rt, super
python tools/build.py ultra --dir /tmp/x # as a plain folder, to read what an edition really contains
```

The same sources give the same bytes. Lines for some editions only stand between marks:

```wgsl
//#if ultra rt
...
//#else
...
//#end
```

In `src/pack.toml` the marks have no slashes: `#if ultra rt`. `super` gets the lines marked `rt` as well as its own. The lines are cut, not switched by a constant: Horizon does costly
work for a name the code can reach, even if it never runs. See [Performance](PERFORMANCE.md#lessons-for-changing-the-pack).

## Check

```sh
tools/check.sh             # builds all five and runs the registry's checker (cargo-horizon-mod, on PATH)
python tools/look_test.py
python tools/wind_test.py
python tools/bounce_test.py
python tools/contact_test.py
```

| Tool | What it checks |
| --- | --- |
| `check.sh` | that Horizon will accept every edition |
| `look_test.py` | the colours: neutral changes nothing, no broken value at any slider's end; the sky at every hour: no specks, no jumps |
| `wind_test.py` | roots stay put, joined blocks stay joined, nothing moves too far |
| `bounce_test.py` | Ultra's bounced light in a small made-up world: open ground gets the whole sky, a shut room none, a red wall reddens what is beside it |
| `contact_test.py` | contact darkness (rays too, against a made-up floor and wall) leaves flat ground and walls clean at four window sizes, and corners dark |

None of these replaces a look in the game. Look at every edition you touched: noon, sunset, night, rain, by water and under it, a room
with lamps, the Nether and the End.

## Common changes

**Add an option.** Add an `[[options]]` entry, put its id in a `[[pages]]` list, and read it with `override <id>` in each
file that uses it. The default beside `override` should match the manifest. A `choice` arrives as the position in its list, starting from 0.

**Change a lamp's colour.** For lamps in the hand, edit its `[[lights]]` entry. For placed lamps from Ultra up, find the lamp's
`[[materials]]` id in `src/pack.toml` and edit that number in `gives` in `src/lamp_hues.wgsl`. An id from 30 on is a whole block with the
light of the id 20 lower.

**Make another plant sway.** Add its sprite to the matching `[[materials]]` list: 1 leaves, 2 low plants, 3 and 4 the lower and
upper halves of tall plants.

**Make another block shiny.** Add its sprite to the `polished` or `metal` list under `[[tags]]` in `src/pack.toml` (Super Ultra).

**Traps.** `from` is a reserved word. Every file of a stage shares one module, so names must differ. In the sky, material and entity stages
there is no `linear_sampler`: sample with a texture's own. In a pass smaller than the picture, never go from `input.uv` to a pixel of `scene_depth` and back: the middle lies between two pixels and rounding picks either. Take a whole pixel and its own middle (`point_of` in `post/contact.wgsl`). Never store to a vector's component picked at run time (`v[i] = x`): DirectX 12's older compiler refuses it; use `select`. Do not read components of a `let` bound to a constant vector there: use `var`.

## Release checklist

1. Raise `version` in `src/pack.toml`.
2. Add the changes to `CHANGELOG.md`.
3. Run the five checks above.
4. Look at all five in the game.
5. Take new pictures for `images/` if the look has changed.
6. Commit, build once more (the README goes into every pack), and attach the five files from `dist/` to a GitHub release.

## Not tested yet

1.1.1 and 1.1.2 have not been in the game at all: the speed was judged by the AMD compiler's own count, the colours in a small drawn scene, and the fixes by reading or by the tests above. RT's bounced light has never been seen. Also, since 1.0.0: Ultra and RT on a strong graphics card, DirectX 12, Super Ultra on any RTX card, HDR displays, resource packs with their own water, natural caves on foot, and any
machine other than the laptop described in [Performance](PERFORMANCE.md).
