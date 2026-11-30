import type { Messages } from './text';
import { readStored, writeStored } from '../state/stored';

/**
 * The visitor's language (spec §7.1). Every text a visitor reads lives in
 * `/locales/<lang>.json` and `/world/cards/<lang>/`; adding a language is adding those files.
 */
/** Spanish unless the visitor chose otherwise. */
export const DEFAULT_LANG = 'es';

/** Where this visitor's choice is kept (only in their browser). */
export const LANG_KEY = 'pietri.lang';

const files = import.meta.glob<Messages>('../../locales/*.json', {
  eager: true,
  import: 'default',
});

/** Every language with a file, by code (the file name). */
export const LOCALES: Record<string, Messages> = Object.fromEntries(
  Object.entries(files).map(([path, m]) => [path.replace(/^.*\//, '').replace(/\.json$/, ''), m]),
);

/** Language codes, the default first, then alphabetical. */
export const LANGS: string[] = Object.keys(LOCALES).sort((a, b) =>
  a === DEFAULT_LANG ? -1 : b === DEFAULT_LANG ? 1 : a.localeCompare(b),
);

export const isLang = (code: string | null | undefined): code is string =>
  !!code && Object.hasOwn(LOCALES, code);

/** The texts of a language; an unknown one falls back to Spanish. */
export function messagesFor(lang: string): Messages {
  return LOCALES[lang] ?? LOCALES[DEFAULT_LANG]!;
}

/** `?lang=en` in the address, if that language exists. */
export function langFromSearch(search: string): string | null {
  const code = new URLSearchParams(search).get('lang')?.toLowerCase();
  return isLang(code) ? code : null;
}

/**
 * Which language the page opens in: the address first (a shared link), then what this visitor
 * chose before, then Spanish.
 */
export function initialLang(search: string, saved: string | null): string {
  return langFromSearch(search) ?? (isLang(saved) ? saved : DEFAULT_LANG);
}

/** The language this visitor chose on an earlier visit, or null. */
export function savedLang(): string | null {
  return readStored(LANG_KEY);
}

export function saveLang(lang: string): void {
  writeStored(LANG_KEY, lang);
}

/**
 * The address after choosing a language: a `?lang=` already there follows the choice, so a
 * reload or a copied link keeps it; an address without one stays clean.
 */
export function searchWithLang(search: string, lang: string): string {
  const q = new URLSearchParams(search);
  if (!q.has('lang')) return search;
  q.set('lang', lang);
  return `?${q.toString()}`;
}
