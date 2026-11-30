# The ship behind the portal

Date: 2026-11-30. Written in unquillo.ar's repository before the split, so its paths are the old ones: `world/ship.json` is now `data/ship.json`, `src/world/ship.ts` is `src/ship/ship.ts`, `public/world/ship/` is `public/ship/`. Spec now: `docs/spec/SHIP_SPEC_v0.1.md`.

## What changed

- **The portal opens.** Walking into it, the portal button or a click on it (after the map
  glides there) crosses to the ship with a swirl over the screen (`src/ui/Warp.tsx`). The
  "still shut" message is gone.
- **The cabin** (`world/ship.json`, `src/world/ship.ts`, `src/scene/ship/`): a 5.2 m room of
  boxes in one draw call plus an ink hull, with marcos's layout: desk, screens, big window,
  bedside table and bed at the front; shelves with procedural books on the right; second window,
  kitchen and a round table at the back; the portal home on the left. Six cabin lights in
  flat toon bands, neon that flickers softly.
- **marcos's Gemini pictures** (`scripts/ship/cut_assets.py` cuts them into
  `public/world/ship/`): wall, ceiling, floor and metal tiles; drawer, bedside, kitchen and bed
  fronts; the window frame (stretched so its glass fits the hole); the portal swirl; the chair
  seen from behind.
- **Through the windows**: the island floating in front, and origen's stars and bodies at
  their real directions round the cabin, always as space, on violet with faint nebulae
  (`Sky.tsx`, `Bodies.tsx`).
- **Looking round** (`ShipRig.tsx`): drag turns the head, arrows a quarter turn, wheel and
  pinch zoom, right button / two fingers / Shift + arrows turn the ship; "Rumbo inicial" and
  the home button bring it back.
- **Lo-fi look** (`LofiPass.tsx`, marcos: "lofi, no pixel art"): only inside the ship.
- `?nave` opens the page inside the ship.

## Second pass (marcos, 2026-11-30, after trying it live)

- Taller windows (front 0.85–2.95 m, back 1.25–2.95 m) with his new, thinner frame, keyed
  off white; the ceiling raised to 3.2 m (lights and strips with it).
- His pieces sheet cut into pictures standing in the room: the two monitors, keyboard and
  mouse, mug and tablet on the desk, the lamp on the bedside table, the plant on the shelf
  cabinet, a control panel by the portal and two neon tubes hanging in the right corners. The
  box monitors, lamp, plant and panel are gone.
- The chair stands right in front of the computer and, seen from the eye, ends below the
  screens (a unit test checks it).
- A drag that starts on a window turns the ship ("que se gire el espacio si arrastro desde
  las ventanas"); the cursor is an open hand over them (`windowUnder` in `src/world/ship.ts`).

## Third pass (marcos, 2026-11-30)

- The bookshelf is his picture (`biblioteca.jpg`): the shelf hangs flat on the right wall
  (`shelf.webp`), the cupboard under it wears its doors (stretched to the floor, the picture
  stopped short). The box shelves, books and rocket are gone (`shelfBooks` stays, tested on
  its own).
- Props may face a wall or the desk (`facing`): the monitors face the room straight, lower and
  smaller; the switch panel lies flat on the left wall; the keyboard faces the room.
- The chair stands further back (z -1.2) so the desk shows; the lamp alone in the middle of the
  bedside table; the plant right of the monitors; mug and tablet on the dining table.
- The dining table moved into the back-right corner with one stool on each open side and room
  to walk to both; the cupboard was shortened to leave the way. One neon tube hangs over the
  table; the one beside the desk is gone.
- The ship turns about its up and tilts its nose at most `ship_tilt_rad` (0.45), never rolling,
  so the island stays upright.
- Clean glass (only a faint sheen at the edges), the lo-fi pass at full resolution, no clouds
  and no portal beam while inside (the beam crossed the windows like a streak).

## Fourth pass (marcos, 2026-11-30)

- His second pieces sheet (`piezas-2.jpg`, on dark violet, keyed by the background's colour):
  monitors seen straight on, an office chair from behind (further back, so the whole desk and
  the mouse show), thermos, mate and yerba tin on the left of the desk, the ficus on the floor
  in the corner right of the desk, the tap at the sink and the kettle on the hob. The small
  plant went left of the monitors; mug and tablet, and the two boxes on the counter, are gone.
- The switch panel's picture is mirrored to face the other way.
- Along the kitchen wall, in a line: a stool in the corner, the table, the other stool, then
  the counter; the tube hangs over the table.
- The bookshelf and its cupboard are centred on the right wall with equal room each side.
- From inside the ship the island's weather (clouds, rain, fog, lightning) is hidden
  (`HideInShip.tsx`); only the stars show. The glow is gathered only from the cabin, so stars
  and planets stay crisp points; the glass keeps only a trace of sheen at its edges.

## Fifth pass (marcos, 2026-11-30)

- His flat switch panel (`interruptor.png`) is weathered in code (`weathered` in the cutter:
  duller colours pulled to violet, a light from the top left, grime, specks, darker edges).
- The sink and hob holes came forward on the counter; the tap (smaller, centred on the sink),
  the kettle and the plant (moved beside the sink) stand forward so they no longer cross the
  window's neon strip.
- Thermos, yerba tin and mate further onto the desk; the keyboard mirrored, smaller and
  nearer; the monitors a little bigger. The tube over the dining table is gone.

## Sixth pass (marcos, 2026-11-30)

- The tap stands on the solid counter behind the sink, a little smaller, clear of the neon.
- The yerba tin moved to the left end of the cupboard under the bookshelf; the mate a bit left.
- Monitors and keyboard sit a little lower so they rest on the desk; the keyboard's mirror was
  undone (the mouse is on the right again) and the switch panel is mirrored instead.
- The box over the kitchen counter is gone.
- At the first heading the island sits higher in the big window: the ship floats lower
  (`height_m` -115) and the head starts level (`start_pitch_rad` 0.02).

## Tests

- `npm test`: 503 pass after the third pass (new `src/world/ship.test.ts`, store crossing tests, `ship.json` against
  its schema). `tsc`, ESLint and Prettier clean.
- New `e2e/ship.spec.ts` (5 tests, one drags from the window); `e2e/game.spec.ts` now goes through the portal and back.
  `ship`, `game` and `languages` specs: 14 pass.

## Try it

```
git fetch ../nave.bundle nave:nave && git checkout nave
npm install
npm run dev
```

Then open http://localhost:5173/?nave (or press the portal button).

## Later

- The computer: a click on the screens opens the projects full screen.
