/**
 * pietri.dev's ship (marcos, 2026-11-30): a small cabin floating near the island, with
 * a big window towards it, another one at the back and the portal home on the left wall. Pure
 * data and functions, so the layout and the looking round are tested without a browser;
 * `scene/ship/` draws and drives them.
 */
import { Euler, Quaternion, Vector3 } from 'three';
import { rngFor } from './rng';
import type { ShipBlock, ShipData, ShipHole, ShipWall } from './types';

export type V3 = [number, number, number];

/** A box by two opposite corners, room metres. */
export interface Box {
  from: V3;
  to: V3;
}

/** The yaw (about the vertical, radians) that turns the room's front (-z) to a compass point. */
export function frontYaw(front: ShipData['place']['front']): number {
  // Turning by θ sends (0, 0, -1) to (-sin θ, 0, -cos θ); north is -z and east +x.
  return { N: 0, E: -Math.PI / 2, S: Math.PI, W: Math.PI / 2 }[front];
}

/**
 * Where the cabin floats: on the far side of the island from its front, so the first view looks
 * at the island through the big window (marcos, 2026-11-30: "que en esa ventana se vea la isla").
 */
export function shipPlace(ship: ShipData, islandR: number): { at: V3; yaw: number } {
  const yaw = frontYaw(ship.place.front);
  const d = ship.place.distance_r * islandR;
  // The front points from the cabin to the island; the cabin stands the other way.
  return { at: [Math.sin(yaw) * d, ship.place.height_m, Math.cos(yaw) * d], yaw };
}

/** A wall's span along it and its two faces (the inside one first), room metres. */
function wallFrame(ship: ShipData, wall: ShipWall) {
  const [w, , l] = ship.room.size_m;
  const t = ship.room.wall_m;
  switch (wall) {
    case 'front':
      return { axis: 0 as const, half: w / 2, depth: [-l / 2, -l / 2 - t] as [number, number] };
    case 'back':
      return { axis: 0 as const, half: w / 2, depth: [l / 2, l / 2 + t] as [number, number] };
    case 'left':
      return { axis: 2 as const, half: l / 2, depth: [-w / 2, -w / 2 - t] as [number, number] };
    case 'right':
      return { axis: 2 as const, half: l / 2, depth: [w / 2, w / 2 + t] as [number, number] };
  }
}

/** A box on a wall from spans along it, up it and across its thickness. */
function onWall(
  axis: 0 | 2,
  along: [number, number],
  y: [number, number],
  depth: [number, number],
): Box {
  const d0 = Math.min(depth[0], depth[1]);
  const d1 = Math.max(depth[0], depth[1]);
  return axis === 0
    ? { from: [along[0], y[0], d0], to: [along[1], y[1], d1] }
    : { from: [d0, y[0], along[0]], to: [d1, y[1], along[1]] };
}

/**
 * The walls as boxes, leaving the holes open: each wall is cut into a grid by its holes' edges
 * and every cell outside a hole is one box. Corners are closed by the front and back walls
 * running the full width plus the thickness.
 */
export function wallBoxes(ship: ShipData): Box[] {
  const [, h] = ship.room.size_m;
  const t = ship.room.wall_m;
  const out: Box[] = [];
  for (const wall of ['front', 'back', 'left', 'right'] as const) {
    const f = wallFrame(ship, wall);
    const reach = f.axis === 0 ? f.half + t : f.half;
    const holes = ship.room.holes.filter((x) => x.wall === wall);
    const us = [...new Set([-reach, reach, ...holes.flatMap((x) => x.along)])].sort(
      (a, b) => a - b,
    );
    const ys = [...new Set([0, h, ...holes.flatMap((x) => x.y)])].sort((a, b) => a - b);
    for (let j = 0; j < ys.length - 1; j++) {
      // Cells in a row merge while none of them is a hole.
      let start: number | null = null;
      for (let i = 0; i < us.length; i++) {
        const open =
          i < us.length - 1 &&
          holes.some(
            (x) =>
              us[i]! >= x.along[0] &&
              us[i + 1]! <= x.along[1] &&
              ys[j]! >= x.y[0] &&
              ys[j + 1]! <= x.y[1],
          );
        const solid = i < us.length - 1 && !open;
        if (solid && start === null) start = us[i]!;
        if (!solid && start !== null) {
          out.push(onWall(f.axis, [start, us[i]!], [ys[j]!, ys[j + 1]!], f.depth));
          start = null;
        }
      }
    }
  }
  return out;
}

/** The floor and the ceiling slabs, room metres. */
export function slabs(ship: ShipData): { floor: Box; ceiling: Box } {
  const [w, h, l] = ship.room.size_m;
  const t = ship.room.wall_m;
  return {
    floor: { from: [-w / 2 - t, -t, -l / 2 - t], to: [w / 2 + t, 0, l / 2 + t] },
    ceiling: { from: [-w / 2 - t, h, -l / 2 - t], to: [w / 2 + t, h + t, l / 2 + t] },
  };
}

/**
 * A hole's frame: four bars round it standing a little into the room (`frame_m`), like the thick
 * rounded frame of the reference's window.
 */
export function frameBoxes(ship: ShipData, hole: ShipHole): Box[] {
  const f = wallFrame(ship, hole.wall);
  const k = ship.room.frame_m;
  if (k <= 0) return [];
  const inside = f.depth[0];
  const into = inside - Math.sign(f.depth[1] - inside) * k;
  const depth: [number, number] = [into, f.depth[1]];
  const [a0, a1] = hole.along;
  const [y0, y1] = hole.y;
  const bars: Box[] = [
    onWall(f.axis, [a0 - k, a1 + k], [y1, y1 + k], depth),
    onWall(f.axis, [a0 - k, a0], [y0, y1], depth),
    onWall(f.axis, [a1, a1 + k], [y0, y1], depth),
  ];
  // A portal stands on the floor: no bottom bar.
  if (y0 > 0) bars.push(onWall(f.axis, [a0 - k, a1 + k], [y0 - k, y0], depth));
  return bars;
}

/** The middle of a hole on its wall's inside face, and the way into the room from it. */
export function holeCentre(ship: ShipData, hole: ShipHole): { at: V3; inward: V3 } {
  const f = wallFrame(ship, hole.wall);
  const u = (hole.along[0] + hole.along[1]) / 2;
  const y = (hole.y[0] + hole.y[1]) / 2;
  const d = f.depth[0];
  const s = -Math.sign(f.depth[1] - d);
  return f.axis === 0 ? { at: [u, y, d], inward: [0, 0, s] } : { at: [d, y, u], inward: [s, 0, 0] };
}

/**
 * Books standing on a shelf (procedural, from the world seed): different heights, widths and
 * colours, leaning now and then, with gaps, like the reference's shelves.
 */
export function shelfBooks(
  shelf: ShipBlock,
  seed: number,
  colors: readonly string[],
): (Box & { color: string; lean: number })[] {
  const rng = rngFor(seed, 'ship-books', shelf.id);
  const x0 = Math.min(shelf.from[0], shelf.to[0]);
  const x1 = Math.max(shelf.from[0], shelf.to[0]);
  const z0 = Math.min(shelf.from[2], shelf.to[2]);
  const z1 = Math.max(shelf.from[2], shelf.to[2]);
  const top = Math.max(shelf.from[1], shelf.to[1]);
  const out: (Box & { color: string; lean: number })[] = [];
  let z = z0 + 0.04;
  while (z < z1 - 0.06) {
    if (rng.next() < 0.12) {
      z += rng.range(0.12, 0.3);
      continue;
    }
    const w = rng.range(0.035, 0.07);
    if (z + w > z1 - 0.02) break;
    const hgt = rng.range(0.2, 0.33);
    const deep = rng.range(0.18, Math.min(0.3, x1 - x0 - 0.02));
    out.push({
      from: [x1 - 0.01 - deep, top, z],
      to: [x1 - 0.01, top + hgt, z + w],
      color: rng.pick(colors),
      lean: rng.next() < 0.08 ? rng.range(-0.25, 0.25) : 0,
    });
    z += w + rng.range(0, 0.012);
  }
  return out;
}

/** Where the head looks inside the cabin (radians, the eye camera's sense) and how wide (degrees). */
export interface ShipLook {
  yaw: number;
  pitch: number;
  fov: number;
}

const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));

/** The first look: straight at the front, the desk and the big window. */
export function startLook(ship: ShipData): ShipLook {
  return { yaw: 0, pitch: ship.look.start_pitch_rad, fov: ship.look.fov_deg[1] };
}

/** A drag of (dx, dy) CSS pixels from `start` turns the head (grab the room and pull it). */
export function lookDragged(ship: ShipData, start: ShipLook, dx: number, dy: number): ShipLook {
  const k = ship.look.drag_rad_px * (start.fov / ship.look.fov_deg[1]);
  const p = ship.look.pitch_rad;
  return { ...start, yaw: start.yaw + dx * k, pitch: clamp(start.pitch + dy * k, -p, p) };
}

/** Zoom by `factor` (> 1 closer): a narrower field of view, within limits. */
export function lookZoomed(ship: ShipData, l: ShipLook, factor: number): ShipLook {
  const [lo, , hi] = ship.look.fov_deg;
  return { ...l, fov: clamp(l.fov / factor, lo, hi) };
}

/**
 * The arrows (marcos: "que se pueda rotar en las 4 direcciones"): left and right turn a quarter
 * to the next wall, up and down tilt a little.
 */
export function lookKeyed(
  ship: ShipData,
  l: ShipLook,
  key: 'left' | 'right' | 'up' | 'down',
): ShipLook {
  const q = Math.PI / 2;
  if (key === 'left' || key === 'right') {
    const at = Math.round(l.yaw / q);
    // From between two walls the first press settles on the nearer one in that direction.
    const off = l.yaw / q - at;
    const next = key === 'left' ? (off < -0.05 ? at : at + 1) : off > 0.05 ? at : at - 1;
    return { ...l, yaw: next * q };
  }
  const p = ship.look.pitch_rad;
  return { ...l, pitch: clamp(l.pitch + (key === 'up' ? 0.25 : -0.25), -p, p) };
}

/** One frame towards the goal, easing like a soft spring; `reduced` jumps there. */
export function stepLook(
  ship: ShipData,
  cur: ShipLook,
  goal: ShipLook,
  dt: number,
  reduced: boolean,
): ShipLook {
  if (reduced) return { ...goal };
  const k = 1 - Math.exp((-dt * 3) / ship.look.turn_s);
  return {
    yaw: cur.yaw + (goal.yaw - cur.yaw) * k,
    pitch: cur.pitch + (goal.pitch - cur.pitch) * k,
    fov: cur.fov + (goal.fov - cur.fov) * k,
  };
}

/** Whether the look has (nearly) arrived. */
export function lookSettled(a: ShipLook, b: ShipLook): boolean {
  return (
    Math.abs(a.yaw - b.yaw) < 1e-3 &&
    Math.abs(a.pitch - b.pitch) < 1e-3 &&
    Math.abs(a.fov - b.fov) < 0.05
  );
}

/**
 * Turning the whole ship (marcos: "que rote la nave para ver otra parte del espacio"): a drag
 * across turns it about its own up, a drag up or down tilts its nose, so the space outside
 * slides past the windows the way the hand moves. The ship never rolls and its tilt is limited
 * (marcos, 2026-11-30: "que la isla siempre quede bien orientada", the world never turns over).
 * `q` is the ship's turn from its first heading, as [x, y, z, w]; the answer is the new one.
 */
export function shipTurned(
  ship: ShipData,
  q: readonly [number, number, number, number],
  headYaw: number,
  dx: number,
  dy: number,
): [number, number, number, number] {
  const k = ship.look.ship_drag_rad_px;
  const e = new Euler().setFromQuaternion(new Quaternion(q[0], q[1], q[2], q[3]), 'YXZ');
  // Looking out of the back, a drag up still lifts what is seen: the nose goes the other way.
  const facing = Math.cos(headYaw) >= 0 ? 1 : -1;
  const limit = ship.look.ship_tilt_rad;
  const pitch = clamp(e.x + dy * k * facing, -limit, limit);
  const turn = new Quaternion().setFromEuler(new Euler(pitch, e.y + dx * k, 0, 'YXZ'));
  return [turn.x, turn.y, turn.z, turn.w];
}

/**
 * The window under a point of the screen, or null (marcos, 2026-11-30: dragging from a window
 * turns the ship, "que se gire el espacio si arrastro desde las ventanas"). The point is in
 * normalised device coordinates (-1..1, y up) for the head's look and the screen's aspect;
 * whatever stands in front of the glass (the monitors, the chair) counts as the window too.
 */
export function windowUnder(
  ship: ShipData,
  look: ShipLook,
  ndcX: number,
  ndcY: number,
  aspect: number,
): string | null {
  const t = Math.tan((look.fov * Math.PI) / 360);
  const dir = new Vector3(ndcX * t * aspect, ndcY * t, -1).applyQuaternion(
    new Quaternion().setFromEuler(new Euler(look.pitch, look.yaw, 0, 'YXZ')),
  );
  const eye = new Vector3(0, ship.room.eye_m, 0);
  let best: { id: string; s: number } | null = null;
  for (const h of ship.room.holes) {
    if (h.kind !== 'window') continue;
    const f = wallFrame(ship, h.wall);
    const d = dir.getComponent(f.axis === 0 ? 2 : 0);
    const plane = f.depth[0];
    const s = (plane - eye.getComponent(f.axis === 0 ? 2 : 0)) / d;
    if (!(s > 0) || !Number.isFinite(s)) continue;
    const p = eye.clone().addScaledVector(dir, s);
    const u = p.getComponent(f.axis);
    if (u < h.along[0] || u > h.along[1] || p.y < h.y[0] || p.y > h.y[1]) continue;
    if (!best || s < best.s) best = { id: h.id, s };
  }
  return best?.id ?? null;
}
