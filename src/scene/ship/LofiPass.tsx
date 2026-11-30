import { useFrame, useThree } from '@react-three/fiber';
import { useEffect, useMemo } from 'react';
import {
  BufferAttribute,
  BufferGeometry,
  Color,
  DepthTexture,
  HalfFloatType,
  LinearFilter,
  Mesh,
  OrthographicCamera,
  Scene,
  ShaderMaterial,
  Vector2,
  Vector3,
  WebGLRenderTarget,
  type PerspectiveCamera,
} from 'three';
import type { ShipSite } from '../../ship/types';
import { renderClock } from '../clock';
import { shipShared } from './shipShared';

const MAX_PALETTE = 48;

/** What changes every frame: the picture's size, the camera's depth range and the clock. */
const passU = {
  uSize: { value: new Vector2(4, 4) },
  uNear: { value: 0.1 },
  uFar: { value: 100 },
  uTime: { value: 0 },
};

const vertex = /* glsl */ `
varying vec2 vUv;
void main() {
  vUv = position.xy * 0.5 + 0.5;
  gl_Position = vec4(position.xy, 0.0, 1.0);
}
`;

const fragment = /* glsl */ `
#include <packing>
#define MAX_PALETTE ${MAX_PALETTE}
uniform sampler2D uMap;
uniform sampler2D uDepth;
uniform vec2 uSize;
uniform float uNear;
uniform float uFar;
uniform float uTime;
uniform vec3 uPal[MAX_PALETTE];
uniform int uCount;
uniform float uMix;
uniform float uGlow;
uniform float uGlowRadius;
uniform float uThreshold;
uniform vec3 uShadow;
uniform float uLift;
uniform float uGrain;
uniform float uVignette;
uniform float uInkDepth;
uniform float uInkK;
uniform vec3 uInk;
varying vec2 vUv;

float viewDepth(vec2 uv) {
  return -perspectiveDepthToViewZ(texture2D(uDepth, uv).x, uNear, uFar);
}

// Only the cabin glows: stars and planets past the glass stay crisp points (marcos, 2026-11-30:
// with bigger stars the glow's ring of taps looked odd round them).
vec3 bright(vec2 uv) {
  float inside = 1.0 - smoothstep(8.0, 12.0, viewDepth(uv));
  return max(texture2D(uMap, uv).rgb - uThreshold, 0.0) * inside;
}

void main() {
  vec2 o = 1.0 / uSize;
  vec3 c = texture2D(uMap, vUv).rgb;
  // A soft glow round the neon, the screens and the bright stars (two rings of taps).
  vec3 glow = vec3(0.0);
  for (int k = 0; k < 12; k++) {
    float a = float(k) * 0.5236;
    float r = uGlowRadius * (k - (k / 2) * 2 == 0 ? 1.0 : 2.2);
    glow += bright(vUv + vec2(cos(a), sin(a)) * r * o);
  }
  c += glow / 12.0 * uGlow;
  // A gentle roll-off, then the screen's colours.
  c = c / (1.0 + c * 0.35);
  c = sRGBTransferOETF(vec4(clamp(c, 0.0, 1.0), 1.0)).rgb;
  // Lo-fi grading: blacks lifted towards violet, a soft pull to the reference's colours.
  c = mix(uShadow, vec3(1.0), c) * uLift + c * (1.0 - uLift);
  vec3 best = c;
  float bestD = 1e9;
  for (int k = 0; k < MAX_PALETTE; k++) {
    if (k >= uCount) break;
    vec3 d = (c - uPal[k]) * vec3(0.8, 1.0, 0.7);
    float dd = dot(d, d);
    if (dd < bestD) { bestD = dd; best = uPal[k]; }
  }
  c = mix(c, best, uMix);
  // Soft ink where the depth jumps: the silhouettes, drawn thin like a pen line.
  float here = viewDepth(vUv);
  float far = max(max(viewDepth(vUv + vec2(o.x, 0.0)), viewDepth(vUv - vec2(o.x, 0.0))),
                  max(viewDepth(vUv + vec2(0.0, o.y)), viewDepth(vUv - vec2(0.0, o.y))));
  if (far > here * (1.0 + uInkDepth) + 0.03) c = mix(c, uInk, uInkK);
  // Vignette and film grain.
  vec2 v = vUv - 0.5;
  c *= 1.0 - uVignette * smoothstep(0.25, 0.85, length(v * vec2(1.1, 1.3)));
  float n = fract(sin(dot(gl_FragCoord.xy + fract(uTime * 7.13) * 91.0, vec2(12.9898, 78.233))) * 43758.5453);
  c += (n - 0.5) * uGrain;
  gl_FragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}
`;

/** Colours as raw sRGB triples (the pass grades encoded colours). */
const rawColor = (hex: string) => {
  const c = new Color().setStyle(hex, 'srgb-linear');
  return new Vector3(c.r, c.g, c.b);
};

function paletteValues(hexes: readonly string[]): Vector3[] {
  const out = hexes.slice(0, MAX_PALETTE).map(rawColor);
  while (out.length < MAX_PALETTE) out.push(new Vector3());
  return out;
}

/**
 * The lo-fi look inside the ship (marcos, 2026-11-30: "quiero que sea lofi el estilo, no pixel
 * art"): while the visitor is inside, the scene is drawn into a picture a little smaller than
 * the screen and laid over it softly, with a glow round everything bright, the blacks lifted
 * towards violet, a gentle pull to the reference's colours, thin ink on the silhouettes, a
 * vignette and film grain. On the island it draws as before. It takes over the frame
 * (priority 1), so it runs after every other per-frame callback.
 */
export function LofiPass({ data }: { data: ShipSite }) {
  const look = data.ship.lofi;
  const size = useThree((s) => s.size);
  const target = useMemo(() => {
    const t = new WebGLRenderTarget(4, 4, {
      type: HalfFloatType,
      minFilter: LinearFilter,
      magFilter: LinearFilter,
      depthBuffer: true,
    });
    t.depthTexture = new DepthTexture(4, 4);
    return t;
  }, []);
  const quad = useMemo(() => {
    const g = new BufferGeometry();
    g.setAttribute(
      'position',
      new BufferAttribute(new Float32Array([-1, -1, 0, 3, -1, 0, -1, 3, 0]), 3),
    );
    const material = new ShaderMaterial({
      vertexShader: vertex,
      fragmentShader: fragment,
      uniforms: {
        uMap: { value: target.texture },
        uDepth: { value: target.depthTexture },
        ...passU,
        uPal: { value: paletteValues(look.palette) },
        uCount: { value: Math.min(look.palette.length, MAX_PALETTE) },
        uMix: { value: look.palette_mix },
        uGlow: { value: look.glow },
        uGlowRadius: { value: look.glow_px },
        uThreshold: { value: look.glow_threshold },
        uShadow: { value: rawColor(look.shadow) },
        uLift: { value: look.lift },
        uGrain: { value: look.grain },
        uVignette: { value: look.vignette },
        uInkDepth: { value: look.ink_depth },
        uInkK: { value: look.ink_strength },
        uInk: { value: rawColor(look.ink) },
      },
      depthTest: false,
      depthWrite: false,
      toneMapped: false,
    });
    const mesh = new Mesh(g, material);
    mesh.frustumCulled = false;
    const scene = new Scene();
    scene.add(mesh);
    return { scene, camera: new OrthographicCamera(-1, 1, 1, -1, 0, 1), material, geometry: g };
  }, [target, look]);
  useEffect(
    () => () => {
      target.depthTexture?.dispose();
      target.dispose();
      quad.material.dispose();
      quad.geometry.dispose();
    },
    [target, quad],
  );

  useFrame((state) => {
    const { gl, scene, camera } = state;
    if (!shipShared.on) {
      gl.render(scene, camera);
      return;
    }
    const dpr = gl.getPixelRatio();
    const w = Math.max(1, Math.round(size.width * dpr * look.scale));
    const h = Math.max(1, Math.round(size.height * dpr * look.scale));
    if (target.width !== w || target.height !== h) target.setSize(w, h);
    gl.setRenderTarget(target);
    gl.render(scene, camera);
    gl.setRenderTarget(null);
    passU.uSize.value.set(w, h);
    const cam = camera as PerspectiveCamera;
    passU.uNear.value = cam.near;
    passU.uFar.value = cam.far;
    passU.uTime.value = renderClock.t;
    gl.render(quad.scene, quad.camera);
  }, 1);

  return null;
}
