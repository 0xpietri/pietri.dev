import { afterEach, describe, expect, it } from 'vitest';
import {
  initialLang,
  isLang,
  LANG_KEY,
  langFromSearch,
  messagesFor,
  saveLang,
  savedLang,
  searchWithLang,
} from './lang';
import { fill } from './text';

describe('choosing the language', () => {
  afterEach(() => globalThis.localStorage?.removeItem(LANG_KEY));

  it('reads ?lang= when that language exists', () => {
    expect(langFromSearch('?lang=en')).toBe('en');
    expect(langFromSearch('?clima=lluvia&lang=EN')).toBe('en');
    expect(langFromSearch('?lang=xx')).toBeNull();
    expect(langFromSearch('')).toBeNull();
  });

  it('opens in the link language, else the saved one, else Spanish', () => {
    expect(initialLang('?lang=en', 'es')).toBe('en');
    expect(initialLang('', 'en')).toBe('en');
    expect(initialLang('', null)).toBe('es');
    expect(initialLang('?lang=xx', 'zz')).toBe('es');
  });

  it('keeps a ?lang= in the address in step with the choice, and adds none', () => {
    expect(searchWithLang('?lang=es&hora=10', 'en')).toBe('?lang=en&hora=10');
    expect(searchWithLang('?hora=10', 'en')).toBe('?hora=10');
    expect(searchWithLang('', 'en')).toBe('');
  });

  it('falls back to Spanish texts for an unknown code', () => {
    expect(isLang('en')).toBe(true);
    expect(isLang('xx')).toBe(false);
    expect(messagesFor('xx').meta.short).toBe('ES');
    expect(messagesFor('en').meta.short).toBe('EN');
  });

  it('remembers the choice when the browser lets it', () => {
    // Node has no localStorage: nothing is kept and nothing breaks.
    saveLang('en');
    expect(savedLang()).toBe(globalThis.localStorage ? 'en' : null);
  });
});

describe('texts', () => {
  it('fills slots and leaves unknown ones', () => {
    expect(fill('En {place}', { place: 'Home' })).toBe('En Home');
    expect(fill('{a} y {b}', { a: 1 })).toBe('1 y {b}');
  });
});
