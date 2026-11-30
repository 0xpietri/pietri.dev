import { useEffect, useMemo, useState } from 'react';
import { fill } from '../i18n/text';
import { useText } from '../i18n/useText';
import { useUi, viewTime } from '../state/store';
import { compassIndex } from '../ship/compass';
import {
  distanceText,
  enuToWorld,
  moonPhase,
  neighbours,
  nextEvents,
  ringOnCard,
  skyAt,
  skyLook,
  toCardFrame,
  type BodyId,
  type Vec3,
} from '@origen/sky';
import { BodySphere, bodyThumbUrl } from '@origen/sky/three';
import type { ShipSite } from '../ship/types';

/**
 * The open sky body's card (spec §9): a turning painted sphere, what origen says about it right
 * now (where it is, how far, how bright, its phase, whether it moves backwards along the
 * ecliptic) and two buttons to the neighbours by ecliptic longitude. The astrology section is
 * reserved and empty until origen offers astrology (origen's spec §10). Escape or × closes it.
 */
export function BodyCard({ data }: { data: ShipSite }) {
  const m = useText();
  const intl = m.meta.intl;
  const num = (v: number, digits = 0) =>
    v.toLocaleString(intl, { minimumFractionDigits: digits, maximumFractionDigits: digits });
  const selected = useUi((s) => s.selectedBodyId);
  const file = useUi((s) => s.sky);
  const [, tick] = useState(0);
  const style = skyLook.bodies.find((b) => b.id === selected);

  useEffect(() => {
    if (!selected) return;
    const key = (e: KeyboardEvent) => {
      if (e.key === 'Escape') useUi.getState().selectBody(null);
    };
    const timer = window.setInterval(() => tick((n) => n + 1), 10_000);
    window.addEventListener('keydown', key);
    return () => {
      window.removeEventListener('keydown', key);
      window.clearInterval(timer);
    };
  }, [selected]);

  const at = viewTime();
  const minute = Math.floor(at / 60_000);
  const sky = file ? skyAt(file, at) : null;
  const body = sky && selected ? sky.bodies[selected] : null;
  const time = useMemo(
    () =>
      new Intl.DateTimeFormat(intl, {
        timeZone: data.site.time_zone,
        weekday: 'short',
        day: 'numeric',
        month: 'numeric',
        hour: '2-digit',
        minute: '2-digit',
        hourCycle: 'h23',
      }),
    [data, intl],
  );
  const clock = useMemo(
    () =>
      new Intl.DateTimeFormat(intl, {
        timeZone: data.site.time_zone,
        hour: '2-digit',
        minute: '2-digit',
        hourCycle: 'h23',
      }),
    [data, intl],
  );

  // The sphere is lit as the body is seen from the island, with the camera looking at it.
  const sphere = useMemo(() => {
    if (!body) return { light: [0.5, 0.3, 0.8] as Vec3, ring: null };
    const dir = enuToWorld(body.dir);
    const right: Vec3 = [-dir[2], 0, dir[0]];
    const flat = Math.hypot(right[0], right[2]) || 1;
    const r: Vec3 = [right[0] / flat, 0, right[2] / flat];
    const light = body.light_dir
      ? toCardFrame(enuToWorld(body.light_dir), dir, r)
      : ([0.4, 0.3, 0.86] as Vec3);
    const ring = body.ring_pole
      ? ringOnCard(toCardFrame(enuToWorld(body.ring_pole), dir, r))
      : null;
    return { light, ring };
    // Re-lit when the minute changes, not every render.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [selected, minute, file]);

  if (!selected || !style) {
    return <aside className="card body" aria-live="polite" aria-label={m.cards.body} hidden />;
  }
  const t = m.sky;
  const words = m.bodies[selected];
  const near = sky ? neighbours(sky, selected) : null;
  const name = (id: BodyId) => m.bodies[id].name;
  const facts: [string, string][] = [];
  if (body) {
    const where = { alt: num(body.alt_deg), dir: t.compass[compassIndex(body.az_deg)]! };
    facts.push([t.where, fill(body.alt_deg > 0 ? t.above : t.below, where)]);
    facts.push([t.distance, distanceText(body.distance_km, intl, t.au)]);
    if (body.magnitude !== null) facts.push([t.magnitude, num(body.magnitude, 1)]);
    if (selected === 'moon') {
      facts.push([
        t.phase,
        fill(t.phaseLine, {
          phase: t.phases[moonPhase(sky!.moon_phase_deg)],
          pct: num((body.illuminated_fraction ?? 0) * 100),
        }),
      ]);
    } else if (body.illuminated_fraction !== null) {
      facts.push([t.lit, `${num(body.illuminated_fraction * 100)} %`]);
    }
    if (selected !== 'sun' && selected !== 'moon')
      facts.push([t.motion, body.retrograde ? t.retrograde : t.direct]);
    if (body.ring_tilt_deg !== null)
      facts.push([t.rings, fill(t.ringsOpen, { deg: num(Math.abs(body.ring_tilt_deg), 1) })]);
    if (file && (selected === 'sun' || selected === 'moon')) {
      const when: Record<string, string> = { rise: t.rise, transit: t.transit, set: t.set };
      const ev = nextEvents(file, selected, at);
      if (ev.length)
        facts.push([
          t.next,
          ev.map((e) => `${when[e.kind]} ${clock.format(new Date(e.at))}`).join(' · '),
        ]);
    }
  }

  return (
    <aside className="card body" aria-live="polite" aria-label={m.cards.body}>
      <button
        type="button"
        className="close"
        aria-label={m.cards.close}
        onClick={() => useUi.getState().selectBody(null)}
      >
        ×
      </button>
      <p className="kind">{words.kind}</p>
      <h2>{words.name}</h2>
      <BodySphere id={selected} style={style} light={sphere.light} ring={sphere.ring} />
      <p>{words.line}</p>
      {body ? (
        <dl className="facts" data-testid="body-facts">
          {facts.map(([k, v]) => (
            <div key={k}>
              <dt>{k}</dt>
              <dd>{v}</dd>
            </div>
          ))}
        </dl>
      ) : (
        <p className="note">{t.waiting}</p>
      )}
      {selected === 'moon' && file && (
        <p className="quarters">
          {file.moon_phase.next
            .map((q) => `${t.phases[q.phase]} ${time.format(new Date(q.at))}`)
            .join(' · ')}
        </p>
      )}
      <section className="astro-slot" aria-label={t.astrology}>
        <h3>{t.astrology}</h3>
        <p>{t.astrologySoon}</p>
      </section>
      {near && (
        <nav className="body-nav" aria-label={t.neighbours}>
          <button type="button" onClick={() => useUi.getState().selectBody(near.prev)}>
            <span aria-hidden="true">←</span>
            <img src={bodyThumbUrl(near.prev)} alt="" width={36} height={36} />
            {name(near.prev)}
          </button>
          <button type="button" onClick={() => useUi.getState().selectBody(near.next)}>
            {name(near.next)}
            <img src={bodyThumbUrl(near.next)} alt="" width={36} height={36} />
            <span aria-hidden="true">→</span>
          </button>
        </nav>
      )}
      <p className="source">
        {t.data}{' '}
        <a href="https://origen.pietri.dev" target="_blank" rel="noreferrer">
          origen.pietri.dev
        </a>
        {file ? ` · ${file.engine.ephemeris ?? ''}` : ''}
      </p>
    </aside>
  );
}
