# The studio, step 10: mate, termo, yerba, LED display and steam on the desayunador

Date: 2026-12-03. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2, `docs/spec/ASSET_STYLE.md`.

## What changed

- **Mate set model (`scripts/studio/build_mate_set.py` → `studio/assets/mate_set/mate_set.glb`, `mate_set_ao.webp`)**: an unbranded Stanley-style termo with a rear handle and a curved display on the opposite side, and a brushed-aluminum calabaza mate with yerba and an ornate silver bombilla. Built in Blender from local TRELLIS.2 profile measurements, with a shared Cycles AO bake.
- **Textures (`scripts/studio/make_mate_textures.py`)**: calabaza albedo, yerba albedo and normal, and the termo's display picture (`termo_led.webp`).
- **Shaders (`studio/look/`)**: `spun_metal` (lathe-spun aluminum for the mate and the termo's steel rings), `mate_organic` (yerba and calabaza), `termo_led` (the termo's telemetry display) and `mate_steam` (a faint procedural plume over the mate, no shadows).
- **Scene**: `studio/furniture/mate_set.{gd,tscn}` placed under `Furniture/MateSet` on the fold-up desayunador (`studio/main.tscn`). New capture shots `mate-close`, `mate-detail`, `mate-led` in `studio/tools/capture.gd`.

## Tests

`godot --headless --path studio --script res://tests/run_tests.gd` → **475 passed, 0 failed**. New checks cover the set's presence and meshes, the shared termo material, AO and texture bindings, the steam's opacity and shadow settings, the termo's height (29–33 cm) and the mate sitting clear of the termo on the counter.

## Pictures

GPU captures (RTX 3080, Forward+): `docs/reports/studio/mate-close.webp`, `mate-detail.webp`, `mate-led.webp`.
