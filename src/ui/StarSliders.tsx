import { useEffect } from 'react';
import { useText } from '../i18n/useText';
import { useUi } from '../state/store';
import type { Slider } from '@origen/sky';
import { skyLook, sliderValue } from '@origen/sky';
import { saveNumber, savedNumber, STAR_GLOW_KEY, STAR_SIZE_KEY } from './starLook';

function StarSlider({
  label,
  slider,
  value,
  onChange,
}: {
  label: string;
  slider: Slider;
  value: number;
  onChange: (v: number) => void;
}) {
  return (
    <label className="body-size">
      <span>{label}</span>
      <input
        type="range"
        min={slider.min}
        max={slider.max}
        step={0.05}
        value={value}
        onChange={(e) => onChange(Number(e.target.value))}
      />
    </label>
  );
}

/**
 * How big and how bright the stars look (marcos, 2026-11-27: "tener un regulador con el tamaño
 * y el brillo de las estrellas estaría bueno"). The choice stays in this visitor's browser.
 */
export function StarSliders() {
  const m = useText();
  const tune = skyLook.stars;
  const size = useUi((s) => s.starSize);
  const glow = useUi((s) => s.starGlow);
  useEffect(() => {
    const ui = useUi.getState();
    const s = savedNumber(STAR_SIZE_KEY);
    const g = savedNumber(STAR_GLOW_KEY);
    if (s !== null) ui.setStarSize(s);
    if (g !== null) ui.setStarGlow(g);
  }, []);
  return (
    <>
      <StarSlider
        label={m.sky.starSize}
        slider={tune.size_scale}
        value={sliderValue(size, tune.size_scale)}
        onChange={(v) => {
          useUi.getState().setStarSize(v);
          saveNumber(STAR_SIZE_KEY, v);
        }}
      />
      <StarSlider
        label={m.sky.starGlow}
        slider={tune.glow_scale}
        value={sliderValue(glow, tune.glow_scale)}
        onChange={(v) => {
          useUi.getState().setStarGlow(v);
          saveNumber(STAR_GLOW_KEY, v);
        }}
      />
    </>
  );
}
