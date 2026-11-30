import { PerspectiveCamera } from '@react-three/drei';
import { useFrame, useThree } from '@react-three/fiber';
import { useEffect, useMemo, useRef } from 'react';
import {
  Euler,
  Quaternion,
  Vector3,
  type PerspectiveCamera as ThreePerspectiveCamera,
} from 'three';
import { useUi } from '../../state/store';
import {
  lookDragged,
  lookKeyed,
  lookSettled,
  lookZoomed,
  shipPlace,
  shipTurned,
  startLook,
  stepLook,
  windowUnder,
  type ShipLook,
} from '../../ship/ship';
import type { ShipSite } from '../../ship/types';
import { pinchFactor, prefersReducedMotion } from '../pointer';
import { shipShared } from './shipShared';

const WHEEL_STEP = 1.12;
/** A quarter of a quarter turn of the ship per Shift + arrow. */
const SHIP_KEY_RAD = Math.PI / 12;

interface ShipRigState {
  goal: ShipLook;
  cur: ShipLook;
  turnGoal: Quaternion;
  turnCur: Quaternion;
  published: boolean;
}

/** Writes the settled look on the document, for tests and debugging. */
function publish(l: ShipLook, turn: Quaternion) {
  const d = document.documentElement.dataset;
  d.camera = 'still';
  d.cameraMode = 'ship';
  d.shipYaw = l.yaw.toFixed(2);
  d.shipPitch = l.pitch.toFixed(2);
  d.cameraFov = l.fov.toFixed(0);
  d.shipTurned = turn.angleTo(new Quaternion()) > 0.01 ? 'yes' : 'no';
}

/**
 * The camera inside the ship (marcos, 2026-11-30): it stands in the middle of the cabin. One
 * finger or the mouse turns the head (all four walls), the arrows turn a quarter to the next
 * wall; the wheel or a pinch zooms out of the window; a drag that starts on a window, the right
 * button or two fingers turn the whole ship, so real space slides past the windows; the home button (or the heading button)
 * brings the ship and the head back to the first view, the island in the big window.
 */
export function ShipRig({ data }: { data: ShipSite }) {
  const ship = data.ship;
  const camRef = useRef<ThreePerspectiveCamera>(null);
  const element = useThree((s) => s.gl.domElement);
  const width = useThree((s) => s.size.width);
  const height = useThree((s) => s.size.height);
  const reduced = useMemo(() => prefersReducedMotion(), []);
  const place = useMemo(() => shipPlace(ship, data.site.island.radius_m), [ship, data]);
  const base = useMemo(
    () => new Quaternion().setFromAxisAngle(new Vector3(0, 1, 0), place.yaw),
    [place],
  );
  const rig = useRef<ShipRigState | null>(null);
  rig.current ??= {
    goal: startLook(ship),
    cur: startLook(ship),
    turnGoal: new Quaternion(),
    turnCur: new Quaternion(),
    published: false,
  };

  /** Tells the zoom indicator the field of view: 100 % is the opening one. */
  const gauge = useMemo(
    () => () => {
      const [lo, mid, hi] = ship.look.fov_deg;
      useUi.getState().setZoom({ at: mid / rig.current!.goal.fov, min: mid / hi, max: mid / lo });
    },
    [ship],
  );
  const moved = useMemo(
    () => () => {
      const r = rig.current!;
      if (r.published) document.documentElement.dataset.camera = 'moving';
      r.published = false;
    },
    [],
  );
  const home = useMemo(
    () => () => {
      const r = rig.current!;
      r.goal = { ...startLook(ship), fov: r.goal.fov };
      r.turnGoal.identity();
      moved();
    },
    [ship, moved],
  );

  // The first view on arriving: the island in the big window.
  useEffect(() => {
    const d = document.documentElement.dataset;
    d.scene = 'ship';
    const r = rig.current!;
    r.goal = startLook(ship);
    r.cur = startLook(ship);
    r.turnGoal.identity();
    r.turnCur.identity();
    r.published = false;
    d.camera = 'moving';
    gauge();
  }, [ship, gauge]);

  // The home and zoom buttons, and the heading button.
  useEffect(
    () =>
      useUi.subscribe((s, prev) => {
        if (s.warp) return;
        const r = rig.current!;
        if (s.shipCommand && s.shipCommand !== prev.shipCommand) home();
        const c = s.cameraCommand;
        if (!c || c === prev.cameraCommand) return;
        if (c.kind === 'home' || c.kind === 'map') home();
        else r.goal = lookZoomed(ship, r.goal, c.kind === 'in' ? 1.18 : 1 / 1.18);
        moved();
        gauge();
      }),
    [ship, home, moved, gauge],
  );

  // Pointer, wheel and keyboard.
  useEffect(() => {
    const r = rig.current!;
    const pointers = new Map<number, { x: number; y: number }>();
    let drag: {
      x: number;
      y: number;
      look: ShipLook;
      turn: boolean;
      q: [number, number, number, number];
    } | null = null;
    let pinch: {
      distance: number;
      look: ShipLook;
      mid: { x: number; y: number };
      q: [number, number, number, number];
    } | null = null;
    /** Leaving through the portal, the ship takes no more input. */
    const isIn = () => useUi.getState().warp === null;
    const quat = (q: Quaternion): [number, number, number, number] => [q.x, q.y, q.z, q.w];
    const spread = () => {
      const [a, b] = [...pointers.values()];
      return a && b ? Math.hypot(a.x - b.x, a.y - b.y) : 0;
    };
    const middle = () => {
      const [a, b] = [...pointers.values()];
      return a && b ? { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 } : { x: 0, y: 0 };
    };
    const overWindow = (e: PointerEvent) => {
      const b = element.getBoundingClientRect();
      if (b.width < 1 || b.height < 1) return false;
      const x = ((e.clientX - b.left) / b.width) * 2 - 1;
      const y = 1 - ((e.clientY - b.top) / b.height) * 2;
      return windowUnder(ship, r.cur, x, y, b.width / b.height) !== null;
    };
    const down = (e: PointerEvent) => {
      if (!isIn()) return;
      pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
      if (pointers.size === 1)
        drag = {
          x: e.clientX,
          y: e.clientY,
          look: r.goal,
          // The right button, or a drag that starts on a window, turns the whole ship.
          turn: e.button === 2 || overWindow(e),
          q: quat(r.turnGoal),
        };
      if (pointers.size === 2) {
        drag = null;
        pinch = { distance: spread(), look: r.goal, mid: middle(), q: quat(r.turnGoal) };
      }
    };
    const move = (e: PointerEvent) => {
      if (!isIn() || !pointers.has(e.pointerId)) return;
      pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
      if (pinch) {
        // Two fingers: spreading zooms, moving together turns the ship.
        const m = middle();
        r.goal = lookZoomed(ship, pinch.look, pinchFactor(pinch.distance, spread()));
        r.turnGoal.set(
          ...shipTurned(ship, pinch.q, r.goal.yaw, m.x - pinch.mid.x, m.y - pinch.mid.y),
        );
        moved();
        gauge();
      } else if (drag) {
        const dx = e.clientX - drag.x;
        const dy = e.clientY - drag.y;
        if (Math.hypot(dx, dy) > 4) element.style.cursor = 'grabbing';
        if (drag.turn) r.turnGoal.set(...shipTurned(ship, drag.q, r.goal.yaw, dx, dy));
        else r.goal = lookDragged(ship, drag.look, dx, dy);
        moved();
      }
    };
    const up = (e: PointerEvent) => {
      pointers.delete(e.pointerId);
      if (pointers.size < 2) pinch = null;
      if (pointers.size === 0) {
        drag = null;
        element.style.cursor = '';
      } else if (pointers.size === 1) {
        const [p] = [...pointers.values()];
        drag = { x: p!.x, y: p!.y, look: r.goal, turn: false, q: quat(r.turnGoal) };
      }
    };
    const hover = (e: PointerEvent) => {
      // An open hand over the windows: they can be dragged to turn the ship.
      if (!isIn() || pointers.size > 0) return;
      const c = element.style.cursor;
      if (overWindow(e)) {
        if (c === '') element.style.cursor = 'grab';
      } else if (c === 'grab') element.style.cursor = '';
    };
    const menu = (e: MouseEvent) => {
      // The right button turns the ship: no browser menu over the canvas.
      if (isIn() && e.target === element) e.preventDefault();
    };
    const wheel = (e: WheelEvent) => {
      if (!isIn() || e.target !== element) return;
      e.preventDefault();
      const steps = Math.max(-3, Math.min(3, -e.deltaY / (e.deltaMode === 1 ? 3 : 100)));
      r.goal = lookZoomed(ship, r.goal, WHEEL_STEP ** steps);
      moved();
      gauge();
    };
    const key = (e: KeyboardEvent) => {
      if (!isIn() || e.altKey || e.ctrlKey || e.metaKey) return;
      const t = e.target as HTMLElement | null;
      if (t && (t.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName))) return;
      const arrows: Record<string, 'left' | 'right' | 'up' | 'down'> = {
        ArrowLeft: 'left',
        ArrowRight: 'right',
        ArrowUp: 'up',
        ArrowDown: 'down',
      };
      const a = arrows[e.key];
      if (a) {
        e.preventDefault();
        if (e.shiftKey) {
          // Shift and the arrows turn the ship a little.
          const px = SHIP_KEY_RAD / ship.look.ship_drag_rad_px;
          const dx = a === 'left' ? px : a === 'right' ? -px : 0;
          const dy = a === 'up' ? px : a === 'down' ? -px : 0;
          r.turnGoal.set(...shipTurned(ship, quat(r.turnGoal), r.goal.yaw, dx, dy));
        } else r.goal = lookKeyed(ship, r.goal, a);
        moved();
        return;
      }
      if (e.key === '+' || e.key === '=' || e.key === '-') {
        e.preventDefault();
        r.goal = lookZoomed(ship, r.goal, e.key === '-' ? 1 / 1.18 : 1.18);
        moved();
        gauge();
      }
    };
    element.addEventListener('pointerdown', down);
    element.addEventListener('pointermove', hover);
    element.addEventListener('contextmenu', menu);
    window.addEventListener('pointermove', move);
    window.addEventListener('pointerup', up);
    window.addEventListener('pointercancel', up);
    window.addEventListener('wheel', wheel, { passive: false });
    window.addEventListener('keydown', key);
    return () => {
      element.removeEventListener('pointerdown', down);
      element.removeEventListener('pointermove', hover);
      element.removeEventListener('contextmenu', menu);
      window.removeEventListener('pointermove', move);
      window.removeEventListener('pointerup', up);
      window.removeEventListener('pointercancel', up);
      window.removeEventListener('wheel', wheel);
      window.removeEventListener('keydown', key);
    };
  }, [element, ship, moved, gauge]);

  const tmp = useMemo(
    () => ({ head: new Quaternion(), euler: new Euler(0, 0, 0, 'YXZ'), eye: new Vector3() }),
    [],
  );
  useFrame((_, dt) => {
    const cam = camRef.current;
    const r = rig.current;
    if (!cam || !r || !shipShared.on) return;
    const step = Math.min(dt, 0.1);
    r.cur = stepLook(ship, r.cur, r.goal, step, reduced);
    const turning = r.turnCur.angleTo(r.turnGoal) > 1e-4;
    if (reduced) r.turnCur.copy(r.turnGoal);
    else r.turnCur.slerp(r.turnGoal, 1 - Math.exp((-step * 3) / ship.look.turn_s));
    shipShared.at.set(...place.at);
    shipShared.turn.copy(base).multiply(r.turnCur);
    tmp.eye.set(0, ship.room.eye_m, 0).applyQuaternion(shipShared.turn).add(shipShared.at);
    cam.position.copy(tmp.eye);
    tmp.euler.set(r.cur.pitch, r.cur.yaw, 0);
    tmp.head.setFromEuler(tmp.euler);
    cam.quaternion.copy(shipShared.turn).multiply(tmp.head);
    if (Math.abs(cam.fov - r.cur.fov) > 1e-3) {
      cam.fov = r.cur.fov;
      cam.updateProjectionMatrix();
    }
    const still = lookSettled(r.cur, r.goal) && !turning;
    if (!still) moved();
    else if (!r.published) {
      publish(r.cur, r.turnCur);
      r.published = true;
    }
  });

  return (
    <PerspectiveCamera
      ref={camRef}
      makeDefault
      fov={ship.look.fov_deg[1]}
      aspect={width / Math.max(1, height)}
      near={0.03}
      far={8000}
    />
  );
}
