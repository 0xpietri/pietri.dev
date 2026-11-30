import { useEffect } from 'react';
import { useUi } from '../state/store';
import { prefersReducedMotion } from '../scene/pointer';
import { shipSite } from '../ship/data';
import { portalHref } from '../portalLink';

/** How long the screen takes to close and to open again, ms (the CSS transitions' lengths). */
const CLOSE_MS = 450;
const OPEN_MS = 600;

/** Goes to another page; tests swap it so they stay in the ship. */
export const leave = { to: (href: string) => window.location.assign(href) };

/**
 * The crossing through the portal (marcos, 2026-11-30): a swirl in the portal's colours closes
 * over the screen and the page leaves for the island at unquillo.ar. Arriving from it, the ship
 * opens with the screen closed and it clears away. With reduced motion the page simply changes.
 */
export function Warp() {
  const warp = useUi((s) => s.warp);
  useEffect(() => {
    if (!warp) return;
    const reduced = prefersReducedMotion();
    if (warp === 'out') {
      const href = portalHref(
        shipSite.site.portal.leads_to,
        import.meta.env.VITE_PORTAL_URL as string | undefined,
      );
      document.documentElement.dataset.portalTo = href;
      const t = window.setTimeout(() => leave.to(href), reduced ? 0 : CLOSE_MS);
      return () => window.clearTimeout(t);
    }
    const t = window.setTimeout(() => useUi.getState().endWarp(), reduced ? 0 : OPEN_MS);
    return () => window.clearTimeout(t);
  }, [warp]);
  const phase = warp === 'out' ? 'out' : warp === 'in' ? 'in' : 'idle';
  return <div className="warp" data-phase={phase} aria-hidden="true" />;
}
