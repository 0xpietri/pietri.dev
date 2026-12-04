# The studio, step 9: slimmed ceiling upper bay, depth-aligned twin aluminum pipes, lifted/lengthened shelves, fixed fridge lights & corner controls

Date: 2026-12-03. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2, `docs/spec/ASSET_STYLE.md`.

## What changed

- **Local FLUX.1 Kontext brushed aluminum conduit PBR maps (`scripts/studio/make_pipe_metal_textures.py` → `studio/assets/hydroponics/pipe_metal_{albedo,roughness,normal}.webp`)**:
  - Anchored to `/mnt/ai-models/outputs/inputs/hydro_pipe_ref.jpg`, generated flat-lit brushed aluminum via `run_kontext.py` (`--seed 108`), and post-processed into seamless `1024×1024` albedo (`mean=[0.74, 0.77, 0.83]`, `std=0.036`), roughness (`[0.168, 0.316]`), and lathe micro-groove normal maps.
  - Added backwards-compatible `anodized_metallic`, `anodized_roughness`, and `anodized_specular` uniforms to `studio/look/brushed_metal.gdshader` so gunmetal ribbed couplings and flanges gleam with anisotropic brushed aluminum.
- **Slimmed ceiling upper bay (`7 cm` bottom fascia), lifted `+8 cm` & lengthened `+11 cm` middle shelves, and depth-aligned twin aluminum conduits (`scripts/studio/build_hydroponics.py`, `scripts/studio/build_kitchen.py`, `studio/furniture/hydroponics.gd`, `studio/main.tscn`)**:
  - Slimmed the ceiling-integrated upper L-bay's bottom slab across both `Kitchen` and `Hydroponics` from `15 cm` to `7 cm` (`y ∈ [2.510, 2.580]`), raised `WallBarBack` to `y = 2.485 m`, and lifted all 3 middle hydroponic shelves `+8 cm` (`SHELF_Y_BOTS = (1.475, 1.820, 2.165)`) so Shelf 0 clears the holographic console top (`1.390 m`) by `8.5 cm`.
  - Reoriented `HydroPipe` into twin depth-aligned vertical aluminum conduits (`PIPE_LX = -0.985`, `PIPE_A_LZ = 0.090`, `PIPE_B_LZ = 0.210`, zero wall-mount brackets), gaining `+11 cm` of extra length on the 3 middle shelves (`LX_SHELF_FRONT = -0.865`, 15 net pots per wall arm), with dedicated T-hubs, ribbed couplings, and bolted flange connections from **each** pipe into every shelf.
- **Repositioned & stretched holograms + physical corner controls (`scripts/studio/build_hydroponics.py`, `studio/furniture/hydroponics.gd`)**:
  - Shifted `HoloPanel0..3` left (`lx ∈ [-1.015, +1.015]`, `HOLO_WIDTH = 0.479`), vertically centered on the `43.3°` slope (`s ∈ [0.0555, 0.4155]`), ending right at the breakfast bar cut (`world_z = 3.723 m`). Removed `HoloBeams`, emitter bezels, and all LED strips beneath the holograms.
  - Added physical tactile controls in the sloped corner bay beside the breakfast bar (`lx ∈ [1.045, 1.215]`): recessed titanium switchplate, 2 rotary dials, 3×2 tactile pushbutton matrix with tiny status pips, and a guarded master rocker switch, leaving the louvered wall block (`lx ∈ [1.264, x_top_c]`) untouched.
- **Two steady non-flickering fridge lights (`scripts/studio/build_kitchen.py`, `studio/furniture/kitchen.gd`)**:
  - Replaced the fridge accents with strictly 2 solid, proud, non-overlapping chill bars (`GlowFridge`) shaded `UNSHADED` below HDR bloom threshold (`albedo_color = Color("#98f6ff") * 0.92`, `metallic_specular = 0.0`) so camera motion never causes shimmer or flicker.
- **Sealed upper L-bay corner backing (`scripts/studio/build_hydroponics.py`)**:
  - Replaced `Hydroponics`'s rectangular upper-bay backing (`LX_UPPER_BACK = +0.812`) with a slanted-edge recessed panel (`zone = 0.5`, `#46496b`) extending flush to `lx_wall(y) - 0.014` (`y ∈ [2.615, 3.015]`), eliminating the purple ship-wall gap in the L-corner while keeping `1.4 cm` wall clearance.
- **Counter-attached end-riser with recessed cove LED (`scripts/studio/build_kitchen.py`, `studio/furniture/kitchen.gd`)**:
  - Added a `4.5 cm` fixed end-riser (`bx ∈ [0.352, 0.397]`, `bz ∈ [0.900, 1.050]`) attached directly to the main countertop (`0.90 m`) across a crisp `3 mm` fold seam from the fold-up desayunador (`bx ∈ [0.400, 2.376]`, `bz ∈ [0.990, 1.050]`), keeping the folding table's full length and under-bar clearance independent.
  - Framed inside dark anodized trim with a soft non-blooming cyan L-wrapped LED (`GlowRiser`, `emission = 0.85`) and zero-specular `RiserGlow` accent light.

## Tests & verification

- `godot --headless --path studio --script res://tests/run_tests.gd`: **432 passed, 0 failed**.
- GPU `1280×1280` visual captures inspected directly (`back`, `kitchen-wide`, `kitchen-bar`, `kitchen-fridge`, `kitchen-pecera`, `hydro-wide`, `hydro-front`, `hydro-tank`, `hydro-plants`) and saved under `docs/reports/studio/*.webp`.
- `npm run check`: ESLint, Prettier, `tsc -b`, and Vitest (`41 passed`) all passed with 0 errors.

![Studio back wall with slimmed ceiling upper bay, lifted shelves, and twin depth-aligned pipes](studio/back.webp)
![Depth-aligned twin aluminum pipes with individual connections to all 3 lengthened & lifted shelves](studio/hydro-front.webp)
![Physical corner controls beside breakfast bar and untouched louvered wall tower](studio/kitchen-pecera.webp)
![Tall fridge with two fixed non-flickering chill bars](studio/kitchen-fridge.webp)
