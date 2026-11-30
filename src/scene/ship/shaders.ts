/**
 * The cabin's one material (marcos, 2026-11-30, after his lo-fi reference): every box
 * carries its colour, glow and pattern per vertex, so the whole room is one draw call. Light
 * comes from the cabin's own six lights (neon tubes, screens, the bedside lamp, the portal and
 * space through the window), never the island's sun, in a few flat toon bands. marcos's Gemini
 * tiles cover the walls, ceiling, floor and furniture metal; his painted fronts sit on the
 * drawers, the kitchen and the bed; the screens are drawn here.
 */

export const MAX_SHIP_LIGHTS = 6;

export const cabinVertex = /* glsl */ `
uniform mat4 uToRoom;
attribute vec3 aColor;
attribute float aGlow;
attribute float aPattern;
attribute float aTex;
attribute vec4 aFront;
varying vec3 vColor;
varying float vGlow;
varying float vPattern;
varying float vTex;
varying vec4 vFront;
varying vec3 vWorld;
varying vec3 vNormal;
varying vec3 vRoom;
varying vec3 vRoomNormal;
varying vec2 vUv;

void main() {
  vec4 w = modelMatrix * vec4(position, 1.0);
  vWorld = w.xyz;
  vNormal = normalize(mat3(modelMatrix) * normal);
  vRoom = (uToRoom * w).xyz;
  vRoomNormal = normalize(mat3(uToRoom) * vNormal);
  vColor = aColor;
  vGlow = aGlow;
  vPattern = aPattern;
  vTex = aTex;
  vFront = aFront;
  vUv = uv;
  gl_Position = projectionMatrix * viewMatrix * w;
}
`;

export const cabinFragment = /* glsl */ `
#define LIGHTS ${MAX_SHIP_LIGHTS}
uniform vec3 uLightPos[LIGHTS];
uniform vec3 uLightColor[LIGHTS];
uniform float uLightReach[LIGHTS];
uniform vec3 uAmbient;
uniform float uBands;
uniform float uTime;
uniform sampler2D uTex0;
uniform sampler2D uTex1;
uniform sampler2D uTex2;
uniform sampler2D uTex3;
uniform vec2 uTile[4];
uniform vec4 uTint;
uniform sampler2D uFronts;
varying vec3 vColor;
varying float vGlow;
varying float vPattern;
varying float vTex;
varying vec4 vFront;
varying vec3 vWorld;
varying vec3 vNormal;
varying vec3 vRoom;
varying vec3 vRoomNormal;
varying vec2 vUv;

float hash1(float x) { return fract(sin(x * 91.3458) * 47453.5453); }

/** The face's own 2D coordinates in room metres (up is up on walls). */
vec2 faceCoords() {
  vec3 n = abs(vRoomNormal);
  if (n.y > 0.5) return vRoom.xz;
  if (n.x > 0.5) return vec2(vRoom.z * sign(vRoomNormal.x), vRoom.y);
  return vec2(-vRoom.x * sign(vRoomNormal.z), vRoom.y);
}

/** marcos's tiled pictures: shown as they are, or their detail in the material's colour. */
vec3 tiled(int i, vec3 c) {
  vec2 p = faceCoords() / uTile[i];
  vec3 t;
  vec3 mean;
  if (i == 0) { t = texture2D(uTex0, p).rgb; mean = texture2D(uTex0, p, 12.0).rgb; }
  else if (i == 1) { t = texture2D(uTex1, p).rgb; mean = texture2D(uTex1, p, 12.0).rgb; }
  else if (i == 2) { t = texture2D(uTex2, p).rgb; mean = texture2D(uTex2, p, 12.0).rgb; }
  else { t = texture2D(uTex3, p).rgb; mean = texture2D(uTex3, p, 12.0).rgb; }
  return mix(t, c * t / max(mean, vec3(0.03)), uTint[i]);
}

/** A screen: rows of interface blocks and a soft scan line moving down. */
vec3 screen(vec3 c) {
  vec2 uv = vUv;
  float rows = 9.0;
  float r = floor(uv.y * rows);
  float len = 0.25 + 0.6 * hash1(r + floor(uTime * 0.25) * 0.37 + vRoom.x * 3.1);
  float inRow = step(0.25, fract(uv.y * rows)) * step(fract(uv.y * rows), 0.8);
  float bar = inRow * step(0.08, uv.x) * step(uv.x, 0.08 + len);
  float frame = 1.0 - step(0.03, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)));
  float scan = smoothstep(0.0, 0.04, abs(fract(uv.y - uTime * 0.15) - 0.5));
  vec3 dark = c * 0.35;
  vec3 col = mix(dark, c * 1.4 + 0.05, max(bar * 0.9, frame));
  return col * (0.85 + 0.15 * scan);
}

void main() {
  vec3 base = vColor;
  int tex = int(vTex + 0.5);
  if (tex > 0) base = tiled(tex - 1, base);
  if (vPattern > 0.5) base = screen(base);
  // A painted front (the desk's drawers, the kitchen...) over the face turned to the room.
  if (vFront.z > vFront.x) {
    vec4 f = texture2D(uFronts, mix(vFront.xy, vFront.zw, vUv));
    base = mix(base, f.rgb, f.a);
  }

  vec3 n = normalize(vNormal);
  vec3 lit = uAmbient;
  for (int i = 0; i < LIGHTS; i++) {
    vec3 l = uLightPos[i] - vWorld;
    float d = length(l);
    float att = clamp(1.0 - d / uLightReach[i], 0.0, 1.0);
    att *= att;
    float ndl = max(dot(n, l / max(d, 1e-4)), 0.0) * 0.7 + 0.3;
    lit += uLightColor[i] * att * ndl;
  }
  // Flat toon bands that keep the light's hue.
  float lum = dot(lit, vec3(0.3, 0.59, 0.11));
  float q = max(ceil(lum * uBands) / uBands, 0.5 / uBands);
  lit *= q / max(lum, 1e-4);
  vec3 col = base * lit + base * vGlow;
  gl_FragColor = vec4(col, 1.0);
  #include <colorspace_fragment>
}
`;

/** The ink hull: the boxes a little bigger, drawn from behind in the ink colour. */
export const inkVertex = /* glsl */ `
void main() {
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}
`;

export const inkFragment = /* glsl */ `
uniform vec3 uInk;
void main() {
  gl_FragColor = vec4(uInk, 1.0);
  #include <colorspace_fragment>
}
`;

/** The window glass: clear, with a faint sheen at its edges. */
export const glassVertex = /* glsl */ `
varying vec2 vUv;
void main() {
  vUv = uv;
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}
`;

export const glassFragment = /* glsl */ `
uniform vec3 uTint;
varying vec2 vUv;
void main() {
  // Clean glass, only a faint sheen at its edges, so space reads clearly through it
  // (marcos, 2026-11-30: "sacale un poco de blur al vidrio.. hacelo mas limpio").
  float edge = 1.0 - smoothstep(0.0, 0.03, min(min(vUv.x, 1.0 - vUv.x), min(vUv.y, 1.0 - vUv.y)));
  gl_FragColor = vec4(uTint, edge * 0.02);
  #include <colorspace_fragment>
}
`;
