/**
 * The portal joins two sites (marcos, 2026-11-30): the island at unquillo.ar and this ship.
 * Going through, the page leaves for the other site with `?desde=` naming where the visitor came
 * from, so the other side opens with the screen closed and fades it in.
 */

/** What this site puts in `?desde=` when the visitor leaves through its portal. */
export const FROM_HERE = 'nave';
/** What the island puts in `?desde=` when the visitor arrives through its portal. */
export const FROM_ISLAND = 'isla';

/**
 * Where the portal leads: `VITE_PORTAL_URL` when set (a local unquillo.ar, say
 * http://localhost:5173/), else the site's `portal.leads_to`, with `?desde=nave` added.
 */
export function portalHref(leadsTo: string, override?: string): string {
  const url = new URL(override?.trim() ? override.trim() : leadsTo);
  url.searchParams.set('desde', FROM_HERE);
  return url.toString();
}

/** Whether this page was opened by coming through the island's portal. */
export function cameFromIsland(search: string): boolean {
  return new URLSearchParams(search).get('desde') === FROM_ISLAND;
}
