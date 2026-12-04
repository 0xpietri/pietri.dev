# Studio Asset Style & Pipeline Guide (`studio/`)

Single-source reference for every texture, shader, lighting cue, and 3D asset in `studio/`.
Read this before building or regenerating any studio asset so every surface shares the same
hand-painted lo-fi illustration language without inspecting individual shaders or old reports.

---

## 1. Visual Direction & Reference

- **Master reference**: `/mnt/ai-models/outputs/inputs/room_reference.jpg`
- **Aesthetic**: Cozy lo-fi hand-painted gouache & ink illustration in a dark violet space cabin.
  - **Yes**: matte/satin painted brushwork (`std ≈ 0.022–0.049`), crisp straight pen-inked seams and bevel creases, deep plum/violet shadows, subtle world-space grime, and glowing cyan/pink accent lights.
  - **No**: pixel art, photorealistic PBR noise/scratches, flat untextured solid fills, wobbly/squiggly cartoon lines, or baked-in lighting/shadows inside diffuse textures.
- **Flat-lit textures**: Every 2D albedo texture (`*_paint.webp`, `planks.webp`) must be illumination-leveled so Godot's real lights, SDFGI, SSAO, and vertex/baked AO perform all shading.

---

## 2. Master Color Palette & Material Parameters

### Surfaces & Props

| Surface / Asset | Texture | Texture Mean sRGB / Std | Material Tint / Color | Roughness / Metallic | Shader |
| --- | --- | --- | --- | --- | --- |
| **Walls & Ceiling** | `studio/textures/cabin_paint.webp` (1024×1024, `tile_m = 1.6`) | `[0.462, 0.381, 0.581]` / `0.025` | `wall_tint = ceiling_tint = #675189`; `ceiling_fill = 0.38` | `0.85` / `0.0` | `surface.gdshader` |
| **Floor (Board 0: Plum-Burgundy)** | `studio/textures/planks.webp` (512×1536, 2 vein-free boards) | `[0.389, 0.217, 0.268]` / `[0.023, 0.022, 0.020]` | `floor_tint = Color(0.66, 0.64, 0.68)` | `0.72` / `0.0` (`SPECULAR = 0.35`) | `planks.gdshader` |
| **Floor (Board 1: Plum-Mahogany)** | `studio/textures/planks.webp` (board 1 of 2, vein-free) | `[0.335, 0.190, 0.252]` / `[0.020, 0.017, 0.013]` | `floor_tint = Color(0.66, 0.64, 0.68)` | `0.72` / `0.0` | `planks.gdshader` |
| **Window Frames** | `studio/textures/metal_paint.webp` (1024×1024, `picture_m = 1.2`) | `[0.532, 0.477, 0.631]` / `0.022` | `color = #8b88aa` | `0.42` / `0.45` | `inked_frame.gdshader` |
| **Door Frame** | `studio/textures/metal_paint.webp` | `[0.532, 0.477, 0.631]` / `0.022` | `color = #8b88aa` | `0.42` / `0.45` | `inked_frame.gdshader` |
| **Door Leaf** | `studio/textures/metal_paint.webp` | `[0.532, 0.477, 0.631]` / `0.022` | `color = #726f94` | `0.44` / `0.45` | `inked_frame.gdshader` |
| **Light Casings & Door Hardware** | `studio/textures/metal_paint.webp` (`picture_m = 1.2`) | `[0.532, 0.477, 0.631]` / `0.022` | `color = #3a3352` | `0.50` / `0.40` (door hardware `0.45` / `0.45`) | `inked_box.gdshader` |
| **Door Shadow Gap** | — | — | `albedo = Color(0.05, 0.04, 0.08)` | `0.95` / `0.0` | `StandardMaterial3D` |
| **Furniture (Desk)** | `studio/assets/desk/desk_paint.webp` (1024×1024) | `[0.470, 0.467, 0.656]` / `0.030` | `body = #585c82`, `recess = #46496b`, `dark = #241e36` | `0.78` / `0.08` (`ao_strength = 0.65`) | `inked_furniture.gdshader` |
| **Monitor Rig Hardware** | `studio/assets/monitors/console_metal_{albedo,roughness,normal}.webp` + `monitors_ao.webp` | `[0.724, 0.744, 0.794]` / `0.029` | `metal = #a4aac0`, `anodized = #030306`, `dark = #12111a` | `0.15–0.33` / `0.93` (`anisotropy = 0.72`, `ink_width = 0.0016`) | `brushed_metal.gdshader` |
| **Hydroponic Aluminum Conduit** | `studio/assets/hydroponics/pipe_metal_{albedo,roughness,normal}.webp` + `hydroponics_ao.webp` | `[0.740, 0.770, 0.830]` / `0.036` | `metal = #7e87a4`, `anodized = #34394e`, `dark = #12131e` | `0.14–0.30` / `0.90` (`anodized_metallic = 0.86`, `anisotropy = 0.76`) | `brushed_metal.gdshader` |
| **Upholstery (Bar Stools & Couch)** | `studio/textures/fabric_terracotta.webp` (1024×1024, `scale = 0.38`) + `*_ao.webp` | `[0.727, 0.401, 0.300]` / `0.035` | `fabric = #c2684c`, `recess = #a6513d`, `dark = #381f24`, `sheen = #eba185` (`0.14`) | `0.92` / `0.0` (`SPECULAR = 0.12`) | `inked_fabric.gdshader` |
| **Hydroponic Shelf Foliage (FLUX.1 Kontext Cards)** | `studio/assets/hydroponics/cards/*.webp` (8 species, 512×512 RGBA) | — | Per-species botanical tints & MultiMesh `COLOR.rgb` depth shading | `0.68` / `0.0` (`SPECULAR = 0.22`) | `foliage_card.gdshader` |
| **Aquarium Foliage (Poly Haven CC0)** | `studio/assets/hydroponics/plants/{fern,airy_shrub}_{diff,nor}.webp` + `desk_paint.webp` | — | Submerged emerald tint & MultiMesh `COLOR.rgb` variation | `0.64` / `0.0` (`SPECULAR = 0.26`) | `polyhaven_foliage.gdshader` |
| **BlenderKit Plants (shelf hydrangea/ivy/roses, olive tree; local only, Royalty Free; own materials by default, `lofi_look` off)** | own textures in `studio/assets/blenderkit/*.glb` (git-ignored, `scripts/studio/build_blenderkit_plants.py`) + `desk_paint.webp` | — | `leaf_tint = Color(0.92, 0.94, 1.0)`, `saturation = 0.8`, pot `#3b3550` | `0.70` / `0.0` (`SPECULAR = 0.22`, `alpha_cut = 0.45`) | `blenderkit_foliage.gdshader` |
| **Aquarium Water & Swimming Fish** | `desk_paint.webp` (fish subtle scale modulation) + linear vertex colors (`Col`) | — | Water `#88e8f0` (`alpha = 0.24`), Koi/Goldfish `#de4206`..`#f0a629` | Water `0.08` / `0.04`; Fish `0.35` / `0.04` | `aquarium_water.gdshader`, `fish.gdshader` |
| **Center Screen, Brand & Holograms** | `screen_center.webp` (16:9), `pietri_logo.webp`, `holo_left.webp` (9:16), `holo_right_{top,mid,bot}.webp` | — | `logo = #f6f8ff` (`glow = 0.88`), `holo_tint = #7ff8ff`, `brightness = 0.96` / `1.85` / `1.65` | `0.20` (brand) / `0.22` (center glass) | `brand_light.gdshader`, `monitor_screen.gdshader`, `hologram_screen.gdshader`, `hologram_volume.gdshader`, `hologram_beam.gdshader` |

### Lighting & Lo-Fi Post-Pass (`studio/main.tscn` & `studio/look/lofi.gdshader`)

- **Ceiling tubes** (`CeilingFront`, `CeilingBack`): glowing `#7ff8ff` (`glow = 1.8`), cast light whitened `whiten = 0.86` toward `NeonBar.LILAC = #e4ccff` (`power = 1.6` front / `1.4` back, `reach = 5.0`) so violet walls stay violet rather than shifting slate grey.
- **Wall bars** (`WallBarFront`, `WallBarBack`): pink `Color(1, 0.435, 0.69)` (`#ff6fb0`, `glow = 5.0`, `power = 0.8` front / `0.7` back, `reach = 3.0`).
- **Space fill** (`SpaceFront`, `SpaceBack`): equal shadowless `OmniLight3D`s just inside each window, `Color(0.478, 0.416, 0.816)`, `light_energy = 0.1`, `omni_range = 4.0`. No sun (`DirectionalLight3D`).
- **Environment**: `ambient_light_color = Color(0.353, 0.263, 0.502)`, `ambient_light_energy = 1.1`, `ssao_enabled = true` (`radius = 0.6`, `intensity = 1.5`), `sdfgi_enabled = true`, `adjustment_saturation = 1.45`.
- **Lo-fi screen pass** (`lofi.gdshader`, `amount = 0.0` by default since 2026-12-04, marcos is restyling the ship; at `1.0`): lifts shadows toward `vec3(0.165, 0.122, 0.290)` (`lift = 0.22`), lilac tint `vec3(0.72, 0.62, 0.95)` (`tint_mix = 0.12`), `vignette = 0.38`, `grain = 0.05`.

---

## 3. Ink Stroke & Seam Congruence Spec

All inked shaders include `studio/look/ink.gdshaderinc` (`ink_line`, `ink_line_aa`, `ink_fbm`, `ink_hash`):

- **Continuous AA on wrapped grids (`ink_line_aa`)**: whenever a shader wraps coordinates across cells with `fract`/`floor` (floor planks, wall/ceiling panel seams, frame/casing panel cuts), **always** compute `fwidth(...)` on the continuous coordinate before wrapping and pass it to `ink_line_aa(...)`. Calling `ink_line(...)` directly on a wrapped `across` coordinate causes `fwidth(across)` to spike at the wrap midpoint (`fract(... + 0.5)`), drawing a faint dotted cross artifact across tiles when `lofi` is off.
- **Straight architectural lines**: `wobble = 0.0` everywhere; organic character comes from `ink_line_aa`'s pen-pressure width modulation (`0.55..1.45×`) and natural stroke fade (`fade > 0.0`), not wavy wobble.
- **Deep violet-black ink**: never pure neutral `#000000`; ink shifts toward deep plum/violet (`0.03–0.05` R, `0.02–0.035` G, `0.06–0.085` B).
- **Matte ink finish**: wherever ink covers a pixel (`k` / `ink_mask`), force `ROUGHNESS = 0.96–1.0`, `METALLIC = 0.0`, and `SPECULAR = 0.0`.
- **One-sided edge catch-light (`lit`) & groove**: add a subtle pale violet highlight (`vec3(0.035–0.05) * lit`) along the lit edge of `ink_line`, plus a soft ambient groove darkening (`10–16%`) and world-space `ink_fbm` grime (`grime = 0.16–0.22`, `mottle = 0.08`).

| Shader / Node | Ink Width (m) | Wobble | Fade | Ink Color (linear vec3) | Panel Cuts / Notes |
| --- | --- | --- | --- | --- | --- |
| `surface.gdshader` (Walls/Ceiling) | `0.010` (`0.58–0.72×` sub-panels) | `0.0` | `0.45` (`0.35` sub-panels) | `(0.05, 0.035, 0.085)` | `4×4` primary grid + `row_height = 1.2`; `seam_grime = 0.25` |
| `planks.gdshader` (Floor) | `0.0085` | `0.0` | `0.28` | `(0.04, 0.025, 0.065)` | `25` cols × `1.2 m` planks (`min_piece = 0.3`); `seam_grime = 0.18`; perimeter masked `2.5 cm` from walls |
| `inked_frame.gdshader` (Frames/Door) | `0.0075` (door leaf `0.85×`) | `0.0` | `0.22` | `(0.04, 0.03, 0.07)` | `UV2` profile creases + `seam_step = 1.2` (`0.0` on door leaf); `panel_var = 0.035` |
| `inked_box.gdshader` (Housings/Hardware) | `0.0055` (hardware `0.004`) | `0.0` | `0.22` | `(0.04, 0.03, 0.07)` | `half_size` instance uniform + `seam_step = 1.1` on housings; `panel_var = 0.03` |
| `inked_furniture.gdshader` (Furniture) | `0.0045` | `0.0` | `0.35` | `(0.03, 0.02, 0.06)` | `COLOR.r` bevel crease (`bevel_m = 0.005`) + crevice ink where `ao < 0.18` |
| `inked_fabric.gdshader` (Upholstery) | `0.0012` | `0.0` | `0.35` | `(0.045, 0.022, 0.055)` | `COLOR.r` piping seam ridge (`bevel_m = 0.0035`) + soft crevice ink (`ao < 0.14`) |
| `Room._corners` (18 room edges) | `corner_ink = 0.024` | — | — | `(0.04, 0.03, 0.07)` | Unshaded strips on both faces (`0.55–1.35×` eased pressure every `25 cm`) |

---

## 4. 2D Texture Pipeline (Local FLUX.1 Kontext [dev])

Run generation strictly **one command at a time** (single 16 GiB RTX 3080 on port 8188):

```bash
/home/marcos/lab/comfyui/.venv/bin/python /home/marcos/lab/comfyui/run_kontext.py \
  --lowvram \
  --image /mnt/ai-models/outputs/inputs/room_reference.jpg \
  --prompt "..." \
  --output /mnt/ai-models/outputs/raw/<name>_raw.png \
  --width 1024 --height 1024 --steps 20 --guidance 2.5 --seed 42
```

- **Prompting rules**:
  - Always anchor style to `/mnt/ai-models/outputs/inputs/room_reference.jpg` ("hand-painted matte gouache illustration style").
  - Request flat orthographic top-down view, completely uniform diffuse lighting, no perspective, no shadows, no pixel art, no black outlines.
  - For wood or painted surfaces matching `room_reference.jpg`, keep brushwork calm and **vein-free** (explicitly forbid wood grain veins, cathedral curves, knots, and stripes; avoid words like `"floor"` or `"planks"` in raw prompts so FLUX does not bake dividing lines).
- **Mandatory post-processing** (`scripts/studio/make_cabin_texture.py`, `make_metal_texture.py`, `make_floor_texture.py` via ComfyUI's Python with Pillow + NumPy):
  1. Crop 4% border on all sides to remove diffusion vignette.
  2. Resize or center-crop to exact target aspect (`1024×1024` tiles; `256×1536` per board → `512×1536` 2-board atlas for `planks.webp`, targeting `640–1300 px/m`).
  3. **Flat-field illumination leveling**: fit and subtract a 2D linear plane (`[1, x, y]`), then high-pass with Gaussian blur (`radius = 32–64`).
  4. Cosine half-tile wrap-blend for seamless tiling surfaces (`cabin_paint.webp`, `metal_paint.webp`).
  5. Normalize sRGB mean and brushwork contrast (`std ≈ 0.022–0.035`), save as WebP (`quality = 92, method = 6`), and generate a `/tmp/*_preview.png` check image.
- **Godot `.import` settings** (every 3D texture `.webp.import`):
  - `mipmaps/generate=true`
  - `detect_3d/compress_to=0` (prevents lossy block artifacts on subtle painted gradients)
  - Run `/home/marcos/.local/bin/godot --headless --path studio --import` after adding or replacing any `.webp` or `.glb`.

---

## 5. 3D Asset Pipeline (Blender 5.3 & Local Image-to-3D)

### Hard-Surface Furniture (`scripts/studio/build_desk.py` pattern)

- Model procedurally in Blender Python (`/home/marcos/.local/bin/blender --background --python ...`) in real metres (`Y`-up on export via `export_yup=True`, bottom resting cleanly at `y = 0.0`).
- **Bevels & Vertex Colors (`Col`)**:
  - Apply 2-segment bevels (`BEVEL_WIDTH = 0.005 m` main edges, `0.0022 m` hardware/handles).
  - Write linear vertex colors in attribute `Col`:
    - `R`: `1.0` at bevel ridge, `0.0` on flat faces (drives `inked_furniture.gdshader` crease ink).
    - `G`: material zone (`0.0` = `body_color`, `0.5` = `recess_color`, `1.0` = `dark_color`).
- **Baked AO**: unwrap cleanly and bake 1024×1024 Cycles ambient occlusion (`AO_SAMPLES = 48`) to `studio/assets/<prop>/<prop>_ao.webp` (grayscale WebP `quality = 90`).
- **Export & Scene Setup**: export `.glb` (`export_materials="NONE"`, `export_vertex_color="ACTIVE"`), save `.blend` to `/mnt/ai-models/outputs/clean/`, apply `inked_furniture.gdshader` via a `@tool` script (`studio/furniture/<prop>.gd`), and enable `SHADOW_CASTING_SETTING_DOUBLE_SIDED` and `GI_MODE_STATIC`.

### Organic Props (Image-to-3D)

1. Generate clean front/3/4 concept art in the reference's style with `run_kontext.py` (neutral background).
2. Remove background with BiRefNet (`/home/marcos/lab/triposg/prep_input.py`) and reconstruct mesh with TRELLIS.2 (`/home/marcos/lab/trellis2/run_trellis2.py`) or TripoSG (`/home/marcos/lab/triposg/run_triposg.py`).
3. Clean, decimate, scale to real metres, bake AO, and shade in Blender/Godot to match the studio palette and ink treatment.

### Room Coordinate & Scale Conventions

- Origin `(0, 0, 0)` is center of the main floor (`y = 0` floor, `y = 3.2` ceiling).
- Interior shell: `6.0 m` wide (`x ∈ [-3.0, +3.0]`), `3.2 m` tall, `7.2 m` ceiling length (`z ∈ [-3.6, +3.6]`), `5 × 6` grid of `1.20 × 1.20 m` hull panels.
- Front window (`-z`, sill `0.85 m`, tilt `20°`) extends floor to `z ≈ -4.455 m`; back window (`+z`, sill `1.2 m`, tilt `20°`) extends floor to `z ≈ +4.328 m` (total floor `6.0 × 8.783 m ≈ 52.7 m²`).
- Left wall (`x = -3.0`) holds the cabin door (`0.86 × 2.06 m` centered at `z = 0.60`, in hull bay `cz = 3`).

---

## 6. Asset Verification Checklist

1. **Import**: `/home/marcos/.local/bin/godot --headless --path studio --import`
2. **Headless tests**: `/home/marcos/.local/bin/godot --headless --path studio --script res://tests/run_tests.gd` (`0 failed`)
3. **Visual GPU capture**: `/home/marcos/.local/bin/godot --path studio --script res://tools/capture.gd -- /tmp/shots 1280 720` and inspect the relevant `.png` files directly.
4. **Docs & previews**: update affected `docs/reports/studio/*.webp` previews, add a concise report in `docs/reports/`, and verify `npm run check` passes.
