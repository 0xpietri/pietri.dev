import { Color, DoubleSide, ShaderMaterial, type Texture } from 'three';

/** The swirl's clock, advanced by the canvas every frame. */
export const portalTime = { value: 0 };

/**
 * The portal's painted swirl turning in its mouth, the same look as the island's portal at
 * unquillo.ar (a copy: marcos, 2026-11-30, small pieces may be copied between the two sites).
 */
export function swirlMaterial(bright: string, map: Texture) {
  return new ShaderMaterial({
    uniforms: {
      uTime: portalTime,
      uMap: { value: map },
      uBright: { value: new Color(bright) },
    },
    vertexShader: `varying vec2 vUv;
void main() {
  vUv = uv;
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}`,
    fragmentShader: `uniform float uTime;
uniform sampler2D uMap;
uniform vec3 uBright;
varying vec2 vUv;
void main() {
  // The mouth is about twice as tall as wide: a round whirl in the middle of it.
  vec2 q = (vUv - 0.5) * vec2(0.5, 1.0);
  float r = length(q);
  float spin = uTime * (0.25 + 0.9 * exp(-r * 6.0));
  float c = cos(spin), s = sin(spin);
  vec2 p = vec2(q.x * c - q.y * s, q.x * s + q.y * c);
  float zoom = 0.62 + 0.04 * sin(uTime * 1.3);
  vec3 col = texture2D(uMap, p * zoom + 0.5).rgb;
  float heart = smoothstep(0.16, 0.0, r) * (0.55 + 0.25 * sin(uTime * 2.6));
  col = mix(col, uBright, heart);
  gl_FragColor = vec4(col * 1.15, 1.0);
}`,
    side: DoubleSide,
    toneMapped: false,
  });
}
