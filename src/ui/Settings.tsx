import { useEffect, useState } from 'react';
import { useText } from '../i18n/useText';
import { BodySizeSlider } from './BodySizeSlider';
import { LangToggle } from './LangToggle';
import { StarSliders } from './StarSliders';
import { useDismiss } from './useDismiss';

/** Whether this browser can show the page full screen (desktop browsers; not iPhones). */
function canFullscreen(): boolean {
  return typeof document !== 'undefined' && document.fullscreenEnabled === true;
}

/** Full screen on and off (marcos, 2026-11-29: "para poner la pantalla fullscreen en desktop"). */
function FullscreenButton() {
  const m = useText();
  const [on, setOn] = useState(false);
  useEffect(() => {
    const change = () => setOn(document.fullscreenElement !== null);
    document.addEventListener('fullscreenchange', change);
    return () => document.removeEventListener('fullscreenchange', change);
  }, []);
  if (!canFullscreen()) return null;
  const label = on ? m.hud.exitFullscreen : m.hud.fullscreen;
  return (
    <button
      type="button"
      className="hud-icon"
      aria-label={label}
      title={label}
      aria-pressed={on}
      onClick={() => {
        if (document.fullscreenElement) void document.exitFullscreen();
        else void document.documentElement.requestFullscreen().catch(() => undefined);
      }}
    >
      <svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true">
        {on ? (
          <path d="M9 4v5H4M15 4v5h5M9 20v-5H4M15 20v-5h5" />
        ) : (
          <path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5" />
        )}
      </svg>
    </button>
  );
}

/**
 * The gear at the top right (marcos, 2026-11-29): language, how big the sky bodies and the
 * stars look and how bright the stars are. The panel stays mounted while closed, so the
 * visitor's saved sizes apply from the first frame.
 */
export function Settings() {
  const m = useText();
  const [open, setOpen] = useState(false);
  const box = useDismiss(open, () => setOpen(false));
  return (
    <div className="hud-right" ref={box}>
      <button
        type="button"
        className="hud-icon"
        aria-label={m.hud.settings}
        title={m.hud.settings}
        aria-expanded={open}
        aria-controls="settings-panel"
        onClick={() => setOpen(!open)}
      >
        <svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true">
          <circle cx="12" cy="12" r="3.2" />
          <path d="M12 2.8v2.6M12 18.6v2.6M2.8 12h2.6M18.6 12h2.6M5.5 5.5l1.8 1.8M16.7 16.7l1.8 1.8M5.5 18.5l1.8-1.8M16.7 7.3l1.8-1.8" />
          <circle cx="12" cy="12" r="6.4" />
        </svg>
      </button>
      <FullscreenButton />
      <div id="settings-panel" className="hud-panel settings-panel" hidden={!open}>
        <p className="hud-panel-title">{m.hud.settings}</p>
        <div className="settings-row">
          <span>{m.lang.label}</span>
          <LangToggle />
        </div>
        <BodySizeSlider />
        <StarSliders />
      </div>
    </div>
  );
}
