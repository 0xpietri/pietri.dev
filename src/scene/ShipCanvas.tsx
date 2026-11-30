import { Canvas, useFrame } from '@react-three/fiber';
import { Suspense, useRef } from 'react';
import { pickBody } from '@origen/sky';
import { useText } from '../i18n/useText';
import { useUi } from '../state/store';
import type { ShipSite } from '../ship/types';
import { NoWebGL } from '../ui/NoWebGL';
import { ClockDriver } from './clock';
import { IslandPicture } from './IslandPicture';
import { portalTime } from './portalSwirl';
import { Cabin } from './ship/Cabin';
import { LofiPass } from './ship/LofiPass';
import { ShipRig } from './ship/ShipRig';
import { SpaceSky } from './SpaceSky';

/** Marks the document once the first frame is drawn, so tests and the fallback know. */
function ReadyFlag() {
  const done = useRef(false);
  useFrame(() => {
    if (done.current) return;
    done.current = true;
    document.documentElement.dataset.ship = 'ready';
  });
  return null;
}

/** The portal's swirl turns with the page's clock. */
function SwirlClock() {
  useFrame((state) => {
    portalTime.value = state.clock.elapsedTime;
  });
  return null;
}

/**
 * The ship (marcos, 2026-11-30): the cabin, space with origen's real sky, the island as a still
 * picture through the big window, and the lo-fi look over all of it. A tap on space opens the
 * body under it, or closes its card.
 */
export function ShipCanvas({ data }: { data: ShipSite }) {
  const m = useText();
  return (
    <Canvas
      dpr={[1, 2]}
      gl={{ antialias: true, alpha: false }}
      aria-label={m.brand.ship}
      fallback={<NoWebGL />}
      onPointerMissed={(e) => {
        if (e.type !== 'click') return;
        const r = (e.target as HTMLElement | null)?.closest('canvas')?.getBoundingClientRect();
        const body = r ? pickBody(e.clientX - r.left, e.clientY - r.top) : null;
        useUi.getState().selectBody(body);
      }}
    >
      <ClockDriver />
      <SwirlClock />
      <ShipRig data={data} />
      <SpaceSky data={data} />
      <Suspense fallback={null}>
        <IslandPicture data={data} />
      </Suspense>
      <Suspense fallback={null}>
        <Cabin data={data} />
      </Suspense>
      <LofiPass data={data} />
      <ReadyFlag />
    </Canvas>
  );
}
