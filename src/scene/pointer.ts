import type { ThreeEvent } from '@react-three/fiber';

/** True for visitors who ask for less motion: no glides, no flicker. */
export function prefersReducedMotion(): boolean {
  if (typeof window === 'undefined' || !window.matchMedia) return false;
  return window.matchMedia('(prefers-reduced-motion: reduce)').matches;
}

/** Ambient motion slows down for visitors who ask for less motion. */
export function motionScale(): number {
  return prefersReducedMotion() ? 0.3 : 1;
}

/** Sets the canvas cursor while over something clickable. */
export function hoverCursor(e: ThreeEvent<PointerEvent>, on: boolean) {
  const el = e.nativeEvent.target as HTMLElement | null;
  if (el?.style) el.style.cursor = on ? 'pointer' : '';
}

/** Two touch points: the zoom factor from the change in their distance. */
export function pinchFactor(startDistance: number, distance: number): number {
  if (startDistance <= 0 || distance <= 0) return 1;
  return distance / startDistance;
}
