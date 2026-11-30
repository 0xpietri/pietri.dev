import { Quaternion, Vector3 } from 'three';
import { describe, expect, it } from 'vitest';
import { shipSite } from './data';
import {
  frameBoxes,
  frontYaw,
  holeCentre,
  lookDragged,
  lookKeyed,
  lookZoomed,
  shelfBooks,
  shipPlace,
  shipTurned,
  slabs,
  startLook,
  stepLook,
  wallBoxes,
  windowUnder,
  type Box,
} from './ship';
import type { ShipData } from './types';
import { cabinGeometry, cabinPieces } from '../scene/ship/cabinGeometry';

const ship = shipSite.ship;
const site = shipSite.site;

/** Whether a point is inside a box (edges excluded). */
const inside = (b: Box, p: [number, number, number]) =>
  [0, 1, 2].every((i) => {
    const lo = Math.min(b.from[i]!, b.to[i]!);
    const hi = Math.max(b.from[i]!, b.to[i]!);
    return p[i]! > lo + 1e-6 && p[i]! < hi - 1e-6;
  });

describe('the ship behind the portal', () => {
  it('turns its front to the compass point in the data', () => {
    const dir = (yaw: number) => [-Math.sin(yaw), -Math.cos(yaw)];
    expect(dir(frontYaw('N'))[0]).toBeCloseTo(0);
    expect(dir(frontYaw('N'))[1]).toBeCloseTo(-1);
    expect(dir(frontYaw('E'))[0]).toBeCloseTo(1);
    expect(dir(frontYaw('S'))[1]).toBeCloseTo(1);
    expect(dir(frontYaw('W'))[0]).toBeCloseTo(-1);
  });

  it('floats on the far side of the island from its front, so the first view sees the island', () => {
    const R = site.island.radius_m;
    const { at, yaw } = shipPlace(ship, R);
    const front: [number, number] = [-Math.sin(yaw), -Math.cos(yaw)];
    // From the cabin towards the island's middle is the front.
    const to = [-at[0], -at[2]];
    const len = Math.hypot(to[0]!, to[1]!);
    expect(len).toBeCloseTo(ship.place.distance_r * R, 3);
    expect((to[0]! * front[0] + to[1]! * front[1]) / len).toBeCloseTo(1);
    // Outside the island and inside the bodies' nearest orbit is not needed: they hang round it.
    expect(len).toBeGreaterThan(R * 1.2);
  });

  it('leaves every hole open and closes everything else in the walls', () => {
    const boxes = wallBoxes(ship);
    for (const h of ship.room.holes) {
      const { at } = holeCentre(ship, h);
      // A point in the middle of the wall's thickness at the hole's middle is open.
      const mid: [number, number, number] = [...at];
      const axis = h.wall === 'front' || h.wall === 'back' ? 2 : 0;
      mid[axis] += (h.wall === 'front' || h.wall === 'left' ? -1 : 1) * ship.room.wall_m * 0.5;
      expect(
        boxes.some((b) => inside(b, mid)),
        h.id,
      ).toBe(false);
    }
    // A point beside the front window, in the wall, is closed.
    const [w, , l] = ship.room.size_m;
    const solid: [number, number, number] = [w / 2 - 0.1, 0.4, -l / 2 - ship.room.wall_m / 2];
    expect(boxes.some((b) => inside(b, solid))).toBe(true);
  });

  it('closes a wall with no holes in one box', () => {
    const bare: ShipData = { ...ship, room: { ...ship.room, holes: [] } };
    expect(wallBoxes(bare)).toHaveLength(4);
  });

  it('puts the floor under the room and the ceiling over it', () => {
    const { floor, ceiling } = slabs(ship);
    expect(floor.to[1]).toBe(0);
    expect(ceiling.from[1]).toBe(ship.room.size_m[1]);
  });

  it('frames windows on four sides and the portal on three (it stands on the floor)', () => {
    const win = ship.room.holes.find((h) => h.kind === 'window')!;
    const portal = ship.room.holes.find((h) => h.kind === 'portal')!;
    expect(frameBoxes(ship, win)).toHaveLength(4);
    expect(frameBoxes(ship, portal)).toHaveLength(3);
    // The frame stands into the room, not out of it.
    const { inward } = holeCentre(ship, win);
    const bar = frameBoxes(ship, win)[0]!;
    const inner = Math.max(bar.from[2] * inward[2], bar.to[2] * inward[2]);
    expect(inner).toBeCloseTo(-ship.room.size_m[2] / 2 + ship.room.frame_m, 5);
  });

  it('keeps the portal on the left wall, as marcos laid it out', () => {
    const portal = ship.room.holes.find((h) => h.kind === 'portal')!;
    expect(portal.wall).toBe('left');
    expect(holeCentre(ship, portal).inward).toEqual([1, 0, 0]);
  });

  it('stands books on a shelf, the same ones every time, never past its ends', () => {
    const shelf: ShipData['blocks'][number] = {
      id: 'shelf',
      material: 'frame-light',
      from: [2.22, 1.25, -1.3],
      to: [2.58, 1.29, 1.1],
      books: true,
    };
    const a = shelfBooks(shelf, 7, ['#ffffff', '#000000']);
    const b = shelfBooks(shelf, 7, ['#ffffff', '#000000']);
    expect(a).toEqual(b);
    expect(a.length).toBeGreaterThan(10);
    for (const book of a) {
      expect(book.from[2]).toBeGreaterThanOrEqual(Math.min(shelf.from[2], shelf.to[2]));
      expect(book.to[2]).toBeLessThanOrEqual(Math.max(shelf.from[2], shelf.to[2]));
      expect(book.from[1]).toBe(Math.max(shelf.from[1], shelf.to[1]));
    }
  });

  it('names a material for every block, and builds the cabin in two draw calls', () => {
    for (const b of ship.blocks) expect(ship.materials[b.material], b.id).toBeDefined();
    expect(cabinPieces(ship, 1).length).toBeGreaterThan(ship.blocks.length);
    const { room, ink } = cabinGeometry(ship, 1);
    const pos = room.getAttribute('position');
    expect(room.getAttribute('aColor').count).toBe(pos.count);
    for (let i = 0; i < pos.count; i++) expect(Number.isFinite(pos.getX(i))).toBe(true);
    expect(ink.getAttribute('position').count).toBeGreaterThan(0);
  });

  it('stands every painted piece inside the room, the chair in front of the PC below its screens', () => {
    const [w, h, l] = ship.room.size_m;
    for (const p of ship.props) {
      expect(Math.abs(p.at[0]), p.id).toBeLessThanOrEqual(w / 2);
      expect(Math.abs(p.at[2]), p.id).toBeLessThanOrEqual(l / 2);
      expect(p.at[1] + p.size_m[1], p.id).toBeLessThanOrEqual(h + 1e-6);
    }
    const chair = ship.props.find((p) => p.id === 'chair')!;
    const screens = ship.props.find((p) => p.id === 'monitors')!;
    expect(chair.at[0]).toBeCloseTo(screens.at[0]);
    // Seen from the eye, the chair's back ends below the screens (the lower fifth is the stand).
    const eye = ship.room.eye_m;
    const drop = (y: number, at: readonly number[]) => (eye - y) / Math.hypot(at[0]!, at[2]!);
    const screenBottom = screens.at[1] + screens.size_m[1] * 0.2;
    expect(drop(chair.at[1] + chair.size_m[1], chair.at)).toBeGreaterThan(
      drop(screenBottom, screens.at),
    );
  });

  it('keeps every piece of furniture inside the room', () => {
    const [w, h, l] = ship.room.size_m;
    for (const b of ship.blocks)
      for (const p of [b.from, b.to]) {
        expect(Math.abs(p[0]), b.id).toBeLessThanOrEqual(w / 2 + 1e-6);
        expect(Math.abs(p[2]), b.id).toBeLessThanOrEqual(l / 2 + 1e-6);
        expect(p[1], b.id).toBeGreaterThanOrEqual(0);
        expect(p[1], b.id).toBeLessThanOrEqual(h + 1e-6);
      }
  });
});

describe('looking round inside the ship', () => {
  it('starts looking at the front', () => {
    const l = startLook(ship);
    expect(l.yaw).toBe(0);
    expect(l.fov).toBe(ship.look.fov_deg[1]);
  });

  it('turns the head with a drag and never past straight up or down', () => {
    const l = lookDragged(ship, startLook(ship), 100, 0);
    expect(l.yaw).toBeCloseTo(100 * ship.look.drag_rad_px);
    expect(lookDragged(ship, startLook(ship), 0, 1e6).pitch).toBe(ship.look.pitch_rad);
    expect(lookDragged(ship, startLook(ship), 0, -1e6).pitch).toBe(-ship.look.pitch_rad);
  });

  it('zooms within limits', () => {
    const [lo, , hi] = ship.look.fov_deg;
    expect(lookZoomed(ship, startLook(ship), 100).fov).toBe(lo);
    expect(lookZoomed(ship, startLook(ship), 0.01).fov).toBe(hi);
  });

  it('turns a quarter to the next wall with the arrows, four presses all the way round', () => {
    let l = startLook(ship);
    for (let i = 0; i < 4; i++) l = lookKeyed(ship, l, 'left');
    expect(l.yaw).toBeCloseTo(Math.PI * 2);
    l = lookKeyed(ship, startLook(ship), 'right');
    expect(l.yaw).toBeCloseTo(-Math.PI / 2);
    // From a little past a wall, the next press settles on the next wall, not two further.
    l = lookKeyed(ship, { ...startLook(ship), yaw: 0.3 }, 'left');
    expect(l.yaw).toBeCloseTo(Math.PI / 2);
    l = lookKeyed(ship, { ...startLook(ship), yaw: 0.3 }, 'right');
    expect(l.yaw).toBeCloseTo(0);
  });

  it('eases towards the goal, and jumps there with reduced motion', () => {
    const goal = { yaw: 1, pitch: 0, fov: 50 };
    const half = stepLook(ship, startLook(ship), goal, 0.05, false);
    expect(half.yaw).toBeGreaterThan(0);
    expect(half.yaw).toBeLessThan(1);
    expect(stepLook(ship, startLook(ship), goal, 0.05, true)).toEqual(goal);
  });

  it("turns the whole ship: across about its up, up and down about the head's side", () => {
    const across = shipTurned(ship, [0, 0, 0, 1], 0, 100, 0);
    const q = new Quaternion(...across);
    const fwd = new Vector3(0, 0, -1).applyQuaternion(q);
    expect(fwd.y).toBeCloseTo(0);
    expect(Math.atan2(-fwd.x, -fwd.z)).toBeCloseTo(100 * ship.look.ship_drag_rad_px);
    const up = new Quaternion(...shipTurned(ship, [0, 0, 0, 1], 0, 0, 100));
    const f2 = new Vector3(0, 0, -1).applyQuaternion(up);
    expect(f2.x).toBeCloseTo(0);
    expect(f2.y).toBeGreaterThan(0);
  });

  it('never rolls the ship nor tilts it past its limit, so the island stays upright', () => {
    let q: [number, number, number, number] = [0, 0, 0, 1];
    // Any mix of drags, from any wall.
    for (const [yaw, dx, dy] of [
      [0, 300, 900],
      [Math.PI / 2, -500, 400],
      [Math.PI, 200, -2000],
      [-Math.PI / 2, 900, 1500],
    ] as const)
      q = shipTurned(ship, q, yaw, dx, dy);
    const turn = new Quaternion(...q);
    const up = new Vector3(0, 1, 0).applyQuaternion(turn);
    const side = new Vector3(1, 0, 0).applyQuaternion(turn);
    expect(side.y).toBeCloseTo(0);
    expect(up.angleTo(new Vector3(0, 1, 0))).toBeLessThanOrEqual(ship.look.ship_tilt_rad + 1e-6);
    // Looking out of the back, a drag up lifts the view there too.
    const back = new Quaternion(...shipTurned(ship, [0, 0, 0, 1], Math.PI, 0, 50));
    expect(new Vector3(0, 0, 1).applyQuaternion(back).y).toBeGreaterThan(0);
  });

  it('finds the window under the pointer, so a drag there turns the ship', () => {
    const look = { yaw: 0, pitch: 0, fov: 68 };
    // Straight ahead at eye height is the big front window.
    expect(windowUnder(ship, look, 0, 0, 16 / 9)).toBe('window-front');
    // Looking back, the back window; looking at the floor, none.
    expect(windowUnder(ship, { ...look, yaw: Math.PI }, 0, 0.2, 16 / 9)).toBe('window-back');
    expect(windowUnder(ship, { ...look, pitch: -1.2 }, 0, 0, 16 / 9)).toBeNull();
    // The left wall holds the portal, not a window.
    expect(windowUnder(ship, { ...look, yaw: Math.PI / 2 }, 0, 0, 16 / 9)).toBeNull();
  });
});
