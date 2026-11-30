import { LANGS, messagesFor } from '../i18n/lang';
import { chooseLang, useText } from '../i18n/useText';
import { useUi } from '../state/store';

/** ES / EN at the top (spec §7.1): one button per file in /locales, the chosen one pressed. */
export function LangToggle() {
  const m = useText();
  const lang = useUi((s) => s.lang);
  if (LANGS.length < 2) return null;
  return (
    <div className="lang" role="group" aria-label={m.lang.label}>
      {LANGS.map((code) => {
        const meta = messagesFor(code).meta;
        return (
          <button
            key={code}
            type="button"
            lang={code}
            title={meta.name}
            aria-label={meta.name}
            aria-pressed={code === lang}
            onClick={() => chooseLang(code)}
          >
            {meta.short}
          </button>
        );
      })}
    </div>
  );
}
