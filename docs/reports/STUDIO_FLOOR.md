# The studio, step 5: vein-free 2-wood floor, AA wrap fix & asset style guide

Date: 2026-12-02. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2, `docs/spec/ASSET_STYLE.md`.

## What changed

- **Two vein-free local FLUX.1 Kontext wood boards** (`scripts/studio/make_floor_texture.py` → `studio/textures/planks.webp`, 512×1536 atlas of two 256×1536 boards side by side): replaced the previous floor strips (and an initial veined 3-wood pass) with two harmonious, vein-free matte painted plum woods generated from `room_reference.jpg` via local FLUX.1 Kontext [dev] (`run_kontext.py`), planar- and Gaussian-leveled (`radius = 48`), cosine wrap-blended, and normalized to calm gouache brushwork matching `cabin_paint.webp` and `metal_paint.webp`:
  - Board 0 (Muted Plum-Burgundy): `mean sRGB = [0.389, 0.217, 0.268]`, `std = [0.023, 0.022, 0.020]`
  - Board 1 (Deeper Plum-Mahogany): `mean sRGB = [0.335, 0.190, 0.252]`, `std = [0.020, 0.017, 0.013]`
- **Fixed dotted midpoint cross artifact (`ink_line_aa`)** (`studio/look/ink.gdshaderinc`, `planks.gdshader`, `surface.gdshader`, `inked_frame.gdshader`, `inked_box.gdshader`):
  - Calling `fwidth(across)` inside `ink_line()` on `fract(... + 0.5)`-wrapped coordinates spiked at every plank's midpoint (`x = 0.5`, `y = 0.5`), producing a faint dotted cross visible when `lofi` was turned off.
  - Added `ink_line_aa(..., float aa, ...)` accepting continuous pre-wrap screen-space derivatives (`fwidth(p.x)`, `fwidth(p.y)`, `fwidth(world.*)`, `fwidth(along)`, `fwidth(local.x)`), completely eliminating the artifact across all wrapped shaders (verified with `nolofi` capture).
- **Mipmapped lossless import & congruent ink shader** (`studio/textures/planks.webp.import`, `studio/look/planks.gdshader`, `studio/room/room.gd`):
  - Enabled `mipmaps/generate=true` and `detect_3d/compress_to=0` on `planks.webp` with a `2.5%` horizontal UV inset per board to prevent neighbor bleed.
  - Harmonized plank gaps (`boards = 2`, `gap_width = 0.0085`, `gap_wobble = 0.0`, `gap_fade = 0.28`, `gap_color = (0.04, 0.025, 0.065)`), matte ink finish (`ROUGHNESS -> 0.98`, `SPECULAR -> 0.0`), subtle bevel catch-light, groove darkening, seam grime (`seam_grime = 0.18`), and perimeter masking against `Room._corners`.
- **Asset style & pipeline spec** (`docs/spec/ASSET_STYLE.md`, linked from `README.md`, `studio/README.md`, and `CLAUDE.md`): documented the full studio color palette, ink stroke & `ink_line_aa` parameters, local FLUX.1 Kontext texture pipeline, Blender/image-to-3D conventions, and verification checklist in a single place.

## Tests

- `/home/marcos/.local/bin/godot --headless --path studio --script res://tests/run_tests.gd`: **168 passed, 0 failed** (including `ink_line_aa` check, floor ink congruence, and per-board calm brushwork / distinctness / tonal similarity checks).
- `npm run check`: lint, TypeScript check, and unit tests pass (the web Three.js site is untouched).

## Try it

```
godot --path studio
godot --headless --path studio --script res://tests/run_tests.gd
```

## Previews

- [floor.webp](studio/floor.webp)
- [front-wide.webp](studio/front-wide.webp)
- [front.webp](studio/front.webp)
- [back.webp](studio/back.webp)
- [left.webp](studio/left.webp)
- [door.webp](studio/door.webp)
