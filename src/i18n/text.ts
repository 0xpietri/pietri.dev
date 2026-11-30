/**
 * The shape of a language file (spec §7.1) and the small helpers that use one. Kept apart from
 * `lang.ts`, which finds the files, so plain Node code (its tests) can use it too.
 */
export type Messages = typeof import('../../locales/es.json');

/** Fill `{name}` slots in a text: `fill('En {place}', { place: 'Home' })`. */
export function fill(text: string, values: Record<string, string | number>): string {
  return text.replace(/\{(\w+)\}/g, (slot, key: string) =>
    Object.hasOwn(values, key) ? String(values[key]) : slot,
  );
}
