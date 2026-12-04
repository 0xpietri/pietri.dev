# The studio, step 11: BlenderKit plants on the kitchen's top shelf and an olive tree by the fridge

Date: 2026-12-04. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2, `docs/spec/ASSET_STYLE.md`.

marcos picked four free BlenderKit models: three for the kitchen's top shelf, "intercalados",
and a tree "pegado a la pared que está cerca de la heladera en frente de la pecera".

## Licence and where the files live

All four are free assets under BlenderKit's **Royalty Free** licence: fine to use inside the
studio, the site and videos, but not to hand out in a directly extractable form. This repository
is public, so the processed `.glb` files are **git-ignored** (`studio/assets/blenderkit/`, see its
`README.md`) and rebuilt locally by `scripts/studio/build_blenderkit_plants.py`. Free assets
download from the BlenderKit API without the Blender add-on or an API key.

## What changed

- **Build script (`scripts/studio/build_blenderkit_plants.py`)**: downloads each asset into
  `/mnt/ai-models/outputs/raw/blenderkit/`, keeps the meshes it needs, rebuilds every material as a
  plain glTF one (colour texture with the opacity map packed into alpha, or a flat colour; one UV
  layer), crops, thins loose parts (leaf cards, florets) and decimates, scales to real size and
  exports `hydrangea`, `hanging_ivy`, `climbing_roses` and `olive_tree` `.glb`.
  BlenderKit's "gltf_godot" bakes of the hydrangea and the olive are broken (near-black), so those
  two are built from their `.blend` (appended with autoexec off).
  | Plant | Source faces | Built | Size |
  | --- | --- | --- | --- |
  | Hydrangea (light yellow) | 2.16 M | 95 k | 0.41 × 0.54 × 0.27 m |
  | Hanging ivy (top 0.8 m of the cascade, 0.9 m wide slice) | 0.73 M | 27 k | 0.31 × 0.29 m, 0.29 m drape |
  | Climbing roses, yellow (top 0.75 m, 0.9 m slice) | 1.90 M | 33 k | 0.36 × 0.31 m, 0.30 m drape |
  | Olive tree in pot | 57 k | 57 k | 2.18 m tall |
- **Shader (`studio/look/blenderkit_foliage.gdshader`)**: the polyhaven foliage recipe with an
  alpha cut-out: the plant's own colours, slightly desaturated and tinted toward the cabin, calm
  brushwork from `desk_paint.webp`, height-weighted sway (hanging plants sway at the tips),
  grow-light backlight and soft plum rim ink. The pot is repainted `#3b3550` with stronger ink.
- **Scene (`studio/furniture/greenery.gd`, `Furniture/Greenery` in `main.tscn`)**:
  - nine shelf plants, hydrangea / ivy / roses repeating along x ∈ [−2.55, 2.68] with small
    random turns and sizes. Hydrangeas stand on the front half of the trough deck (y = 2.69; the
    back wall leans in over its back half); the ivy and the roses hang from the shelf's front edge
    and stop above the pink wall bar (y ≈ 2.49);
  - the olive tree on the floor against the −X wall at (−2.45, 0, 2.70), level with the pecera
    (Hydroponics, z = 2.696, on the +X wall) and turned to face it, 0.75 m in front of the fridge
    doors and well clear of the cabin door.
  Inspector settings: shelf on/off, count, range, hydrangea size, crown height; tree on/off,
  position, turn, pot colour; leaf tint, saturation and sway. Without the local models the node
  stays empty (CI, fresh clones).
- New capture shots `plants-shelf`, `plants-shelf-detail`, `olive-tree` in `studio/tools/capture.gd`.

## Tests

`godot --headless --path studio --script res://tests/run_tests.gd` → **533 passed, 0 failed** with
the models built; **478 passed, 0 failed** without them (CI: only the empty node is checked).
New checks: nine plants interleaved 3+3+3 with no two neighbours alike, all inside the shelf's
length and under the soffit, bushes on the deck and in front of the leaning back wall (per vertex),
hanging plants from the front edge and above the pink bar, the lo-fi foliage shader on every
plant; the tree on the floor against the −X wall, level with and facing the pecera, under the
kitchen's top bay, leaving the fridge door room and clear of the cabin door.

## Pictures

GPU captures (RTX 3080, Forward+): `docs/reports/studio/plants-shelf.webp`,
`plants-shelf-detail.webp`, `olive-tree.webp`.

## Follow-up (same day): the plants as they come

marcos: "no quiero que tengan efecto lofi, ponelas así como están". `Greenery.lofi_look` is now
off by default: every plant wears its own BlenderKit material, only made double-sided with a
crisp alpha-scissor leaf cut-out (the hydrangea's leaves get back the ×2 brightness of their
source scene). The olive's pot keeps its stone grey (`#8e8a87`, the terrazzo was procedural).
The painted shader stays available behind the toggle. The studio-wide screen pass
(`Look/Lofi`, the "Lo-fi" slider) still applies to the whole picture, plants included.
Tests: 533 passed, 0 failed. Pictures re-captured.

## Follow-up 2: no lo-fi screen pass by default

marcos: "no quiero shader lofi", "le voy a cambiar el estilo a la nave". The screen-wide
`Look/Lofi` pass now starts at `amount = 0.0` (clean picture) in `studio/main.tscn`; the
panel's "Look lofi" slider can still raise it. New check: the pass starts off.
Tests: 534 passed, 0 failed. Picture: see follow-up 3.

## Follow-up 3: a thick green wall over the whole top shelf, and the tree by the door

marcos, after looking up at the shelf: "quiero que se vea un muro verde de plantas tupidas hasta
arriba y que caigan para abajo un poco", the L over the pecera filled too, "no que floten";
earth in the pot, and the tree "mas cerca de la puerta asi alguien se puede parar comodo en
frente de la heladera".

- New model `ivy_wall` (a 1.4 m slice of the ivy panel's upright lower bush, 25–55 k faces,
  0.45 × 0.37 m): two staggered layers of it stand against the backing of both runs, leaning
  20° with the kitchen's back wall, from the deck (2.69) up into the canopy (~3.05). They cast
  no shadows (they sit in the canopy's shade).
- `Greenery.runs()` describes the two runs of the top shelf: the kitchen (x −2.84..2.84, front
  face z = 3.508) and the pecera's L (Hydroponics, z 1.68..3.36, front face x = 2.56). In front
  of the wall, hydrangea / hanging ivy / climbing roses take turns every ~0.31 m. The hanging
  ones now grow out of the trough, behind the front face, and spill over it: down to ~2.48 m
  in the kitchen (above the pink bar), to ~2.45 m on the L (bigger, nothing right below).
- Hydrangea thinned a bit more (69 k faces).
- Olive tree moved to (−2.45, 0, 1.95): 1.3 m free in front of the fridge, clear of the door,
  still across from the pecera. Its soil is darkened to look like damp earth.
- New capture shots `plants-below`, `plants-below-l` (looking up from the bar, like marcos).

Tests: 814 passed, 0 failed (new checks per run: species take turns, the leaf wall runs the whole
shelf from deck to soffit in two layers, hanging plants grow out of the trough and spill only a
little, nothing goes through the leaning back wall; tree between door and fridge with ≥ 1 m to
stand, dark earth in the pot). Pictures: `docs/reports/studio/plants-below.webp`,
`plants-below-l.webp`, `kitchen-wide-plants.webp`, `hydro-wide-plants.webp`, `olive-tree.webp`.

## Follow-up 4: room under the light, a looser mix

marcos: "que no lleguen hasta tocar la luz de arriba por que seria medio anti natural pero si que
caigan para abajo algunas plantas. trata de combinar las plantas para que se vea real y lindo".

- The leaf wall now grows to uneven heights between ~2.88 and 2.96 m (`Greenery.wall_height`,
  0.50–0.64 of the model), leaving a clear gap under the canopy's grow light (soffit 3.015).
- The front row no longer repeats a fixed hydrangea / ivy / roses cycle: it never repeats a
  plant twice in a row, usually picks the one that has waited longest and sometimes the other.
- Hanging plants spill by different amounts (0.62–1.0 of their size): some fall further, some
  barely peek over the edge.

Tests: 813 passed, 0 failed (wall and all plants stop at ≤ 2.97 m). Pictures updated.

## Follow-up 5: trial piece of a planter look (marcos's reference picture)

marcos didn't like the ivy wall and sent a reference (a hydroponic wall of broad-leaf pothos,
coleus and philodendron in planters, a few long trailing vines): "como podriamos generar algo
parecido a esto sin que se vea mal de abajo? ... hace un pedazo solamente a ver como queda".

- New free BlenderKit models (Royalty Free, local only like the rest): `pothos_bush` (Pothos
  Houseplant, Ken Xie, `05eab442-…`, without its terracotta pot, 52 k faces), `golden_pothos`
  (Golden pothos house plant, Sharif Miah, `0e2784bc-…`, without bowl/stand/compost, 13 k) and
  `trailing_vine` (Hanging Plant, Davide Tirindelli, `d487f617-…`, from its `.blend` because the
  bakes are black, only the vines below the basket rim, 0.62 m, 7 k). No free coleus exists, so
  one pothos mound in four is tinted burgundy as the accent.
- Build script: per-mesh single UV layer before joining (particle-built plants lost their leaf
  UVs), alpha linked whenever a colour texture has a real cut-out, `keep_meshes` /
  `drop_materials` to leave pots and stands out.
- `Greenery.style = "planter"` (default now; `"wall"` keeps the previous look): only the trial
  piece, the corner (kitchen x 1.0–2.84, L z 2.45–3.36). A soil bed with moss patches on the
  deck, a planter board (`#585c82`) rising 6 cm above the deck at the front edge to hide the
  bases from below, two rows of pothos mounds (wide and low, all tops ≤ 2.97 m, clear of the
  light), and long vines only at the piece's ends and at the corner.
- New capture shots `planter-below`, `planter-front`.

Tests: 583 passed, 0 failed (planter checks: bed and board on both runs, plants inside the piece,
on the soil and under the light, vines falling long from the planter, a few burgundy accents).
