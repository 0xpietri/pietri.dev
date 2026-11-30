import { useText } from '../i18n/useText';
import { useUi } from '../state/store';
import { zoomLabel, zoomTrack } from './zoomGauge';

/**
 * The zoom out of the window, by hand (as on the island, marcos 2026-11-16): − and + like the
 * keys, and an indicator of the field of view, 100 % being the opening one. The ship's home is
 * the heading button (Hud).
 */
export function ViewControls() {
  const m = useText();
  const zoom = useUi((s) => s.zoom);
  const command = useUi((s) => s.commandCamera);
  const at = zoomTrack(zoom);
  return (
    <nav className="view-controls" aria-label={m.view.label}>
      <button
        type="button"
        aria-label={m.view.zoomOut}
        disabled={zoom.at <= zoom.min * 1.001}
        onClick={() => command('out')}
      >
        −
      </button>
      <span
        className="zoom-gauge"
        role="meter"
        aria-label={m.view.zoom}
        aria-valuemin={Math.round(zoom.min * 100)}
        aria-valuemax={Math.round(zoom.max * 100)}
        aria-valuenow={Math.round(zoom.at * 100)}
        aria-valuetext={zoomLabel(zoom)}
      >
        <span className="zoom-track">
          <i style={{ width: `${(at * 100).toFixed(1)}%` }} />
        </span>
        <output>{zoomLabel(zoom)}</output>
      </span>
      <button
        type="button"
        aria-label={m.view.zoomIn}
        disabled={zoom.at >= zoom.max * 0.999}
        onClick={() => command('in')}
      >
        +
      </button>
    </nav>
  );
}
