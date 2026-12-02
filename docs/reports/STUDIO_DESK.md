# The studio, step 2: the desk

Date: 2026-12-02. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2.

## What changed

- **The desk** (`scripts/studio/build_desk.py` → `studio/assets/desk/desk.glb`, `1.85 × 0.78 × 0.76 m`): the first 3D furniture asset in `studio/`, built cleanly in Blender with 2-segment bevels, a 3-drawer pedestal on the **left** (matching marcos's reference picture), clean left outer panel (no side niche), discreet dark horizontal handles, open knee space on the right, recessed back modesty panel, and Cycles-baked ambient occlusion (`studio/assets/desk/desk_ao.webp`).
- **Hand-painted surface texture** (`studio/assets/desk/desk_paint.webp`): seamless matte painted metal texture derived from marcos's reference picture via local FLUX.1 Kontext [dev] (ComfyUI), with flat even lighting so Godot's lights and shadows do the shading.
- **Reusable furniture shader** (`studio/look/inked_furniture.gdshader`): combines the triplanar painted texture, baked AO, world-space grime, and pen-inked bevel creases (`look/ink.gdshaderinc`) driven by linear vertex-colour channels (`Col.r` crease ridge, `Col.g` material zone).
- **Scene & placement** (`studio/furniture/desk.gd`, `studio/furniture/desk.tscn`, `studio/main.tscn`): placed under `Furniture/Desk` at `(0.3, 0, -2.93)` inside the front window bay, below the `0.85 m` sill, with double-sided shadows and inspector-tweakable tints/ink.
- **Front wall bar clearance** (`studio/lights/neon_bar.gd`, `studio/main.tscn`): added an optional `NeonBar.light_size` override and tightened `WallBarFront` (`light_drop = 0.04`, `light_size = 0.06`) so its omni-light soft-shadow spheres stay in front of the strip instead of clipping into the desk, while keeping the pink neon bar itself unchanged.

## Tests

- `godot --headless --path studio --script res://tests/run_tests.gd`: **112 passed, 0 failed** (including `_desk_stands_under_front_window`, verifying geometry, vertex colours/UVs, `inked_furniture.gdshader`, floor contact, front-sill clearance, and left-side drawer pedestal).
- `npm run check`: lint, TypeScript check, and unit tests pass (the web Three.js site is untouched).

## Try it

```
godot --path studio
godot --headless --path studio --script res://tests/run_tests.gd
```
