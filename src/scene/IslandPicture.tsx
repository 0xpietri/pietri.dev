import { useLoader } from '@react-three/fiber';
import { useEffect, useMemo } from 'react';
import { MeshBasicMaterial, PlaneGeometry, SRGBColorSpace, TextureLoader, Vector3 } from 'three';
import type { ShipSite } from '../ship/types';

const noRaycast = () => null;

/** How big the picture stands at its target to fill its field of view from the eye, metres. */
export function pictureSize(island: ShipSite['site']['island']): number {
  const [ex, ey, ez] = island.eye;
  const [tx, ty, tz] = island.target;
  const d = Math.hypot(tx - ex, ty - ey, tz - ez);
  return 2 * d * Math.tan(((island.fov_deg / 2) * Math.PI) / 180);
}

/**
 * The island through the big window (marcos, 2026-11-30): a still picture of it, rendered by
 * unquillo.ar from the ship's own eye (scripts/island-picture.mjs there), standing where the
 * island is and facing the eye. The ship only turns round its eye, so it lines up from every
 * heading.
 */
export function IslandPicture({ data }: { data: ShipSite }) {
  const island = data.site.island;
  const map = useLoader(TextureLoader, `${import.meta.env.BASE_URL}${island.picture}`);
  const size = pictureSize(island);
  const plane = useMemo(() => new PlaneGeometry(size, size), [size]);
  const material = useMemo(() => {
    const t = map.clone();
    t.colorSpace = SRGBColorSpace;
    t.needsUpdate = true;
    return new MeshBasicMaterial({ map: t, transparent: true, alphaTest: 0.02, toneMapped: false });
  }, [map]);
  useEffect(
    () => () => {
      plane.dispose();
      material.map?.dispose();
      material.dispose();
    },
    [plane, material],
  );
  const eye = useMemo(() => new Vector3(...island.eye), [island]);
  return (
    <mesh
      name="island-picture"
      geometry={plane}
      material={material}
      position={island.target}
      onUpdate={(m) => m.lookAt(eye)}
      raycast={noRaycast}
    />
  );
}
