# pietri.dev starts: the ship on its own (2026-11-30)

marcos split the project: the island is unquillo.ar, and this repository holds the ship.

- **From unquillo.ar's `nave` branch**: the cabin (`src/scene/ship/`), its pure logic and tests
  (`src/ship/ship.ts`), its data (`data/ship.json` and its schema), marcos's pictures
  (`public/ship/`), their cutting script, the e2e tests and the report `SHIP_CABIN.md`.
- **The sky** comes from `@origen/sky` (`../origen/packages/sky`): space with nebulae, origen's
  stars and the bodies hung round the cabin (`src/scene/SpaceSky.tsx` aims it through the ship's
  camera). In `npm run dev`, `server/skyDev.ts` copies origen's sky and stars for the browser.
- **The island** in the big window is a still picture (`public/island/island.webp`), rendered
  by unquillo.ar from the ship's eye and standing where the island is (`IslandPicture.tsx`).
- **The portal** leaves for unquillo.ar with `?desde=nave`. Arriving with `?desde=isla`, the
  ship opens under the swirl (`src/portalLink.ts`, `src/ui/Warp.tsx`).
- **Copied small pieces** (marcos allowed it): the language helpers, the settings panel and
  sliders, the zoom controls, the body card, the portal swirl shader and the styles.
- New: `data/site.json` and its schema, plus a test that the island's picture was taken from
  the ship's own eye.

Tests: `npm run check` passes (41 unit tests). `npm run test:e2e` passes 6 of 6: it opens
inside, arrives from the island, turns the head and the ship, zooms, and goes back to the
island.

Try it:

```
npm install
npm run dev          # http://localhost:5174
```
