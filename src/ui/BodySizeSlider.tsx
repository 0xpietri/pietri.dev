import { useEffect } from 'react';
import { useText } from '../i18n/useText';
import { useUi } from '../state/store';
import { bodyScaleOf, skyLook } from '@origen/sky';
import { saveBodyScale, savedBodyScale } from './bodySize';

/**
 * How big the Sun, the Moon and the planets look around the island (marcos, 2026-11-16): from
 * small up to their full size in `bodies.json`. The choice stays in this visitor's browser.
 */
export function BodySizeSlider() {
  const m = useText();
  const tune = skyLook.orbit.size_scale;
  const chosen = useUi((s) => s.bodyScale);
  const scale = bodyScaleOf(chosen, tune);
  useEffect(() => {
    const saved = savedBodyScale();
    if (saved !== null) useUi.getState().setBodyScale(saved);
  }, []);
  return (
    <label className="body-size">
      <span>{m.sky.size}</span>
      <input
        type="range"
        min={tune.min}
        max={1}
        step={0.05}
        value={scale}
        onChange={(e) => {
          const v = Number(e.target.value);
          useUi.getState().setBodyScale(v);
          saveBodyScale(v);
        }}
      />
    </label>
  );
}
