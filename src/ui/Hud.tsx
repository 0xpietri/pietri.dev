import { useText } from '../i18n/useText';
import { useUi } from '../state/store';

/**
 * The ship's buttons at the top left (marcos, 2026-11-30): back to the island (the portal on the
 * left wall does the same) and back to the first heading, the island in the big window.
 */
export function Hud() {
  const m = useText();
  return (
    <nav className="hud" aria-label={m.ship.label}>
      <div className="ship-bar" role="group" aria-label={m.ship.label}>
        <button type="button" className="ship-back" onClick={() => useUi.getState().crossPortal()}>
          ← {m.ship.back}
        </button>
        <button
          type="button"
          className="ship-heading"
          onClick={() => useUi.getState().commandShip('heading')}
        >
          ⟲ {m.ship.heading}
        </button>
      </div>
    </nav>
  );
}

/** How to move inside the ship, shown for a few seconds (a CSS fade) on arriving. */
export function ShipHint() {
  const m = useText();
  return <p className="ship-hint">{m.ship.hint}</p>;
}
