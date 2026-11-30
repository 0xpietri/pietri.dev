import type { ZoomGauge } from '../state/store';

/** Where the zoom sits between its limits, 0 (widest) to 1 (closest), on a log scale. */
export function zoomTrack(z: ZoomGauge): number {
  const span = Math.log(z.max / z.min);
  if (!(span > 1e-9)) return 0.5;
  return Math.max(0, Math.min(1, Math.log(z.at / z.min) / span));
}

/** The zoom as the indicator writes it: a percentage of the opening view, rounded to 5 %. */
export function zoomLabel(z: ZoomGauge): string {
  return `${Math.round((z.at * 100) / 5) * 5} %`;
}
