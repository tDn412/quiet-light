# Quiet Light

A gentle colour grade for [Horizon](https://playhorizon.dev), written for shader API 0.2.
It changes colour only: no shadows, reflections or new sky.

- **Exposure** and **white balance** (temperature and tint)
- **Contrast**, **vibrance** and **saturation**
- A light **vignette**, and optional **film grain**

The defaults give slightly richer colours, a little more contrast and softly darkened corners.
With every slider at its neutral value (contrast and saturation 1, the rest 0) the picture is unchanged.

## Install

1. In Horizon, open **Options → Video Settings → Shaders → Open Pack Folder** and put
   `quiet_light-0.1.0.hshader` there.
2. In **Shader Packs…**, pick **Quiet Light**, then tune it on its options page.

## Files

| File | What it does |
| --- | --- |
| `horizon-shaders.toml` | the manifest: passes and options |
| `common.wgsl` | colour helpers |
| `post/white_balance.wgsl` | pass 1: exposure and white balance |
| `post/grade.wgsl` | pass 2: contrast, vibrance, saturation, grain, vignette |
| `tools/pack.sh` | builds the `.hshader` |
| `tools/render_test.py` | runs the passes on the GPU over a drawn test scene and checks the results (needs `wgpu`, `numpy`, `pillow`) |

Made with the help of AI (Claude). MIT, see [LICENSE](LICENSE).
