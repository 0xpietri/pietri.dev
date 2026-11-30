/**
 * What a visitor chose on an earlier visit, kept only in their browser (language, sky sliders,
 * their pet). Private windows and blocked storage just forget: the choice lasts that visit.
 */
export function readStored(key: string): string | null {
  try {
    return globalThis.localStorage?.getItem(key) ?? null;
  } catch {
    return null;
  }
}

export function writeStored(key: string, value: string): void {
  try {
    globalThis.localStorage?.setItem(key, value);
  } catch {
    // Private windows and blocked storage: the choice just lasts this visit.
  }
}

/** A number kept by `writeStored`, or null. */
export function readStoredNumber(key: string): number | null {
  const raw = readStored(key);
  const v = raw === null ? NaN : Number(raw);
  return Number.isFinite(v) ? v : null;
}
