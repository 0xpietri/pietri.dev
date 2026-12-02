# The studio, step 3: cabin walls & ceiling

Date: 2026-12-02. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2.

## What changed

- **Local FLUX.1 Kontext violet paint** (`scripts/studio/make_cabin_texture.py` → `studio/textures/cabin_paint.webp`, 1024×1024 lossless mipmapped WebP): generated from `room_reference.jpg` via local FLUX.1 Kontext [dev] (`run_kontext.py`), flat-field leveled, cosine wrap-blended for seamless tiling, and normalized to a clean matte violet (`mean sRGB = [0.462, 0.381, 0.581]`).
- **Unified walls & ceiling material + corner color fix** (`studio/room/room.gd`, `studio/lights/neon_bar.gd`, `studio/main.tscn`):
  - Both `Walls` and `Ceiling` now share `cabin_paint.webp`, the same `seed = 1.0`, the same `tile_m = 1.6`, and the same rich dark violet tint (`wall_tint = ceiling_tint = #675189`), with `ceiling_fill = 0.38` balancing grazing tube light against direct wall illumination.
  - Warmed `NeonBar.LILAC` from `#efe6ff` to `#e4ccff` and set `whiten = 0.86` on `CeilingFront` and `CeilingBack` so the cyan ceiling tubes no longer shift the directly lit upper walls toward cold slate blue-grey while keeping the glowing tubes `#7ff8ff` cyan.
- **Exact world-space seam alignment & architectural sub-panel variations** (`studio/look/surface.gdshader`):
  - Replaced UV-based 1.2 m panel seams (which left 5 cm slivers at `x = ±2.40` and carried crooked Gemini bevel highlights) with exact-fit world-space subdivisions (`panel_counts = 4 × 4` over `4.9 × 5.2 m` and `row_height = 1.2 m`) using shared world-space stroke keys so every ceiling joint continues cleanly down the walls and window cheeks.
  - Added subtle architectural sub-panel details (`panel_detail`, `panel_var`) inspired by `room_reference.jpg`: a continuous central bulkhead strap (`z = ±0.032 m`), a segmented upper bulkhead frieze with subtle corner rivets (`y = 2.86 m`), inset recessed hull plates and modular splits on selected wall bays, plinth trim on the low bay walls, and outer corner ceiling plates.

## Tests

- `godot --headless --path studio --script res://tests/run_tests.gd`: all checks pass (**0 failed**), including violet base-color checks and exact shared wall/ceiling material & panel-grid verification.
- `npm run check`: lint, TypeScript check, and unit tests pass (the web Three.js site is untouched).

## Try it

```
godot --path studio
godot --headless --path studio --script res://tests/run_tests.gd
```

## Previews

- [corner-detail.webp](studio/corner-detail.webp)
- [front.webp](studio/front.webp)
- [front-wide.webp](studio/front-wide.webp)
- [left.webp](studio/left.webp)
- [ceiling.webp](studio/ceiling.webp)
- [back.webp](studio/back.webp)
- [portal.webp](studio/portal.webp)
