# The studio, step 4: painted metal textures, crisp strokes & cabin door

Date: 2026-12-02. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2.

## What changed

- **Local FLUX.1 Kontext painted metal** (`scripts/studio/make_metal_texture.py` → `studio/textures/metal_paint.webp`, 1024×1024 lossless mipmapped WebP): generated from `room_reference.jpg` via local FLUX.1 Kontext [dev] (`run_kontext.py`), planar- and Gaussian-leveled for flat illumination, cosine wrap-blended for seamless tiling, and normalized to preserve the existing lilac-grey metal mean (`mean sRGB = [0.532, 0.477, 0.631]`) with clean subtle brushwork (`std = 0.022`, eliminating the muddy blotches and streaks of `metal.webp`).
- **Crisp strokes & symmetric panel cuts** (`studio/look/inked_frame.gdshader`, `studio/look/inked_box.gdshader`, `studio/lights/neon_bar.gd`, `studio/room/room.gd`):
  - Harmonized ink stroke width (`0.0075` on frames, `0.0055` on light housings), tighter stroke fade (`0.22`), and subtle edge highlights matching `surface.gdshader` and `inked_furniture.gdshader`.
  - Added symmetric procedural panel cuts (`seam_step = 1.2` on `WindowFrames` aligned at top/bottom center `x = 0`; `seam_step = 1.1` on `NeonBar` housings dividing each 3.3 m casing into 3 equal 1.10 m segments) and seated `NeonBar` rim bars cleanly below the flange without Z-fighting.
- **Standard metallic cabin door** (`studio/room/room.gd`, `studio/main.tscn`, `studio/lights/light_rig.gd`):
  - Removed the left-wall portal (`PortalSwirl`, `PortalFrame0..2`, `PortalLight`, and `LightRig.portal`) and closed the left-wall mesh.
  - Added a standard-sized single cabin door (`0.86 × 2.06 m`, centered at `door_z = 0.65` in left-wall bay `cz = 2`) with a sleek chamfered rounded-top metallic frame (`DoorFrame`, `0.075 m` depth so oblique angles stay free of perspective stretching), dark shadow reveal (`DoorGap`), beveled recessed-panel metallic leaf (`DoorLeaf`), discreet dark grip handle (`DoorHandle`), and threshold (`DoorThreshold`).

## Tests

- `/home/marcos/.local/bin/godot --headless --path studio --script res://tests/run_tests.gd`: **160 passed, 0 failed**.
- `npm run check`: lint, TypeScript check, and unit tests pass (the web Three.js site is untouched).

## Try it

```
godot --path studio
godot --headless --path studio --script res://tests/run_tests.gd
```

## Previews

- [door.webp](studio/door.webp)
- [left.webp](studio/left.webp)
- [frame-detail.webp](studio/frame-detail.webp)
- [ceiling.webp](studio/ceiling.webp)
- [corner-detail.webp](studio/corner-detail.webp)
- [front.webp](studio/front.webp)
- [front-wide.webp](studio/front-wide.webp)
- [back.webp](studio/back.webp)
