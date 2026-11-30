import { useFrame, useLoader } from '@react-three/fiber';
import { useEffect, useMemo, useRef } from 'react';
import {
  BackSide,
  ClampToEdgeWrapping,
  Color,
  Mesh,
  MeshBasicMaterial,
  PlaneGeometry,
  RepeatWrapping,
  ShaderMaterial,
  SRGBColorSpace,
  TextureLoader,
  Vector2,
  Vector3,
  type Group,
  type Texture,
} from 'three';
import { useUi } from '../../state/store';
import { holeCentre } from '../../ship/ship';
import type { ShipSite } from '../../ship/types';
import { hoverCursor, prefersReducedMotion } from '../pointer';
import { swirlMaterial } from '../portalSwirl';
import { renderClock } from '../clock';
import { cabinGeometry, MAX_SHIP_TEXTURES, textureOrder } from './cabinGeometry';
import {
  cabinFragment,
  cabinVertex,
  glassFragment,
  glassVertex,
  inkFragment,
  inkVertex,
  MAX_SHIP_LIGHTS,
} from './shaders';
import { shipShared } from './shipShared';

const BASE = import.meta.env.BASE_URL;
const noRaycast = () => null;

/** The cabin's uniforms: one room, so one set, written every frame. */
const cabinU = {
  uToRoom: { value: shipShared.toRoom },
  uLightPos: { value: Array.from({ length: MAX_SHIP_LIGHTS }, () => new Vector3()) },
  uLightColor: { value: Array.from({ length: MAX_SHIP_LIGHTS }, () => new Vector3()) },
  uLightReach: { value: new Array<number>(MAX_SHIP_LIGHTS).fill(1) },
  uAmbient: { value: new Color() },
  uBands: { value: 3 },
  uTime: { value: 0 },
  uTex0: { value: null as Texture | null },
  uTex1: { value: null as Texture | null },
  uTex2: { value: null as Texture | null },
  uTex3: { value: null as Texture | null },
  uTile: { value: Array.from({ length: MAX_SHIP_TEXTURES }, () => new Vector2(1, 1)) },
  uTint: { value: [0, 0, 0, 0] as number[] },
  uFronts: { value: null as Texture | null },
};

/** marcos's pictures as the cabin wants them: sRGB, tiled or clamped. */
function prepared(t: Texture, tile: boolean): Texture {
  const c = t.clone();
  c.colorSpace = SRGBColorSpace;
  c.wrapS = c.wrapT = tile ? RepeatWrapping : ClampToEdgeWrapping;
  c.needsUpdate = true;
  return c;
}

/** A soft, slow, uneven flicker for a neon tube (0 steady, up to 1 dark). */
function flicker(t: number, i: number): number {
  const a = Math.sin(t * 1.7 + i * 2.1) * 0.5 + Math.sin(t * 4.3 + i * 5.7) * 0.3;
  // Now and then a short dip, as a real tube does.
  const dip = Math.max(0, Math.sin(t * 0.37 + i * 1.3) - 0.985) * 40;
  return Math.min(1, Math.max(0, 0.25 + 0.25 * a + dip));
}

/**
 * The ship's cabin (marcos, 2026-11-30): walls with the two windows and the portal, the bed,
 * the desk with its screens, the shelves, the kitchen and the little table, neon tubes that
 * flicker softly. Drawn only while the visitor is inside; it floats where `shipShared` says.
 * The portal's swirl takes the visitor back to the island.
 */
export function Cabin({ data }: { data: ShipSite }) {
  const ship = data.ship;
  const group = useRef<Group>(null);
  const reduced = useMemo(() => prefersReducedMotion(), []);
  const geo = useMemo(() => cabinGeometry(ship, data.site.seed), [ship, data]);
  const room = useMemo(
    () =>
      new ShaderMaterial({
        vertexShader: cabinVertex,
        fragmentShader: cabinFragment,
        uniforms: cabinU,
        toneMapped: false,
      }),
    [],
  );
  const ink = useMemo(
    () =>
      new ShaderMaterial({
        vertexShader: inkVertex,
        fragmentShader: inkFragment,
        uniforms: { uInk: { value: new Color(ship.lofi.ink) } },
        side: BackSide,
        toneMapped: false,
      }),
    [ship],
  );
  const glass = useMemo(
    () =>
      new ShaderMaterial({
        vertexShader: glassVertex,
        fragmentShader: glassFragment,
        uniforms: { uTint: { value: new Color('#b8fbff') } },
        transparent: true,
        depthWrite: false,
        toneMapped: false,
      }),
    [],
  );
  const order = useMemo(() => textureOrder(ship), [ship]);
  const files = useMemo(
    () => [
      ...order.map((k) => ship.textures[k]!.file),
      ship.fronts.file,
      ship.window_frame.file,
      ship.swirl,
      ...ship.props.map((p) => p.file),
    ],
    [ship, order],
  );
  const loaded = useLoader(
    TextureLoader,
    files.map((f) => `${BASE}${f}`),
  );
  const maps = useMemo(() => {
    const tiles = order.map((_, i) => prepared(loaded[i]!, true));
    const n = order.length;
    return {
      tiles,
      fronts: prepared(loaded[n]!, false),
      frame: prepared(loaded[n + 1]!, false),
      swirl: prepared(loaded[n + 2]!, false),
      props: ship.props.map((_, i) => prepared(loaded[n + 3 + i]!, false)),
    };
  }, [loaded, order, ship]);
  useEffect(() => {
    const keys = ['uTex0', 'uTex1', 'uTex2', 'uTex3'] as const;
    order.forEach((k, i) => {
      const t = ship.textures[k]!;
      cabinU[keys[i]!].value = maps.tiles[i]!;
      cabinU.uTile.value[i]!.set(t.tile_m[0], t.tile_m[1]);
      cabinU.uTint.value[i] = t.mode === 'tint' ? 1 : 0;
    });
    cabinU.uFronts.value = maps.fronts;
  }, [maps, order, ship]);
  const swirl = useMemo(() => swirlMaterial(data.site.portal.bright, maps.swirl), [data, maps]);
  const props = useMemo(
    () =>
      ship.props.map((p, i) => {
        const plane = new PlaneGeometry(p.size_m[0], p.size_m[1]);
        plane.translate(0, p.size_m[1] / 2, 0);
        const material = new MeshBasicMaterial({
          map: maps.props[i]!,
          alphaTest: 0.5,
          color: new Color(p.shade, p.shade, p.shade),
          toneMapped: false,
        });
        // Flat to its wall or desk when it says so, else turned to the middle of the room.
        const facing = { '+x': Math.PI / 2, '-x': -Math.PI / 2, '+z': 0, '-z': Math.PI };
        const rotY = p.facing ? facing[p.facing] : Math.atan2(-p.at[0], -p.at[2]);
        return { prop: p, plane, material, rotY };
      }),
    [ship, maps],
  );
  const frame = useMemo(
    () =>
      new MeshBasicMaterial({
        map: maps.frame,
        alphaTest: 0.5,
        toneMapped: false,
      }),
    [maps],
  );
  const holes = useMemo(
    () =>
      ship.room.holes.map((h) => {
        const { at, inward } = holeCentre(ship, h);
        const w = h.along[1] - h.along[0];
        const hh = h.y[1] - h.y[0];
        // marcos's painted frame, stretched so its glass fits the hole exactly.
        const [g0, g1, g2, g3] = ship.window_frame.glass;
        const fw = w / (g2 - g0);
        const fh = hh / (g3 - g1);
        const framePlane = new PlaneGeometry(fw, fh);
        framePlane.translate((0.5 - (g0 + g2) / 2) * fw, ((g1 + g3) / 2 - 0.5) * fh, 0);
        return {
          hole: h,
          at,
          rotY: Math.atan2(inward[0], inward[2]),
          inward,
          plane: new PlaneGeometry(w, hh),
          framePlane,
        };
      }),
    [ship],
  );
  useEffect(
    () => () => {
      geo.room.dispose();
      geo.ink.dispose();
      room.dispose();
      ink.dispose();
      glass.dispose();
      swirl.dispose();
      frame.dispose();
      for (const h of holes) {
        h.plane.dispose();
        h.framePlane.dispose();
      }
      for (const p of props) {
        p.plane.dispose();
        p.material.dispose();
      }
      for (const t of [...maps.tiles, maps.fronts, maps.frame, maps.swirl, ...maps.props])
        t.dispose();
    },
    [geo, room, ink, glass, swirl, holes, frame, maps, props],
  );

  const local = useMemo(() => new Vector3(), []);
  const lightColors = useMemo(() => ship.lights.map((l) => new Color(l.color)), [ship]);
  useFrame(() => {
    const g = group.current;
    if (!g) return;
    g.visible = shipShared.on;
    if (!shipShared.on) return;
    g.position.copy(shipShared.at);
    g.quaternion.copy(shipShared.turn);
    g.updateMatrixWorld();
    shipShared.toRoom.copy(g.matrixWorld).invert();
    const t = renderClock.t;
    cabinU.uTime.value = t;
    cabinU.uBands.value = ship.light.bands;
    cabinU.uAmbient.value.set(ship.light.ambient).multiplyScalar(ship.light.ambient_k);
    for (let i = 0; i < MAX_SHIP_LIGHTS; i++) {
      const l = ship.lights[i];
      const pos = cabinU.uLightPos.value[i]!;
      const col = cabinU.uLightColor.value[i]!;
      if (!l) {
        col.set(0, 0, 0);
        continue;
      }
      pos.copy(local.set(...l.at)).applyMatrix4(g.matrixWorld);
      const c = lightColors[i]!;
      const k = l.flicker === false || reduced ? 1 : 1 - ship.light.flicker * flicker(t, i);
      col.set(c.r, c.g, c.b).multiplyScalar(l.power * k);
      cabinU.uLightReach.value[i] = l.reach_m;
    }
  });

  return (
    <group ref={group} name="ship" visible={false}>
      <mesh name="ship-room" geometry={geo.room} material={room} raycast={noRaycast} />
      <mesh name="ship-ink" geometry={geo.ink} material={ink} raycast={noRaycast} />
      {props.map(({ prop, plane, material, rotY }) => (
        <mesh
          key={prop.id}
          name={`ship-${prop.id}`}
          geometry={plane}
          material={material}
          position={prop.at}
          rotation={[0, rotY, 0]}
          raycast={noRaycast}
        />
      ))}
      {holes.map(({ hole, at, rotY, inward, plane, framePlane }) =>
        hole.kind === 'window' ? (
          <group key={hole.id} rotation={[0, rotY, 0]} position={at}>
            <mesh
              name={`ship-${hole.id}-frame`}
              geometry={framePlane}
              material={frame}
              position={[0, 0, 0.025]}
              raycast={noRaycast}
            />
            <mesh
              name={`ship-${hole.id}`}
              geometry={plane}
              material={glass}
              position={[0, 0, 0.015]}
              renderOrder={10}
              raycast={noRaycast}
            />
          </group>
        ) : (
          <mesh
            key={hole.id}
            name="ship-portal"
            geometry={plane}
            material={swirl}
            position={[at[0] - inward[0] * 0.04, at[1], at[2] - inward[2] * 0.04]}
            rotation={[0, rotY, 0]}
            raycast={Mesh.prototype.raycast}
            onClick={(e) => {
              e.stopPropagation();
              useUi.getState().crossPortal();
            }}
            onPointerOver={(e) => hoverCursor(e, true)}
            onPointerOut={(e) => hoverCursor(e, false)}
          />
        ),
      )}
    </group>
  );
}
