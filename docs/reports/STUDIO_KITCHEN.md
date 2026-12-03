# The studio, step 4: cabin expansion & floating futuristic kitchen

Date: 2026-12-02. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2.

## What changed

- **Expanded studio cabin (`6.0 × 3.2 × 7.2 m` ceiling / `6.0 × 8.783 m` floor ≈ `52.7 m²`)**:
  - Updated `studio/room/room.gd`, `studio/look/surface.gdshader`, `studio/look/planks.gdshader`, `studio/main.tscn`, `studio/tools/capture.gd`, and `docs/spec/ASSET_STYLE.md` for an exact `5 × 6` grid of `1.20 × 1.20 m` square hull panels (`door_z = 0.60` centered in bay `cz = 3`), symmetrically shifted desk/monitors (`z = -3.93`), and balanced dual ceiling/wall lights.
- **Floating futuristic kitchen & cantilevered desayunador (`scripts/studio/build_kitchen.py` → `studio/assets/kitchen/kitchen.glb`)**:
  - **Zero-leg floating design (`18 cm` clear air below)**: full monolith spans `x ∈ [-2.95, +1.45]` (`4.40 m` wide) against the back wall (`z = +4.328 m`), leaving a generous **`1.55 m`** open lane on the right (`+x`) beside the desayunador and `5 cm` reveal on the left (`-x`).
  - **Under-counter modules (`0.90 m` counter height)**: compact `45 cm` double-drawer `DishDrawer` dishwasher (`0.45 m`), under-sink twin doors + **`24 cm` deep** dark brushed-titanium sink basin (clean basin with no drainer, centered circular titanium drain ring + crossbars + matte dark cavity, and arched gooseneck temperature-LED faucet `< 1.20 m` sill), 4-drawer under-counter fridge & `-18°C` freezer (`0.95 m`), 3-drawer storage bank (`0.57 m` — giving `1.52 m` uninterrupted prep counter), built-in dark anodized/smoked-glass oven (`0.46 m`, symmetric with the cooktop above and inset `47 cm` from left wall) beneath a **`44 cm` low-glare matte obsidian 2-burner inline domino induction cooktop** (`GlowPink` symmetric front-to-back rings) + matching `44 cm` linear brushed-titanium downdraft extractor, and outer left-wall vertical storage pull-out (`0.47 m`).
  - **15 cm cascade riser & rounded cantilevered desayunador (`1.05 m`)**: dark anodized capacitive touch strip + soft non-blooming cyan cove LED (`GlowRiser`, `emission = 0.55`, no USB-C or cables), flying `1.20 m` cantilever wing with **`14 cm` rounded front corners**, clean top surface (no light circles), tapered brushed-titanium keel ribs + curved underside LED loop beneath, `+X` storage niche in the rear module, and an integrated `61 × 45 × 20 cm` flush planter trough with volcanic substrate in the rear junction zone.
- **Materials, AO & shader fixes**:
  - Shared `2048 × 2048` Cycles AO atlas (`studio/assets/kitchen/kitchen_ao.webp`) across `CabinetBody`, `Countertop`, and `BrushedMetal`.
  - Wrapped in `studio/furniture/kitchen.gd` / `kitchen.tscn` with `inked_furniture.gdshader`, `brushed_metal.gdshader`, and 4 shadowless cyan under-glow `OmniLight3D`s.
  - Fixed both `studio/look/inked_furniture.gdshader` and `studio/look/brushed_metal.gdshader` so `ink_line` only evaluates on actual bevel ridges (`smoothstep(0.01, 0.15, COLOR.r)`), eliminating faint diagonal `ink_noise` bands on flat panels and sink surfaces.

## Tests & verification

- `godot --headless --path studio --script res://tests/run_tests.gd`: **287 passed, 0 failed** (including `_kitchen_floats_under_back_window`).
- Visual GPU capture (`back`, `kitchen-wide`, `kitchen-bar`, `kitchen-detail`, plus sink close-up check): verified `1.55 m` open space, `14 cm` rounded desayunador front corners with clean top, `24 cm` deep sink with matte drain, and inset vertical inline 2-burner domino hob; updated `docs/reports/studio/*.webp`.
- `npm run check`: ESLint, Prettier, `tsc -b`, and Vitest (`41 passed`) all pass (web site untouched).

## v2 Redesign (2026-12-03): Symmetric Lowered Back Window, Tall Fridge, Ceiling-Integrated Upper Bay & Glare-Free Glass-Divider Pecera

- **Lowered symmetric back window & relocated neon bar (`studio/room/room.gd`, `studio/main.tscn`)**:
  - `Room` back window lowered to **`1.05..2.38 m`** (`back_sill = 1.05`, `back_top = 2.38`, `back_side_margin = 0.65`), expanding downward into the space freed by removing the counter neon bar.
  - `WallBarBack` moved underneath the floating upper shelf at `(0, 2.405, 3.64)` shining downward; `SpaceBack` centered at `y = 1.72 m`; `Kitchen` placed at `z = 4.383 m` flush against the new back wall; `BarStoolLeft`/`BarStoolRight` at `(0.20, 0, 2.75)` and `(1.45, 0, 2.75)`.
- **Ceiling-integrated symmetric upper bay & glare-free pecera (`scripts/studio/build_kitchen.py`, `studio/furniture/kitchen.gd`, `studio/look/aquarium_water.gdshader`)**:
  - **Ceiling-integrated symmetric upper hydroponic bay (`x ∈ [-2.98, +2.98]`, `y ∈ [2.43, 3.20 m]`)**: flush ceiling top canopy matching `Hydroponics` (recessed soffit + brushed-titanium grow-light bar housing + `UpperGrowLight`), mirrored bottom floating shelf with **zero visible brackets below**, wall-side pillars, dark backing panel, and an empty satin NFT trough (`show_upper_plants = false` for now).
  - **Tall floating fridge (`-X`, `x ∈ [-2.98, -2.35]`, `y ∈ [0.18, 2.00 m]`)**: lower drawers aligned with `1.05 m` sill + tall `20°`-slanted upper door. Both `45 cm` side bays (`y ∈ [2.00, 2.43 m]`) remain open.
  - **Slimmed floating counter (`x ∈ [-2.35, +0.40]`, `2.75 m`) & clear glass pecera divider**: sink/faucet shifted forward (`by = 0.148`) to clear the `1.05 m` window frame; removed the opaque cascade riser (`GlowRiser` / riser slab) and replaced it with a **clear glass `-X` divider (`0.90..1.05 m`)** so the pecera is visible from the sink.
  - **Glare-free panoramic pecera (`x ∈ [+0.40, +2.45]`, `y ∈ [0.18, 1.05 m]`)**: `TankGlass` and `aquarium_water.gdshader` switched to `unshaded` so room lights never bounce white glare off the glass lid or water surface, keeping the 9 river stones, 22 Poly Haven submerged plants, 12 swimming fish, and 18 bubbles crisp.
  - **Stretched cantilevered desayunador (`x ∈ [+0.40, +1.25]`, `y = 1.05 m`)**: extends forward to `z = 1.884 m` (midpoint with hydroponics).
- **Verification**:
  - `godot --headless --path studio --script res://tests/run_tests.gd`: **1752 passed, 0 failed**.
  - GPU visual renders (`back`, `kitchen-wide`, `kitchen-bar`, `kitchen-detail`, `kitchen-pecera`, `kitchen-fridge`, `stool-detail`) inspected directly in `docs/reports/studio/*.webp`.
  - `npm run check`: clean (`0 errors`).
