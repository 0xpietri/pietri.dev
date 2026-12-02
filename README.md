# pietri.dev

marcos's ship: a lo-fi cabin floating in space by the island of Unquillo, with the real sky
out of its windows. Later, the screen with his projects.

- Spec: [`docs/spec/SHIP_SPEC_v0.1.md`](docs/spec/SHIP_SPEC_v0.1.md)
- Studio asset style & pipeline: [`docs/spec/ASSET_STYLE.md`](docs/spec/ASSET_STYLE.md)
- Rules for AI agents working here: [`CLAUDE.md`](CLAUDE.md)

## Run it

Needs Node 22, and the origen repository next to this one (`../origen`): the sky is drawn by
its shared package `@origen/sky` (`../origen/packages/sky`).

```
npm install
npm run dev          # http://localhost:5174
```

While `npm run dev` runs, the dev server reads origen's sky over Unquillo every 15 minutes
(`ORIGEN_URL` for a local origen) and serves it at `/sky/sky.json` and `/sky/stars.json`; the
browser never calls origen. `SKY_TICK=off` turns it off.

The portal goes to the island at https://unquillo.ar/. To try both sites locally, run
unquillo.ar too (`npm run dev` there, port 5173) and put `VITE_PORTAL_URL=http://localhost:5173/`
in `.env` here and `VITE_PORTAL_URL=http://localhost:5174/` in unquillo.ar's `.env`.

In the ship: drag to look round, arrows a quarter turn, wheel or pinch to zoom out of the window;
a drag that starts on a window, the right button, two fingers or Shift + arrows turn the whole
ship. "Rumbo inicial" brings it back to the island.

## Checks

```
npm run check        # lint, types and unit tests
npm run test:e2e     # browser tests (builds first)
```

## The island in the window

The island is a still picture (`public/island/island.webp`) rendered by unquillo.ar from the
ship's eye. To render it again after the island changes, in unquillo.ar:

```
npm run build && npx vite preview --port 4173
node scripts/island-picture.mjs --out ../pietri.dev/public/island/island.webp
```

The eye, target and field of view are `data/site.json` `island`; a test checks the eye is the
ship's own.
