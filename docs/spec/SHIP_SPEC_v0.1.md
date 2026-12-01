# pietri.dev: the ship, specification v0.1

Status: moved from unquillo.ar's stage 1 spec (§7.3) on 2026-11-30, when
marcos split the project: the island is unquillo.ar, the ship and the projects
are pietri.dev. Owner: marcos.

## 1. The ship

Asked by marcos on 2026-11-30 after a lo-fi reference picture (a violet cabin
with a big window on space). Everything about it is data in `data/ship.json`;
the site round it (where it is, what sky it reads, where its portal goes, the
island's picture) is `data/site.json`.

- **Crossing**: the portal joins two sites. The screen closes in a swirl of
  the portal's colours and the page leaves for the island at unquillo.ar
  (`site.portal.leads_to`, `VITE_PORTAL_URL` for a local copy) with
  `?desde=nave`; arriving from the island with `?desde=isla`, the ship opens
  under the same swirl. Instant with reduced motion.
- **The cabin** floats near the island, on the far side from its front
  (`place`), so the first view sees the island through the big window. The
  room is boxes in code (one draw call and an ink hull) wearing marcos's Gemini
  pictures: tiled wall, ceiling, floor and metal, painted furniture fronts, the
  window frame, the portal's swirl, and loose pieces standing as flat pictures
  turned to the middle or flat to a wall (the chair in front of the computer,
  the two monitors, keyboard, mate, thermos and yerba tin, a plant, a ficus in
  the corner, the lamp, a wall switch panel, the tap and kettle, and the bookshelf picture centred on the right wall). The ceiling is 3.2 m so the windows can be tall, with a
  thin frame. Layout (marcos): front,
  the desk with two screens, the big window, the bedside table and the bed;
  right, the shelves; back, the second window, the kitchen and a small round
  table; left, the portal home beside the bed. Neon tubes flicker softly. No
  robot, no sound, and the computer does nothing yet (the projects come later).
- **Windows** are clean glass. **The island** in the big window is a still
  picture, rendered by unquillo.ar from the ship's own eye
  (`scripts/island-picture.mjs` there) and standing where the island is; the
  ship only turns round its eye, so it lines up from every heading. They show the real sky (drawn by the shared package `@origen/sky`, the same
  as over the island): origen's stars and bodies at their real
  directions round the cabin, always as space (stars by day too), on deep violet
  with faint nebulae. Each wall faces a real compass point.
- **Looking**: the camera stands in the middle. One finger or the mouse turns
  the head, the arrows a quarter to the next wall; wheel or pinch zooms out of
  the window; a drag that starts on a window, the right button, two fingers or
  Shift and the arrows turn the whole ship (about its up, and a limited tilt of
  the nose: it never rolls, so the island stays upright), so space slides past the windows. "Rumbo inicial" brings it back.
- **The look** (marcos: "lofi, no pixel art"): inside only, the scene is drawn a
  little under the screen's resolution with a glow round bright things, the
  blacks lifted towards violet, a gentle pull to the reference's palette, thin
  ink on silhouettes, a vignette and film grain.
- **Back**: the portal on the left wall, or the "Volver a la isla" button.
- **Sky data**: the browser never calls origen. While `npm run dev` runs the
  dev server copies origen's sky and stars (`server/skyDev.ts`); where the
  deployed site gets them is decided with the deploy.
- **Later** (marcos): the computer's screen with his projects and their cards.


## 2. The studio (Godot)

Asked by marcos on 2026-12-01: the ship becomes his local studio as well as the portfolio's
room. The master version of the cabin is a Godot 4 project in `studio/` (Forward+), where the
lights are real and dimmable, the camera goes anywhere and takes are recorded in 4K with
Godot's Movie Maker. The web cabin is going to be distilled from it (exported `.glb` with baked
light, lower resolution); until that step the two live side by side and the studio does not
change the site. three.js may be replaced if something fits the distilled web better (marcos).

- **The room** is a plain rectangle so furniture fits (marcos, 2026-12-01): the web's height
  (3.2 m) and length where the glass meets the ceiling (5.2 m), 4.9 m wide, with the windows
  spanning the whole width; the floor is 6.79 m long as the windows lean. Coordinates as in
  `data/ship.json`, checked by the studio's tests.
- **Windows** (marcos: "con una inclinacion como la de la foto y ... bien amplia"): each is a
  bay as wide as most of its wall. The glass leans into the room at the top (20° by default):
  from the ceiling at the wall's line down and out to the sill. The wall under the sill stands
  that far outside, so the floor runs out under the window (marcos, after the first try: "la
  pared de abajo ... del lado de afuera asi ganamos espacio"); two cheeks close the sides.
  The frame is modelled, not a picture (marcos: the stretched picture showed jagged edges, and
  the studio records in 4K): a lilac-grey metal ring with rounded corners, a chamfered face and
  a step down to the glass. Front sill 0.85 m, back 1.2 m.
- **Wall bars** are pink, like the web's; the ceiling tubes cyan, each in a dark metal casing
  with relief (a rim past the glowing face and a wider flange against the ceiling).
- **Surfaces** (marcos): darker, even panels painted with Gemini, no pixel-art look and no
  streaks; random grime added by code, dirtier near the joints, and a straight ink stroke drawn
  over every joint, swelling and fading like a pen. Walls and ceiling wear one picture. Every
  corner of the room has an ink stroke too. The web's grilles on the walls go. The floor is laid
  like a fitter would, plank by plank from three boards he painted, intercalated: 25 across,
  1.2 m long, staggered ends, no piece under 30 cm at a wall, black ink in the gaps. The
  ceiling tubes' casings have their edges drawn in ink too.
- **Lights**: neon tubes that are real lights (a glowing bar and a row of soft-shadowed omni
  lights), in groups with sliders: the two ceiling tubes, the two bars under the windows, the
  portal's glow and a faint light from space, the same through both windows, plus a master.
  No sun for now (marcos); near Earth it would be a hard parallel beam, with a soft bluish
  earthshine as fill. No bedside
  lamp and no kitchen lights until their furniture exists.
- **Pictures**: the web's wall, floor, ceiling, metal, window frame and swirl, copied into
  `studio/textures/`, tiled at the web's sizes.
- **Space** through the windows is a stand-in shader until origen's sky comes to the studio.
- **Later** (marcos): 3D assets made one by one with his local AI tools in the reference's
  style, an avatar with his face driven by his phone or webcam (MediaPipe), cameras that move
  in to the computer screen, streaming.
