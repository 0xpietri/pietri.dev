import { readStoredNumber, writeStored } from '../state/stored';

/** Where this visitor's star size and brightness are kept (only in their browser). */
export const STAR_SIZE_KEY = 'pietri.starSize';
export const STAR_GLOW_KEY = 'pietri.starGlow';

/** A number the visitor chose on an earlier visit, or null. */
export const savedNumber = readStoredNumber;

export function saveNumber(key: string, value: number): void {
  writeStored(key, String(value));
}
