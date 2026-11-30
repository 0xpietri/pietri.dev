/**
 * Where a direction points on a 16-point compass rose (0 N, 4 E, 8 S, 12 W), rounded to 8 or 16
 * points. The names come from the visitor's language (`sky.compass` in /locales).
 */
export function compassIndex(deg: number, points: 8 | 16 = 16): number {
  const i = Math.round((((deg % 360) + 360) % 360) / (360 / points)) % points;
  return i * (16 / points);
}
