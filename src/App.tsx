import { useEffect } from 'react';
import { startSkyFeed } from '@origen/sky';
import { initialLang, savedLang } from './i18n/lang';
import { useText } from './i18n/useText';
import { cameFromIsland } from './portalLink';
import { ShipCanvas } from './scene/ShipCanvas';
import { hasWebGL } from './scene/webgl';
import { shipSite } from './ship/data';
import { useUi } from './state/store';
import { BodyCard } from './ui/BodyCard';
import { ErrorBoundary } from './ui/ErrorBoundary';
import { Hud, ShipHint } from './ui/Hud';
import { NoWebGL } from './ui/NoWebGL';
import { Settings } from './ui/Settings';
import { ViewControls } from './ui/ViewControls';
import { Warp } from './ui/Warp';

const webgl = hasWebGL();

// Through the island's portal (unquillo.ar): the page opens under the portal's swirl.
if (cameFromIsland(window.location.search)) {
  useUi.getState().arrive();
  // Said on the page, so tests see the arrival even after the swirl has cleared.
  document.documentElement.dataset.arrivedFrom = 'isla';
}

// Spanish unless `?lang=` or an earlier visit says otherwise.
useUi.getState().setLang(initialLang(window.location.search, savedLang()));

export function App() {
  // origen's sky and stars, as the server copied them (the browser never calls origen).
  useEffect(
    () =>
      startSkyFeed(
        shipSite.site.sky.files,
        shipSite.site.sky.browser_poll_minutes,
        useUi.getState().setSky,
        useUi.getState().setStars,
      ),
    [],
  );
  const lang = useUi((s) => s.lang);
  useEffect(() => {
    document.documentElement.lang = lang;
  }, [lang]);
  const m = useText();
  return (
    <main className="stage">
      {webgl ? (
        <ErrorBoundary fallback={<NoWebGL />}>
          <ShipCanvas data={shipSite} />
        </ErrorBoundary>
      ) : (
        <NoWebGL />
      )}
      <div className="top">
        <Hud />
        {webgl && <ViewControls />}
      </div>
      <Settings />
      {webgl && <ShipHint />}
      <Warp />
      <div className="brand">
        <h1>pietri.dev</h1>
        <p>{m.brand.tagline}</p>
      </div>
      <BodyCard data={shipSite} />
    </main>
  );
}
