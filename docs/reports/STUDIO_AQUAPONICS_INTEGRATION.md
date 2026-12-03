# The studio, step 8: relocated +X pecera, corner drawers under fold-up desayunador & +Z bar stools

Date: 2026-12-03. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2, `docs/spec/ASSET_STYLE.md`.

## What changed

- **Relocated +X panoramic pecera under the diagonal console (`scripts/studio/build_hydroponics.py`, `studio/furniture/hydroponics.{gd,tscn}`)**:
  - Moved the single studio aquarium from the kitchen back wall onto the `+X` wall directly beneath the `43.3°` holographic console (`x ∈ [2.380, 3.000] m`, `z ∈ [1.884, 3.723] m`, `y ∈ [0.180, 1.050] m`), floating `18 cm` clear of the floor with a matching `GlowCyan` under-belly strip.
  - Built a rimless two-sided panoramic `TankGlass` enclosure (unshaded, zero specular), upward-facing animated `TankWater` (`aquarium_water.gdshader`), `TankLight` internal overhead bar + 4 zero-specular fill lights (`TankLight_0..3`), `Aquascape` gravel bed + 9 mossy boulders, submerged Poly Haven `TankPlants` (`fern` + `airy_shrub`), 12 animated swimming `FishKoi` / `FishSmall` fish, and rising `AirBubbles`.
- **Reduced matte-dark `TechMetal` console + back-right corner drawer block**:
  - Reduced the matte-dark anodized `TechMetal` lower section on `+X` to ONLY the `43.3°` diagonal holographic console (`y ∈ [1.050, 1.390] m`) over the pecera, keeping the 4 centered holographic telemetry panels (`HoloPanel0..3`, including fish tracking on `holo_water.webp` and botanical leaf scan on `holo_climate.webp`).
  - Placed the matte-dark technical service drawer block into the back-right (`+X/+Z`) corner (`x ∈ [2.380, 3.000] m`, `z ∈ [3.723, 4.365] m`, `y ∈ [0.180, 1.390] m`) rising cleanly to Shelf 0's L-return and clearing the `20°` slanted back wall, with 3 wide industrial drawers opening directly **beneath** the relocated fold-up desayunador (`z = 3.723..4.365 m`, brushed-titanium pulls, `CornerDrawerGlow` wash, and cyan fluid gauges).
- **Relocated fold-up back-wall desayunador & +Z bar stools (`scripts/studio/build_kitchen.py`, `studio/furniture/kitchen.{gd,tscn}`, `studio/main.tscn`)**:
  - Removed all tank meshes, shaders, fish, plants, and tank lights from `Kitchen`; trimmed the kitchen floating belly and brackets to `x <= 0.395 m`.
  - Moved the stepped breakfast bar into the vacated back-wall slot (`x ∈ [0.400, 2.376] m`, `z ∈ [3.723, 4.368] m`, `y ∈ [0.990, 1.050] m`), keeping its stepped-up `1.05 m` height and counter depth, completely open underneath for stools and corner drawer access, finished with 3 small brushed-titanium rear pivot hinges (`x = 0.64, 1.38, 2.12 m`) and an underside front cyan LED hairline.
  - Relocated `BarStoolLeft` (`(0.86, 0, 3.38)`) and `BarStoolRight` (`(1.62, 0, 3.38)`) side-by-side facing `+Z` toward the back-wall desayunador & space window with comfortable clearance to both the bar and the `+X` pecera.
  - Preserved all 4 bare L-shaped hydroponic shelves (`show_shelf_plants = false`, `Kitchen.show_upper_plants = false`) and seamless connected L-shaped grow lights.

## Tests & verification

- `godot --headless --path studio --script tests/run_tests.gd`: **405 passed, 0 failed** (verified removal of `Kitchen` pecera meshes/nodes, relocated fold-up desayunador height/depth/open-underbelly and 3 rear hinges, `+Z`-facing side-by-side bar stools with slab & pecera clearance, moved `+X` pecera bounds, submerged `TankPlants`, `12 s` of animated `FishSchool` swimming inside `TankGlass`, corner `TechMetal` drawer block beside the desayunador, centered holograms, `20°` back-wall clearances, and `18 cm` floating air gap).
- `npm run check`: ESLint, Prettier, `tsc -b`, and Vitest (`41 passed`) all passed with 0 errors.
- GPU `1280x1280` captures (`back`, `kitchen-wide`, `kitchen-bar`, `kitchen-pecera`, `hydro-wide`, `hydro-front`, `hydro-tank`, `hydro-plants`) saved in `docs/reports/studio/*.webp` and visually inspected via `read_file`.

![Studio back wall overview](studio/back.webp)
![Fold-up desayunador, rear hinges, and +Z bar stools](studio/kitchen-bar.webp)
![Corner technical drawers opening beneath fold-up bar beside +X pecera](studio/kitchen-pecera.webp)
![Relocated +X pecera under centered holographic console](studio/hydro-tank.webp)
