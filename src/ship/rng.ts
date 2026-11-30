/**
 * Deterministic randomness for the whole world (spec section 10.1).
 *
 * A value is always a function of (world seed, entity id, purpose), never of call order:
 * `rngFor(seed, 'tree-17', 'crown')` gives the same stream on every machine, and adding
 * another entity never changes it. Only 32-bit integer maths is used (Math.imul and
 * unsigned shifts), so results are identical in every JavaScript engine.
 *
 * Seeding: each part is hashed (UTF-8, FNV-1a, then murmur3's finaliser) and the parts are
 * chained, so ('ab', 'c') and ('a', 'bc') differ. Stream: SFC32 seeded through SplitMix32.
 */

export type SeedPart = string | number;

export interface Rng {
  /** Uniform float in [0, 1). */
  next(): number;
  /** Uniform unsigned 32-bit integer. */
  uint32(): number;
  /** Uniform float in [min, max). */
  range(min: number, max: number): number;
  /** Uniform integer in [min, max], both inclusive. */
  int(min: number, max: number): number;
  /** Normal distribution (Box-Muller). */
  normal(mean: number, sd: number): number;
  /** One element of a non-empty array. */
  pick<T>(items: readonly T[]): T;
}

const encoder = new TextEncoder();

function fmix32(h: number): number {
  h ^= h >>> 16;
  h = Math.imul(h, 0x85ebca6b);
  h ^= h >>> 13;
  h = Math.imul(h, 0xc2b2ae35);
  h ^= h >>> 16;
  return h >>> 0;
}

/** Hash one seed part to an unsigned 32-bit integer. */
export function hashPart(part: SeedPart): number {
  if (typeof part === 'number') {
    if (!Number.isInteger(part) || part < 0 || part > 0xffffffff) {
      throw new RangeError(`numeric seed parts must be uint32, got ${part}`);
    }
    return fmix32(part ^ 0x5bd1e995);
  }
  let h = 0x811c9dc5;
  for (const byte of encoder.encode(part)) {
    h ^= byte;
    h = Math.imul(h, 0x01000193);
  }
  return fmix32(h >>> 0);
}

/** Combine seed parts into one 32-bit seed. Order and boundaries matter. */
export function seedOf(...parts: SeedPart[]): number {
  return extendSeed(0x9e3779b9, ...parts);
}

/**
 * Continue a seed with more parts: `extendSeed(seedOf(a, b), c)` equals `seedOf(a, b, c)`, so a
 * loop can hash its fixed prefix once.
 */
export function extendSeed(seed: number, ...parts: SeedPart[]): number {
  let h = seed;
  for (const part of parts) {
    h = fmix32((Math.imul(h, 31) + hashPart(part)) >>> 0);
  }
  return h;
}

function splitmix32(state: number): () => number {
  let s = state >>> 0;
  return () => {
    s = (s + 0x9e3779b9) >>> 0;
    let z = s;
    z = Math.imul(z ^ (z >>> 16), 0x85ebca6b);
    z = Math.imul(z ^ (z >>> 13), 0xc2b2ae35);
    return (z ^ (z >>> 16)) >>> 0;
  };
}

/** A generator from one 32-bit seed. */
export function createRng(seed: number): Rng {
  const init = splitmix32(seed);
  let a = init();
  let b = init();
  let c = init();
  let d = init();
  let spare: number | null = null;

  const uint32 = (): number => {
    const t = (((a + b) >>> 0) + d) >>> 0;
    d = (d + 1) >>> 0;
    a = b ^ (b >>> 9);
    b = (c + (c << 3)) >>> 0;
    c = ((c << 21) | (c >>> 11)) >>> 0;
    c = (c + t) >>> 0;
    return t;
  };
  // Warm up so nearby seeds diverge quickly.
  for (let i = 0; i < 12; i++) uint32();

  const next = (): number => uint32() / 4294967296;

  return {
    next,
    uint32,
    range: (min, max) => min + (max - min) * next(),
    int: (min, max) => min + Math.floor(next() * (max - min + 1)),
    normal: (mean, sd) => {
      if (spare !== null) {
        const z = spare;
        spare = null;
        return mean + sd * z;
      }
      let u = 0;
      while (u === 0) u = next();
      const v = next();
      const r = Math.sqrt(-2 * Math.log(u));
      spare = r * Math.sin(2 * Math.PI * v);
      return mean + sd * r * Math.cos(2 * Math.PI * v);
    },
    pick: <T>(items: readonly T[]): T => {
      if (items.length === 0) throw new RangeError('pick from an empty array');
      return items[Math.floor(next() * items.length)] as T;
    },
  };
}

/** The generator for one purpose of one entity in one world. */
export function rngFor(worldSeed: number, ...parts: SeedPart[]): Rng {
  return createRng(seedOf(worldSeed, ...parts));
}
