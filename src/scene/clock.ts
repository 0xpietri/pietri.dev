import { useFrame } from '@react-three/fiber';
import { useMemo } from 'react';
import { motionScale } from './pointer';

/**
 * The render clock: seconds of animation since the page opened, slowed for reduced motion. Only
 * animation reads it (neon flicker, grain, the sky's spin and twinkle).
 */
export const renderClock = { t: 0 };

/** Advances the render clock once per frame, before anything draws. */
export function ClockDriver() {
  const speed = useMemo(() => motionScale(), []);
  useFrame((_, dt) => {
    renderClock.t += Math.min(dt, 0.1) * speed;
  }, -10);
  return null;
}
