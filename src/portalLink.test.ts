import { describe, expect, it } from 'vitest';
import { cameFromIsland, portalHref } from './portalLink';

describe('the portal between the ship and the island', () => {
  it('leads home to the island, saying the visitor comes from the ship', () => {
    expect(portalHref('https://unquillo.ar/')).toBe('https://unquillo.ar/?desde=nave');
    expect(portalHref('https://unquillo.ar/', 'http://localhost:5173/')).toBe(
      'http://localhost:5173/?desde=nave',
    );
  });

  it('knows when the page opens on the way in from the island', () => {
    expect(cameFromIsland('?desde=isla')).toBe(true);
    expect(cameFromIsland('?desde=nave')).toBe(false);
    expect(cameFromIsland('')).toBe(false);
  });
});
