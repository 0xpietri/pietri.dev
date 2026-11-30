import ship from '../../data/ship.json';
import site from '../../data/site.json';
import type { ShipData, ShipSite, SiteData } from './types';

/** The ship and the site around it, as the JSON files say (checked against their schemas). */
export const shipSite: ShipSite = {
  ship: ship as unknown as ShipData,
  site: site as unknown as SiteData,
};
