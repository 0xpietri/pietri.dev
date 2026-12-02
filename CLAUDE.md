# Rules for AI agents working in this repository

## Source of truth
- This repository is pietri.dev: marcos's ship, a lo-fi cabin floating in space by the island of Unquillo, and later the screen with his projects and their cards. It was split from the island (unquillo.ar, its own repository) on 2026-11-30.
- Specification: `docs/spec/SHIP_SPEC_v0.1.md`. Read it fully before any change.
- Studio asset style & pipeline: `docs/spec/ASSET_STYLE.md`. Read this before creating or updating any `studio/` texture, shader, or 3D asset (palette, ink strokes, FLUX.1 Kontext, Blender, and Godot `.import` specs).
- Implement **only the step you were asked for**. Each step ends with tests, a short report in `docs/reports/` and a stop.
- If the spec is ambiguous or contradicts itself, stop on that point, explain it, and propose options. Do not silently fill architectural gaps.

## Language
- Code, comments, commit messages and docs: **English**.
- The owner (marcos) talks in Spanish (rioplatense); user-facing chat is Spanish. The site is Spanish by default with English.

## Boundaries
- The sky is origen's: its data, how the Sun, the Moon, the planets and the stars are drawn, and their tests live in the shared package `@origen/sky` (`../origen/packages/sky`). Fix the sky there, never here.
- Small pieces shared with unquillo.ar (the portal's swirl and fade, the language helpers, the settings and zoom controls, styles) may be copied between the two sites (marcos, 2026-11-30). Anything bigger that both need goes to a shared package after asking him.
- The island through the window is a still picture rendered by unquillo.ar (`scripts/island-picture.mjs` there); nothing here reads the island's code or data.
- Nothing here talks to the agents' office (`0xpietri/agents`) or holds its keys. This repository may be served to the internet; the office never is.
- Agents open PRs; they never merge. Deploys on factory and DNS only when marcos says.

## Branches and pull requests (marcos, 2026-12-01)
- `main` is protected: no direct pushes, no force pushes, no deleting it. Every change goes through a pull request from its own branch and merges only when CI (`check`) is green. History stays linear (squash or rebase).
- One branch per change, named for it (`feat/projects-screen`, `fix/window-glare`, `docs/...`). Small PRs, filled in from the template, merged by marcos. The branch is deleted on merge.
- Commit messages in English, in the imperative, saying what changes for a visitor.

## Engineering
- Stack (marcos, 2026-11-15, kept for the ship): Three.js + React Three Fiber + Drei + Zustand, TypeScript, Vite. Do not add a framework or engine without him.
- Every behaviour change comes with tests.
- Secrets only in `.env` / environment; commit `.env.example` with placeholders only.
