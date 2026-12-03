# The studio, step 6: floor-standing hydroponic wall module with FLUX.1 Kontext foliage cards & animated fish

Date: 2026-12-03. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2, `docs/spec/ASSET_STYLE.md`.

## What changed

- **Floor-standing aquaponic / hydroponic module (`scripts/studio/build_hydroponics.py` → `studio/assets/hydroponics/hydroponics.glb`, `hydroponics_ao.webp`)**:
  - **Placement & grounding**: Placed flush against the `+X` wall (`x = +3.0 m`, centered at `z = 2.40 m`, spanning `z ∈ [1.30, 3.50]`, depth `0.44 m`, height `2.86 m`) directly opposite the desayunador, leaving comfortable walkway clearance behind `BarStoolRight`. Unlike the floating kitchen, the 3-door cabinet base rests solidly on the floor (`y = 0.000 m`).
  - **One grow-light bar per shelf & clean sides**: 5 horizontal planting troughs (Row 0 tank deck + Rows 1–4 elevated NFT troughs) each have their own dedicated full-width LED grow-light fixture mounted directly underneath the shelf above / top canopy, plus a dedicated aquarium LED bar beneath the tank deck. Vertical brushed-titanium recirculation pipes, cantilevered brackets, and a right-side manifold block replace the side vining plants and floor pot omitted from the reference.
- **8 FLUX.1 Kontext illustrated botanical species on 3D curved cards (`scripts/studio/make_hydro_plant_cards.py`, `scripts/studio/build_hydroponics_cards.py` → `studio/assets/hydroponics/cards/*.webp`, `hydroponics_cards.glb`, `studio/look/foliage_card.gdshader`)**:
  - Generated 8 lush, ink-outlined anime/cyberpunk botanical sprites locally via FLUX.1 Kontext anchored to `/mnt/ai-models/outputs/inputs/hydro_style_ref.jpg`, cleaned with border-seeded background/shadow removal and RGB edge dilation into `512×512` RGBA WebPs.
  - **Top shelf (Row 4 — non-edible ornamental)**: `ornamental_green` (trailing pothos & ferns) + `ornamental_crimson` (crimson-magenta coleus centerpiece) using `PlantCardTrail` to drape softly over the top trough rim.
  - **Lower 4 shelves (Rows 0–3 — edible crops)**: `lettuce_green` (butterhead), `lettuce_purple` (Lollo Rosso), `cherry_tomato`, `chili`, `strawberry` (with white blossoms), and `arugula` instanced across 3–4 overlapping depth layers (`ShelfPlants`, 169 `MultiMeshInstance3D` clusters) over a recessed dark plum `BackPanel` (`#262038`).
  - Uses `PlantCardCluster` (3 intersecting arched cards with smooth dome vertex normals) and `studio/look/foliage_card.gdshader` (`ALPHA_SCISSOR_THRESHOLD = 0.45`, root-pinned sway, `BACKLIGHT` grow-light translucency).
- **Illuminated aquarium, Poly Haven aquatic plants & animated swimming fish**:
  - Low-iron glass front/side panes (`TankGlass`), gently rippling aqua water surface (`TankWater`, `studio/look/aquarium_water.gdshader`), river-pebble substrate with 7 mossy river stones (`Aquascape`), 16 Poly Haven CC0 submerged aquatic fern/shrub clusters (`TankPlants`, `studio/look/polyhaven_foliage.gdshader`), rising air bubbles (`AirBubbles`), and 9 animated swimming koi/goldfish (`FishSchool`) driven by `Hydroponics.step_fish(dt)` and `studio/look/fish.gdshader`.
- **Scene, lighting & tests (`studio/furniture/hydroponics.{gd,tscn}`, `studio/main.tscn`, `studio/tests/run_tests.gd`, `studio/tools/capture.gd`)**:
  - 3 evenly spaced zero-specular `OmniLight3D`s per shelf (`#ffdef4`) and 3 inside the aquarium (`#c8f8ff`) so foliage, backing panels, and fish read evenly with zero glass specular hotspots.
  - Updated `docs/spec/ASSET_STYLE.md`.

## Tests & verification

- `godot --headless --path studio --script res://tests/run_tests.gd`: **1733 passed, 0 failed** (including `_hydroponics_stands_opposite_desayunador`, verifying floor contact, wall alignment, stool walkway clearance, 5 distinct per-shelf grow bars, 8 `foliage_card` MultiMesh species strictly inside trough bounds with no side/floor plants, Poly Haven `TankPlants`, and 12 s of fish swimming inside `TankGlass`).
- Visual GPU capture (`back`, `kitchen-bar`, `hydro-wide`, `hydro-front`, `hydro-tank`, `hydro-plants`) saved to `docs/reports/studio/*.webp` and inspected directly.
- `npm run check`: verified clean (web site untouched).
