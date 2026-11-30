import { describe, expect, it } from 'vitest';
import { createRng, extendSeed, hashPart, rngFor, seedOf } from './rng';

describe('rng', () => {
  it('gives the same stream for the same world, entity and purpose', () => {
    const a = rngFor(20261114, 'tree-17', 'crown');
    const b = rngFor(20261114, 'tree-17', 'crown');
    const sa = Array.from({ length: 50 }, () => a.uint32());
    const sb = Array.from({ length: 50 }, () => b.uint32());
    expect(sa).toEqual(sb);
  });

  it('is stable across machines and releases (golden values)', () => {
    expect(seedOf(20261114, 'tree-17', 'crown')).toBe(1571709389);
    const r = rngFor(20261114, 'tree-17', 'crown');
    expect([r.uint32(), r.uint32(), r.uint32()]).toEqual([447507562, 2523842696, 578330404]);
    const c = createRng(1);
    expect([c.uint32(), c.uint32()]).toEqual([1828152527, 3394835397]);
  });

  it('does not depend on call order or on other entities', () => {
    const before = rngFor(1, 'tree-2', 'trunk').next();
    // Draw from other streams in between: nothing is shared.
    const other = rngFor(1, 'tree-1', 'trunk');
    for (let i = 0; i < 100; i++) other.next();
    expect(rngFor(1, 'tree-2', 'trunk').next()).toBe(before);
  });

  it('separates worlds, entities, purposes and part boundaries', () => {
    const base = seedOf(1, 'ab', 'c');
    expect(seedOf(2, 'ab', 'c')).not.toBe(base);
    expect(seedOf(1, 'ab', 'd')).not.toBe(base);
    expect(seedOf(1, 'a', 'bc')).not.toBe(base);
    expect(seedOf(1, 'abc')).not.toBe(base);
    expect(hashPart('7')).not.toBe(hashPart(7));
  });

  it('keeps values in range', () => {
    const r = createRng(42);
    for (let i = 0; i < 10_000; i++) {
      const f = r.next();
      expect(f).toBeGreaterThanOrEqual(0);
      expect(f).toBeLessThan(1);
      const n = r.int(3, 5);
      expect(n === 3 || n === 4 || n === 5).toBe(true);
      const x = r.range(-2, 2);
      expect(x).toBeGreaterThanOrEqual(-2);
      expect(x).toBeLessThan(2);
    }
  });

  it('is roughly uniform and roughly normal', () => {
    const r = createRng(7);
    const n = 20_000;
    let sum = 0;
    let sumN = 0;
    let sumN2 = 0;
    for (let i = 0; i < n; i++) {
      sum += r.next();
      const z = r.normal(10, 2);
      sumN += z;
      sumN2 += z * z;
    }
    expect(sum / n).toBeCloseTo(0.5, 1);
    const mean = sumN / n;
    const sd = Math.sqrt(sumN2 / n - mean * mean);
    expect(mean).toBeCloseTo(10, 1);
    expect(sd).toBeCloseTo(2, 1);
  });

  it('continues a seed with more parts as if they had been given at once', () => {
    expect(extendSeed(seedOf(20261114, 'sprout'), 812, 20800)).toBe(
      seedOf(20261114, 'sprout', 812, 20800),
    );
    expect(extendSeed(seedOf(1))).toBe(seedOf(1));
  });

  it('rejects bad input', () => {
    expect(() => hashPart(-1)).toThrow(RangeError);
    expect(() => hashPart(1.5)).toThrow(RangeError);
    expect(() => createRng(1).pick([])).toThrow(RangeError);
  });
});
