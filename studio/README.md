# pietri.dev studio (Godot)

The ship's cabin as marcos's local studio: the master version of the room, with real lights
he can dim, a camera he can put anywhere, and 4K recording. The web cabin (three.js, `src/`)
is going to be distilled from it later (exported `.glb` with baked light); for now the two live
side by side and this one does not change the site.

What is here (step 1, 2026-12-01, updated 2026-12-02): the room shell, desk, and cabin door.
Walls, floor, ceiling, a standard-sized metallic cabin door on the left wall, and the two windows
rebuilt wide and leaning in at the top like the reference picture, wearing local FLUX.1 Kontext
textures (`textures/cabin_paint.webp`, `textures/metal_paint.webp`, `textures/planks.webp`,
`assets/desk/desk_paint.webp`). See [`docs/spec/ASSET_STYLE.md`](../docs/spec/ASSET_STYLE.md)
for the complete palette, ink stroke, and asset pipeline specification.
Lights: the two ceiling tubes and the two bars under the windows, as real lights, plus a faint
light from space. Only the desk is placed so far; no bedside lamp and no kitchen yet.

## Open it

Godot 4.5.1 (standard build, not .NET):

```
godot --path studio --editor   # the editor
godot --path studio            # run the studio
```

or open `studio/project.godot` from Godot's project manager. The first open imports the
pictures, which takes a few seconds.

## Inside the studio

| Key | Does |
| --- | --- |
| Right mouse button (hold) | look round |
| W A S D | move |
| Q / E | down / up |
| Shift | faster |
| Wheel | zoom (field of view) |
| Ctrl + 1..9 | save the current shot |
| 1..9 | go back to a saved shot |
| Tab | show / hide the lights' panel |

The panel has a slider per group (General, Techo, Barras de pared, Luz del espacio)
and one for the lo-fi finish (0 is a clean picture). The same sliders are on the `Lights`
node in the editor's inspector. Each tube's own power, colour, reach and number of lights are
on its node (`Lights/CeilingFront`, ...).

The room's shape is on the `Room` node: size (the web's 5.2 x 3.2 x 5.2 m), and for each window
its width, sill height and tilt in degrees. Changing them rebuilds the room in the editor.
The surfaces' tints (walls, ceiling, floor), the random grime and the ink widths (joints and
corners) are on the same node. The floor is laid from the two vein-free boards in `textures/planks.webp`.
The wall bars stay where they are: after changing a window's sill or tilt, move its bar onto
the bay's low wall (the tests check it).

## Recording in 4K

Godot's Movie Maker writes every frame, however long it takes, so the take is smooth even if
the PC can't keep up live:

```
godot --path studio --write-movie renders/take.avi --resolution 3840x2160 --fixed-fps 30
```

(`renders/` is ignored by git.) Hide the panel with Tab first. `.avi` is MJPEG; for a smaller
file, use a `.png` path to get one picture per frame and join them with ffmpeg.

## Checks

```
godot --headless --path studio --script res://tests/run_tests.gd
```

Preview pictures (what the PR shows):

```
godot --path studio --script res://tools/capture.gd -- /tmp/shots 1920 1080
```

## Local hardware & asset pipeline

Complete visual style, palette, ink parameters, and step-by-step asset rules live in
[`docs/spec/ASSET_STYLE.md`](../docs/spec/ASSET_STYLE.md). Workstation setup for building and
previewing studio assets locally (no cloud generation needed):

- **Hardware**: AMD Ryzen 9 5900HX (16 threads), 31 GiB RAM, NVIDIA GeForce RTX 3080 Laptop GPU (16 GiB VRAM, Vulkan 1.4 / CUDA).
- **Godot 4.5.1** (`/home/marcos/.local/bin/godot`):
  - Headless tests: `godot --headless --path studio --script res://tests/run_tests.gd`
  - Import new textures/meshes: `godot --headless --path studio --import`
  - GPU preview captures: `godot --path studio --script res://tools/capture.gd -- /tmp/shots 1280 720`
- **Blender 5.3.0** (`/home/marcos/.local/bin/blender`): headless hard-surface modeling, bevel vertex colours, Cycles AO baking, and `.glb` export (for example `scripts/studio/build_desk.py`).
- **Local AI tools** (code and venvs under `/home/marcos/lab/`, weights and outputs under `/mnt/ai-models/`):
  - **2D textures & style transfer (ComfyUI + FLUX.1 Kontext [dev])**: `/home/marcos/lab/comfyui/.venv/bin/python /home/marcos/lab/comfyui/run_kontext.py` (manages local ComfyUI automatically; pass `--lowvram` on 16 GiB VRAM with FP8 + T5-XXL). Weights in `/mnt/ai-models/models/comfyui/` (`flux1-dev-kontext_fp8_scaled.safetensors`, `clip_l.safetensors`, `t5xxl_fp8_e4m3fn_scaled.safetensors`, `ae.safetensors`). Seamless WebP post-processing helpers: `scripts/studio/make_cabin_texture.py` (walls/ceiling), `scripts/studio/make_metal_texture.py` (frames, light casings, and cabin door), and `scripts/studio/make_floor_texture.py` (2-wood vein-free floor planks atlas `textures/planks.webp`), using ComfyUI's venv with Pillow + NumPy.
  - **Image-to-3D (organic props / references)**:
    - **TRELLIS.2-4B** & **TRELLIS-image-large**: `/home/marcos/lab/trellis2/run_trellis2.py` (weights in `/mnt/ai-models/models/trellis2/`).
    - **TripoSG** + **BiRefNet** background removal: `/home/marcos/lab/triposg/run_triposg.py` and `/home/marcos/lab/triposg/prep_input.py` (weights in `/mnt/ai-models/models/triposg/`).
- **Shared reference & output directories**:
  - Reference illustration: `/mnt/ai-models/outputs/inputs/room_reference.jpg`
  - Raw AI outputs: `/mnt/ai-models/outputs/raw/`
  - Cleaned `.blend` / `.glb` intermediate files: `/mnt/ai-models/outputs/clean/`

## Not yet

- The real sky: the stars through the windows are a stand-in shader. origen's sky
  (`@origen/sky`) comes in a later step.
- The island picture in the big window.
- Furniture and props (they come one by one, as 3D assets).
- The avatar, streaming and the camera moves to the computer screen.

In the editor, turn off the preview sun (the sun icon above the 3D view): Godot adds it to any
scene without a sun of its own, and it lights the room through the windows. The running studio
(F5) has no sun.
