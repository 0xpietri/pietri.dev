import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { origenBase, readSky, readStars, type FetchLike } from '@origen/sky/node';
import type { Plugin } from 'vite';
import type { SiteData } from '../src/ship/types';

/** Every request names the site. */
const USER_AGENT = 'pietri.dev-sky/1';

/**
 * During `npm run dev`, the dev server reads origen's sky over Unquillo (`ORIGEN_URL` for a
 * local origen) every `sky.every_minutes`, and the stars once, and serves them at the site's
 * `sky.files` addresses. The browser never calls origen. The copies are kept in `.sky/` (not
 * committed), so a restart within the interval does not ask again. `SKY_TICK=off` turns it off;
 * the ship then shows space with no bodies. Where the deployed site gets these files is decided
 * with the deploy (marcos: last, when he says).
 */
export function skyDev(site: SiteData, root = process.cwd()): Plugin {
  return {
    name: 'ship-sky-dev',
    apply: 'serve',
    configureServer(server) {
      if (process.env.SKY_TICK === 'off' || process.env.VITEST) return;
      const dir = resolve(root, '.sky');
      const log = (msg: string) => server.config.logger.info(`[sky] ${msg}`);
      const client = {
        fetch: fetch as unknown as FetchLike,
        base: origenBase(site.sky.base_url, process.env),
        userAgent: USER_AGENT,
      };
      const save = async (name: string, body: unknown) => {
        await mkdir(dir, { recursive: true });
        await writeFile(join(dir, name), JSON.stringify(body));
      };
      const tick = async () => {
        const sky = await readSky(client, site.location, site.sky.hours, site.sky.step_min);
        await save('sky.json', sky);
        log(`sky from ${client.base}, ${sky.count} samples`);
      };
      const start = async () => {
        const stars = await readFile(join(dir, 'stars.json')).catch(() => null);
        if (!stars) await save('stars.json', await readStars(client));
        const last = await readFile(join(dir, 'sky.json'), 'utf8')
          .then((s) => Date.parse((JSON.parse(s) as { from: string }).from))
          .catch(() => 0);
        if (Date.now() - last >= site.sky.every_minutes * 60_000) await tick();
      };
      void start().catch((e: unknown) => log(String(e)));
      const id = setInterval(
        () => void tick().catch((e: unknown) => log(String(e))),
        site.sky.every_minutes * 60_000,
      );
      server.httpServer?.once('close', () => clearInterval(id));
      const served: [string, string][] = [
        [site.sky.files.sky, 'sky.json'],
        [site.sky.files.stars, 'stars.json'],
      ];
      for (const [url, name] of served)
        server.middlewares.use(url, (_req, res) => {
          void readFile(join(dir, name))
            .then((body) => {
              res.setHeader('content-type', 'application/json; charset=utf-8');
              res.setHeader('cache-control', 'no-store');
              res.end(body);
            })
            .catch(() => {
              res.statusCode = 404;
              res.end();
            });
        });
    },
  };
}
