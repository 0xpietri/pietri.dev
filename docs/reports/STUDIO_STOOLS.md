# The studio, step 5: futuristic cantilever bar stools & shared terracotta upholstery

Date: 2026-12-03. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2, `docs/spec/ASSET_STYLE.md`.

## What changed

- **Shared warm terracotta upholstery (`studio/textures/fabric_terracotta.webp`, `studio/look/inked_fabric.gdshader`)**:
  - Generated a flat-lit hand-painted gouache bouclé weave with local FLUX.1 Kontext (`run_kontext.py`) and leveled/wrapped it into a seamless `1024 × 1024` tile via `scripts/studio/make_fabric_texture.py` (mean sRGB `[0.727, 0.401, 0.300]`, `std = 0.035`).
  - Built `studio/look/inked_fabric.gdshader` to be reused across both the bar stools and the future couch (`sillón`): triplanar local-space weave sampling, vertex-color upholstery/piping/backing zones, soft cloth Fresnel sheen (`#eba185` at `0.14`), Cycles AO shading, and crisp pen-inked tailored piping seams (`ink_width = 0.0012`).
- **Futuristic Option B cantilever bar stool (`scripts/studio/build_stool.py` → `studio/assets/stool/stool.glb`)**:
  - **Light brushed-titanium cantilever sled frame (`BrushedMetal`, `brushed_metal.gdshader`)**: continuous U-runner floor base on 4 dark anodized glides (`y = 0.000 m`), angled front columns with smooth `R ≈ 7 cm` bends, integrated cantilevered footrest at `y = 0.285 m` with dark anodized anti-slip tread, under-seat structural cradle, and swept rear backrest cradle arms + horizontal spine bridge with anodized mounting collars.
  - **Plush terracotta bouclé cushions (`Upholstery`, `inked_fabric.gdshader`)**: thick `~10 cm` pillowed D-shaped seat cushion (`0.46 × 0.43 m`, seat crown `0.757 m`) and floating ~`195°` wrap-around horseshoe barrel backrest (`0.51 m` outer width, `1.015 m` rear peak tapering to `0.930 m` rounded armrest tips) with tailored ink-lined piping seams and shared `1024 × 1024` Cycles AO (`studio/assets/stool/stool_ao.webp`).
- **Facing placement at the desayunador (`studio/furniture/stool.{gd,tscn}`, `studio/main.tscn`)**:
  - Placed `BarStoolLeft` at `(0.40, 0.0, 3.02)` (`+90°` Y, facing `+X`) and `BarStoolRight` at `(1.65, 0.0, 3.02)` (`-90°` Y, facing `-X`) symmetrically across the cantilevered `1.05 m` desayunador, keeping armrests outside the counter edge and clearing the kitchen cabinets and walkway.

## Tests & verification

- `godot --headless --path studio --script res://tests/run_tests.gd`: **1650 passed, 0 failed** (including `_bar_stools_face_across_desayunador`).
- Visual GPU capture (`back`, `kitchen-wide`, `kitchen-bar`, `kitchen-detail`, `stool-detail`) updated in `docs/reports/studio/*.webp`: verified warm terracotta readability under violet/pink/cyan lighting, crisp tailored seam ink, brushed-titanium highlights, floor grounding, and facing clearances.
- `npm run check`: verified clean (web site untouched).
