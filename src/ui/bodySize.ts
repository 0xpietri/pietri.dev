import { readStoredNumber, writeStored } from '../state/stored';

/** Where this visitor's choice of body size is kept (only in their browser). */
export const BODY_SCALE_KEY = 'pietri.bodyScale';

/** The size the visitor chose on an earlier visit, or null. */
export function savedBodyScale(): number | null {
  return readStoredNumber(BODY_SCALE_KEY);
}

export function saveBodyScale(scale: number): void {
  writeStored(BODY_SCALE_KEY, String(scale));
}
