import { BoxGeometry, BufferAttribute, Color, Matrix4, Vector3, type BufferGeometry } from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { frameBoxes, shelfBooks, slabs, wallBoxes, type Box } from '../../ship/ship';
import type { ShipData, ShipMaterial } from '../../ship/types';

/** Book spines: the reference's shelves, in the cabin's palette. */
const BOOK_COLORS = [
  '#d0457a',
  '#4fe0e6',
  '#e0a050',
  '#8b78b0',
  '#7a2f52',
  '#2aa7b8',
  '#efe6ff',
  '#a0523f',
];

const PATTERNS = { screen: 1 } as const;

/** BoxGeometry's faces in order, four vertices each. */
const FACES = ['+x', '-x', '+y', '-y', '+z', '-z'] as const;

/** At most this many tiled pictures (one sampler each in the cabin's shader). */
export const MAX_SHIP_TEXTURES = 4;

/** The tiled pictures in a fixed order: a material's `texture` is its index plus one. */
export function textureOrder(ship: ShipData): string[] {
  return Object.keys(ship.textures).slice(0, MAX_SHIP_TEXTURES);
}

/** How much bigger the ink hull is than each box, metres on every side. */
export const INK_M = 0.011;

interface Piece {
  box: Box;
  material: ShipMaterial;
  rotY?: number;
  pivot?: [number, number, number];
  /** A front picture's box in the fronts picture as texture coordinates (u0, v0, u1, v1). */
  front?: { rect: [number, number, number, number]; face: (typeof FACES)[number] };
}

/** One box as geometry, its colour, glow and pattern on every vertex. */
function boxGeometry(p: Piece, grow: number, attrs: boolean, textures: string[]): BufferGeometry {
  const { from, to } = p.box;
  const size = [0, 1, 2].map((i) => Math.abs(to[i]! - from[i]!) + grow * 2);
  const mid = new Vector3((from[0] + to[0]) / 2, (from[1] + to[1]) / 2, (from[2] + to[2]) / 2);
  const g = new BoxGeometry(
    Math.max(size[0]!, 1e-3),
    Math.max(size[1]!, 1e-3),
    Math.max(size[2]!, 1e-3),
  );
  const m = new Matrix4().makeTranslation(mid.x, mid.y, mid.z);
  if (p.rotY) {
    const pv = p.pivot ? new Vector3(...p.pivot) : mid.clone();
    const turn = new Matrix4()
      .makeTranslation(pv.x, pv.y, pv.z)
      .multiply(new Matrix4().makeRotationY(p.rotY))
      .multiply(new Matrix4().makeTranslation(-pv.x, -pv.y, -pv.z));
    m.premultiply(turn);
  }
  g.applyMatrix4(m);
  const n = g.getAttribute('position').count;
  if (attrs) {
    const c = new Color(p.material.color);
    const col = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) col.set([c.r, c.g, c.b], i * 3);
    g.setAttribute('aColor', new BufferAttribute(col, 3));
    g.setAttribute('aGlow', new BufferAttribute(new Float32Array(n).fill(p.material.glow ?? 0), 1));
    const pat = p.material.pattern ? PATTERNS[p.material.pattern] : 0;
    g.setAttribute('aPattern', new BufferAttribute(new Float32Array(n).fill(pat), 1));
    const tex = p.material.texture ? textures.indexOf(p.material.texture) + 1 : 0;
    g.setAttribute('aTex', new BufferAttribute(new Float32Array(n).fill(tex), 1));
    const front = new Float32Array(n * 4);
    if (p.front) {
      const f = FACES.indexOf(p.front.face);
      for (let i = f * 4; i < f * 4 + 4; i++) front.set(p.front.rect, i * 4);
    }
    g.setAttribute('aFront', new BufferAttribute(front, 4));
  } else {
    g.deleteAttribute('uv');
    g.deleteAttribute('normal');
  }
  return g;
}

/** Every box of the cabin: walls round the holes, floor, ceiling, frames, furniture and books. */
export function cabinPieces(ship: ShipData, seed: number): Piece[] {
  const mat = (id: string): ShipMaterial => {
    const m = ship.materials[id];
    if (!m) throw new Error(`ship.json: no material "${id}"`);
    return m;
  };
  const pieces: Piece[] = [];
  // The shell takes no hull (its seams would show as lines); the lo-fi pass inks its edges.
  const shell = (id: string): ShipMaterial => ({ ...mat(id), ink: false });
  for (const box of wallBoxes(ship)) pieces.push({ box, material: shell('wall') });
  const { floor, ceiling } = slabs(ship);
  pieces.push({ box: floor, material: shell('floor') });
  pieces.push({ box: ceiling, material: shell('ceiling') });
  // The windows wear marcos's painted frame (Cabin.tsx); the portal a frame of boxes.
  for (const hole of ship.room.holes)
    if (hole.kind === 'portal')
      for (const box of frameBoxes(ship, hole)) pieces.push({ box, material: mat('portal-frame') });
  for (const b of ship.blocks) {
    const box = b.front ? ship.fronts.boxes[b.front.sprite] : undefined;
    if (b.front && !box) throw new Error(`ship.json: no front "${b.front.sprite}"`);
    pieces.push({
      box: { from: b.from, to: b.to },
      material: mat(b.material),
      rotY: b.rot_y,
      pivot: b.pivot,
      // Shares from the top-left become texture coordinates (v up).
      front:
        b.front && box
          ? { rect: [box[0], 1 - box[3], box[2], 1 - box[1]], face: b.front.face }
          : undefined,
    });
    if (b.books)
      for (const book of shelfBooks(b, seed, BOOK_COLORS))
        pieces.push({
          box: book,
          material: { color: book.color },
          rotY: book.lean,
          pivot: [book.from[0], book.from[1], book.lean > 0 ? book.from[2] : book.to[2]],
        });
  }
  return pieces;
}

/**
 * The cabin as two geometries: the room (one draw call, colours per vertex) and its ink hull
 * (every box that takes ink, a little bigger, drawn from behind).
 */
export function cabinGeometry(
  ship: ShipData,
  seed: number,
): { room: BufferGeometry; ink: BufferGeometry } {
  const pieces = cabinPieces(ship, seed);
  const textures = textureOrder(ship);
  const room = mergeGeometries(pieces.map((p) => boxGeometry(p, 0, true, textures)));
  const ink = mergeGeometries(
    pieces
      .filter((p) => p.material.ink !== false)
      .map((p) => boxGeometry(p, INK_M, false, textures)),
  );
  if (!room || !ink) throw new Error('the cabin did not merge');
  return { room, ink };
}
