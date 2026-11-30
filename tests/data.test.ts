import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import Ajv2020 from 'ajv/dist/2020.js';
import { describe, expect, it } from 'vitest';
import { shipSite } from '../src/ship/data';
import { shipPlace } from '../src/ship/ship';
import en from '../locales/en.json';
import es from '../locales/es.json';

const root = join(import.meta.dirname, '..');
const schemaDir = join(root, 'data', 'schema');
const ajv = new Ajv2020({ allErrors: true, strict: true, strictRequired: false });
for (const f of readdirSync(schemaDir))
  ajv.addSchema(JSON.parse(readFileSync(join(schemaDir, f), 'utf8')) as object);
const errors = (name: string, data: unknown) => {
  const v = ajv.getSchema(`https://pietri.dev/data/schema/${name}.schema.json`)!;
  return v(data) ? '' : JSON.stringify(v.errors, null, 2);
};

describe("the ship's data", () => {
  it('passes its schemas', () => {
    expect(errors('ship', shipSite.ship)).toBe('');
    expect(errors('site', shipSite.site)).toBe('');
  });

  it('ships every picture the cabin and the window ask for', () => {
    const { ship, site } = shipSite;
    const files = [
      ...Object.values(ship.textures).map((t) => t.file),
      ship.fronts.file,
      ship.window_frame.file,
      ship.swirl,
      ...ship.props.map((p) => p.file),
      site.island.picture,
    ];
    for (const f of files) expect(existsSync(join(root, 'public', f)), f).toBe(true);
  });

  it("renders the island's picture from the ship's own eye at its first heading", () => {
    const { ship, site } = shipSite;
    const { at } = shipPlace(ship, site.island.radius_m);
    const eye = [at[0], at[1] + ship.room.eye_m, at[2]];
    site.island.eye.forEach((v, i) => expect(v).toBeCloseTo(eye[i]!, 1));
  });

  it('has every text in every language', () => {
    const keys = (o: object, p = ''): string[] =>
      Object.entries(o).flatMap(([k, v]) =>
        v && typeof v === 'object' && !Array.isArray(v) ? keys(v, `${p}${k}.`) : [`${p}${k}`],
      );
    expect(keys(en).sort()).toEqual(keys(es).sort());
  });
});
