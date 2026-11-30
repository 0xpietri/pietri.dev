import { useUi } from '../state/store';
import { messagesFor, saveLang, searchWithLang } from './lang';
import type { Messages } from './text';

/** The texts in the visitor's language; components re-render when it changes. */
export function useText(): Messages {
  return messagesFor(useUi((s) => s.lang));
}

/** The texts in the current language, outside React. */
export function currentText(): Messages {
  return messagesFor(useUi.getState().lang);
}

/** The visitor picks a language: shown at once, remembered, and kept in a `?lang=` link. */
export function chooseLang(lang: string): void {
  useUi.getState().setLang(lang);
  saveLang(lang);
  const search = searchWithLang(window.location.search, lang);
  if (search !== window.location.search)
    window.history.replaceState(
      null,
      '',
      `${window.location.pathname}${search}${window.location.hash}`,
    );
}
