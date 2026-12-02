# The studio, step 3: CNC brushed-titanium pietri holographic workstation

Date: 2026-12-02. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2, `docs/spec/ASSET_STYLE.md`.

## What changed

- **Brushed-titanium PBR texture set + lowercase `pietri` brand mark** (`scripts/studio/make_console_metal_textures.py`, `scripts/studio/make_monitor_textures.py` → `studio/assets/monitors/`):
  - `console_metal_albedo.webp`, `console_metal_roughness.webp`, and `console_metal_normal.webp` (`1024×1024`): derived from a local FLUX.1 Kontext [dev] brushed-titanium generation, illumination-leveled, wrapped seamlessly, and blended with periodic FFT horizontal anisotropic brushed grain.
  - `pietri_logo.webp` (`768×144`): 4× supersampled crisp white lowercase **`pietri`** in +33% vertical-stretched `Orbitron Medium` (`scripts/studio/fonts/Orbitron-Medium.ttf`) with open tracking (`0.20`) and widened `i` dot-to-stem air gap (also exported to `public/brand/pietri-logo.webp` and `public/brand/favicon.png`).
  - `screen_center.webp` (`1024×576`, 16:9), `holo_left.webp` (`540×960`, 9:16), and `holo_right_{top,mid,bot}.webp` (`540×372`, `540×254`, `540×254`): solid butterfly Pop!_OS desktop + transparent backdrop reticles and grids alternating cabin cyan (`#7ff8ff`), pink (`#ff6fb0`), and lilac (`#c89cff`).
- **Creative CNC-machined 3D console & aligned holographic rig** (`scripts/studio/build_monitors.py` → `studio/assets/monitors/monitors.glb`, `monitors_ao.webp`, `/mnt/ai-models/outputs/clean/monitors.blend`):
  - **Compact swept brushed-titanium `pietri` console** (`0.284 × 0.082 × 0.0445 m`), positioned toward the back of the desk (`CONSOLE_Y = +0.045 m`): cantilevered floating shadow-reveal plinth, `16°` tilted front face with a recessed dark anodized nameplate pocket framing `BrandBadge`, flanking anodized calibrator pins, horizontal machined end-cap cooling grooves, `45°` upper perimeter chamfer, sculpted rear optical hood + side cheek collars framing one continuous cyan emitter strip (`EmitterGlow`), and Cycles-baked `monitors_ao.webp`.
  - **ONE uniform soft cyan halo (`HoloBeam`)**: single continuous fanned sheet sweeping gently beneath all 3 wings.
  - **Aligned height across all 3 wings (`z ∈ [0.148, 0.58675 m]`, world `Y ∈ [0.908, 1.347 m]`)**: ~35" curved solid 16:9 Pop!_OS display (`ScreenCenter`) inside a razor-thin glowing cyan perimeter (`ScreenCenterFrame`), unified 9:16 left wing (`HoloLeft` + 3D ringed planet `HoloVolLeft`), and 3 stacked modular right panels (`HoloRightTop/Mid/Bot` + 3D wireframe globe, 16 protruding 3D EQ bars, and dual-depth 3D tubular waveforms).
- **Anisotropic metal & backlit brand shaders** (`studio/look/`, `studio/furniture/monitors.gd`, `studio/main.tscn`):
  - `brushed_metal.gdshader`: PBR anisotropic shader driving Godot 4 `TANGENT` / `BINORMAL` / `ANISOTROPY` (`0.72`) and micro-groove normals (`0.18`) across brushed titanium (`metal_color = #a4aac0`, `metallic = 0.93`, `roughness = 0.15..0.33`), deep matte jet-black anodized fascia (`#030306`), and rubber plinth, plus crisp fine ink bevel creases.
  - `brand_light.gdshader` + `Monitors/LogoLight` (`OmniLight3D` at `(0, 0.026, 0.052)`, soft white `#f6f8ff`, `light_energy = 0.010`, `light_size = 0.12`): backlights lowercase `pietri` (`glow_energy = 0.88`) with crisp letterforms and open counter spacing, casting a real gentle white light pool onto the desk surface directly in front of the brand mark.

## Tests & Visual Verification

- `godot --headless --path studio --script res://tests/run_tests.gd`: **242 passed, 0 failed** (including `_monitors_sit_centered_over_desk_knee_space`, verifying all 14 named meshes, `brushed_metal.gdshader` with `console_metal_*.webp`, `brand_light.gdshader` with `pietri_logo.webp`, `Monitors/LogoLight`, aligned 3-wing heights, 3D volumetric objects, swappable display API, and slanted-window clearance).
- `godot --path studio --script res://tools/capture.gd -- /tmp/shots 1280 720 front,desk-monitors,monitors-front,monitors-close`: captured and visually verified; compressed WebP previews saved in `docs/reports/studio/`.
- `npm run check`: lint, TypeScript check, and unit tests pass (web Three.js site untouched).

## Try it

```
godot --path studio
godot --headless --path studio --script res://tests/run_tests.gd
```
