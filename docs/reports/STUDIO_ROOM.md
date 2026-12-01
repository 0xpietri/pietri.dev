# The studio, step 1: the room in Godot

Date: 2026-12-01. Spec: `docs/spec/SHIP_SPEC_v0.1.md` §2.

## What changed

- **`studio/`**, a Godot 4.5 project (Forward+): the cabin's shell only, at the web's size.
- **The two windows** rebuilt as bays whose glass leans in 20° at the top, from the ceiling at
  the wall's line down and out to the sill; the wall under it stands outside, so the floor
  gains about 0.8 m under each window. Much wider than the web's: front 4.9 m wide from 0.85 m (the web's hole was 4.3 x 2.1 m), back 4.6 m wide
  from 1.2 m (web 3.7 x 1.7 m). Width, sill and tilt are on the `Room` node and rebuild it in
  the editor.
- **The web's pictures** on walls, floor and ceiling (tiled at 1.6, 1.7 and 2.6 m), the painted
  window frame over each slanted panel, the swirl in the portal.
- **Real lights** (`lights/neon_bar.gd`, `lights/light_rig.gd`): the two ceiling tubes and the two
  wall bars under the windows glow and light the room with soft shadows; the portal and space
  keep their web lights. Sliders per group and a master, in the inspector and on an in-game
  panel (Tab). The bedside lamp, the screens' light and the kitchen's are gone with the
  furniture.
- **Studio bits**: free camera with saved shots (Ctrl+1..9), the web's lo-fi finish as a
  slider, global illumination (SDFGI), glow, and Movie Maker set up for 4K takes.
- Stand-in starry sky through the windows (origen's real sky comes later).

## Tests

`studio/tests/run_tests.gd` (54 checks, headless): the room's size and portal match
`data/ship.json`; both windows are wider and bigger than the web's and lean in at the top, the floor runs out under them; the walls'
area adds up (no gaps in the shell); only the ceiling tubes, wall bars, portal and two equal space lights
exist, no sun; the frames are solid modelled geometry; sliders scale every light and master 0 turns all off; wall bars are pink, sit under their sills
on the bays' low walls and shine into the room. CI runs them in a `studio` job.

## Try it

```
godot --path studio --editor
godot --headless --path studio --script res://tests/run_tests.gd
```

## Open points

- The first try leaned the glass out at the top; marcos turned it round (2026-12-01).
- The web site is untouched; distilling it from the studio is a later step.

## Third pass (marcos, 2026-12-01)

- The window frames are modelled (`Room._frame`): the glass's rounded outline swept along a
  profile (outer side, chamfer, face, step, reveal), in metal. The stretched picture's jagged,
  white-fringed edge is gone, and the frame stays sharp at any resolution.
- The light from space is two faint, soft lights, one behind each window, the same strength.
  No sun.
- Asked whether AI image-to-3D could make the frame in pieces: hard-surface parts with clean
  edges are better modelled (here or in Blender); local AI fits textures, decals and organic
  props.

## Fourth pass (marcos, 2026-12-01, after merging the first PR)

- The room is a plain rectangle: 4.9 m wide (the big window's width), the windows span the
  whole width, so the side walls have no steps. Floor 4.9 x 6.79 m (33.3 m²).
- The ceiling tubes sit in a dark metal casing with relief (`NeonBar.housing`).
- marcos's new Gemini pictures for walls, ceiling and floor (prompts in the thread): even, dark,
  hand-drawn seams, no pixel art, no grilles. They go through `look/surface.gdshader`: a tint
  per surface (walls brought down to the ceiling's tone, the floor darker than painted, marcos:
  "tender a lo oscuro") and random grime in world space, so it never repeats with the tiles.
  The tints and the grime are on the `Room` node.
- The tubes cast a paler lilac light (the cyan tube still glows cyan), the violet ambient is
  stronger and the picture a little more saturated, so the dark violet reads as violet.

## Fifth pass (marcos, 2026-12-01)

- The light from space comes through both windows the same and very faint: two shadowless
  lights just inside the glass (they sat outside before, and their light slipped in under the
  floor where the bays meet it).
- Every joint between wall and ceiling panels has an ink stroke drawn over it
  (`look/ink.gdshaderinc`, used by `look/surface.gdshader`): straight, as marcos asked, but
  swelling, thinning and fading along its length like a pen, with a faint lighter edge on one
  side and a little more grime near it. Its width is `Room.ink_width`.
- The casings of the ceiling tubes have every edge drawn in ink the same way
  (`look/inked_box.gdshader`).
- The floor is laid by `look/planks.gdshader` from the three boards marcos painted with Gemini
  (`textures/planks.webp`, side by side), each plank one of the three, sometimes turned end for
  end, a little lighter or darker (laid again in the sixth pass).

## Sixth pass (marcos, 2026-12-01)

- Walls and ceiling wear one picture, the ceiling's (marcos), at the same 2.4 m tile, so their
  joints meet at the corners and the two no longer differ in tone.
- Every corner of the room (walls with the ceiling, the floor and each other, the sill lines)
  has a hand-drawn ink stroke over it: a thin strip on each face whose width swells and
  thins like a pen (`Room.corner_ink`, `Room.corner_lines()`).
- The floor is laid like a fitter would: 25 planks across (19.6 cm, none cut at the side walls),
  1.2 m long, ends staggered by the golden ratio from one column to the next, and no piece
  shorter than 30 cm against a wall. The boards are marcos's three, cleaned of their outline
  (whose rounded corners showed white dots) and their grain; the gaps are drawn in black ink,
  a little uneven.
- The light that seemed to come through the window and under the floor in the editor is the
  editor's preview sun, which Godot adds to scenes with no sun of their own; the running studio
  (F5) has none.

## Seventh pass (marcos, 2026-12-01)

- The window frames have every crease of their profile drawn in ink, like the rest
  (`look/inked_frame.gdshader`; the mesh carries each point's distance to its band's two
  creases in UV2). Width `Room.frame_ink`.
- The portal's frame has every edge drawn in ink, like the ceiling tubes' casings
  (`look/inked_box.gdshader`).

## Eighth pass (marcos, 2026-12-01)

- The portal's frame is plain paint with a soft mottling: the metal picture's grey streaks read
  as grain on its bars.
- Walls and ceiling share one picture and one tint, yet the ceiling looked darker at the corner:
  the tubes hang against it and light it only at a graze, while they light the walls head on
  (in a render the ceiling got about half the walls' light). The ceiling now gives back a little
  light of its own (`Room.ceiling_fill`, a share of its colour), so the two read alike.

## Pictures

Rendered on a machine without a GPU (Vulkan on the CPU), 1280x720, with `tools/capture.gd`:
`studio/front.webp`, `front-wide.webp`, `back.webp`, `left.webp` next to this report.

![front](studio/front.webp)
![front, wide](studio/front-wide.webp)
![back](studio/back.webp)
![the front window from the side](studio/left.webp)
![the frame up close](studio/frame-detail.webp)
![the ceiling tubes in their casings](studio/ceiling.webp)
![the floor](studio/floor.webp)
![the portal](studio/portal.webp)

## Plan

Floor 5.2 x 5.2 m plus 0.86 m under the big window (4.9 m wide) and 0.73 m under the back one
(4.6 m wide): 34.6 m². Height 3.2 m. Portal 1.3 x 2.25 m on the left wall, 2.95 m from the
front wall's line.

![plan](studio/plan.png)
