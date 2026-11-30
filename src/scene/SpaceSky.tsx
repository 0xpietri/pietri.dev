import { useFrame, useThree } from '@react-three/fiber';
import { useEffect, useMemo, useRef } from 'react';
import {
  BufferAttribute,
  BufferGeometry,
  Color,
  Matrix4,
  ShaderMaterial,
  Vector3,
  type Points,
} from 'three';
import { bodyScaleOf, skyAt, skyLook, sliderValue, type SkyNow } from '@origen/sky';
import {
  Bodies,
  screenVertex,
  setStarRotation,
  spaceFragment,
  starGeometry,
  starMaterial,
  starUniforms,
  tuneStars,
} from '@origen/sky/three';
import { useUi, viewTime } from '../state/store';
import type { ShipSite } from '../ship/types';
import { renderClock } from './clock';
import { shipShared } from './ship/shipShared';

const noRaycast = () => null;

/** The stars' uniforms: one sky per page, written every frame (read by the browser tests). */
export const stars = starUniforms();

/**
 * Space out of the ship's windows (marcos, 2026-11-30): deep violet with faint nebulae, origen's
 * real stars, and the Sun, the Moon and the planets hung round the cabin at their real
 * directions, all whole and sharp, by day too. Drawn by @origen/sky, the same as over the
 * island at unquillo.ar; this only aims it through the ship's camera.
 */
export function SpaceSky({ data }: { data: ShipSite }) {
  const sky = useUi((s) => s.sky);
  const starsFile = useUi((s) => s.stars);
  const dpr = useThree((s) => s.viewport.dpr);
  const look = skyLook.stars;
  const sizeK = sliderValue(
    useUi((s) => s.starSize),
    look.size_scale,
  );
  const glowK = sliderValue(
    useUi((s) => s.starGlow),
    look.glow_scale,
  );
  const scale = bodyScaleOf(useUi((s) => s.bodyScale));
  const space = data.ship.space;

  const spaceMaterial = useMemo(
    () =>
      new ShaderMaterial({
        vertexShader: screenVertex,
        fragmentShader: spaceFragment,
        uniforms: {
          uInvViewProj: { value: new Matrix4() },
          uDeep: { value: new Color(space.deep) },
          uMid: { value: new Color(space.mid) },
          uNeb: { value: space.nebula.map((c) => new Color(c)) },
          uNebK: { value: space.nebula_k },
        },
        depthTest: false,
        depthWrite: false,
        toneMapped: false,
      }),
    [space],
  );
  const triangle = useMemo(() => {
    const g = new BufferGeometry();
    g.setAttribute(
      'position',
      new BufferAttribute(new Float32Array([-1, -1, 0, 3, -1, 0, -1, 3, 0]), 3),
    );
    return g;
  }, []);
  const starMat = useMemo(() => starMaterial(stars), []);
  useEffect(() => tuneStars(stars, look, sizeK, glowK), [look, sizeK, glowK]);
  const starGeo = useMemo(
    () => (starsFile ? starGeometry(starsFile, look.max_vmag) : null),
    [starsFile, look],
  );
  useEffect(
    () => () => {
      spaceMaterial.dispose();
      starMat.dispose();
      triangle.dispose();
    },
    [spaceMaterial, starMat, triangle],
  );
  useEffect(() => () => starGeo?.dispose(), [starGeo]);

  const cache = useRef<{ sky: SkyNow | null; at: number }>({ sky: null, at: 0 });
  const centre = useMemo(() => new Vector3(), []);
  const tmp = useMemo(() => ({ view: new Matrix4(), vp: new Matrix4() }), []);
  const starsRef = useRef<Points>(null);

  useFrame((state) => {
    // The sky moves slowly: interpolate it about four times a second.
    const t = viewTime();
    const c = cache.current;
    if (!c.sky || Math.abs(t - c.at) > 250) {
      c.sky = sky ? skyAt(sky, t) : null;
      c.at = t;
    }
    // Directions only: the camera's turn without its place.
    const cam = state.camera;
    tmp.view.makeRotationFromQuaternion(cam.quaternion).invert();
    tmp.vp.multiplyMatrices(cam.projectionMatrix, tmp.view);
    (spaceMaterial.uniforms.uInvViewProj!.value as Matrix4).copy(tmp.vp).invert();
    stars.uViewProj.value.copy(tmp.vp);
    stars.uPx.value = dpr;
    stars.uTime.value = renderClock.t;
    // Always space: the stars are out by day too.
    stars.uStars.value = 1;
    if (c.sky) setStarRotation(stars, c.sky.stars_rotation);
    if (starsRef.current) starsRef.current.visible = c.sky !== null;
    centre.set(shipShared.at.x, shipShared.at.y + data.ship.room.eye_m, shipShared.at.z);
  });

  return (
    <group name="sky">
      <mesh
        name="space"
        geometry={triangle}
        material={spaceMaterial}
        frustumCulled={false}
        renderOrder={-100}
        raycast={noRaycast}
      />
      {starGeo && (
        <points
          ref={starsRef}
          name="stars"
          geometry={starGeo}
          material={starMat}
          frustumCulled={false}
          renderOrder={-99}
          raycast={noRaycast}
        />
      )}
      <Bodies
        now={() => cache.current.sky}
        centre={centre}
        scale={scale}
        seed={data.site.seed}
        time={() => renderClock.t}
        onSelect={(id) => useUi.getState().selectBody(id)}
      />
    </group>
  );
}
