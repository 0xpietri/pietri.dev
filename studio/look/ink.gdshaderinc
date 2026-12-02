// Shared by the room's shaders: value noise in world space and a hand-drawn ink line
// (marcos, 2026-12-01: joints "con trazo un poquito irregular", like the reference's pencil and
// ink drawing).

float ink_hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float ink_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = 0.0;
	for (int k = 0; k < 8; k++) {
		vec3 o = vec3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1));
		vec3 w = mix(1.0 - f, f, o);
		n += ink_hash(i + o) * w.x * w.y * w.z;
	}
	return n;
}

float ink_fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * ink_noise(p);
		p = p * 2.07 + 3.1;
		a *= 0.5;
	}
	return s;
}

// How much ink covers a point `across` metres from a straight joint, `along` metres down it,
// using an explicit continuous screen-space derivative `aa` (essential when `across` is wrapped
// via `fract`/`floor`, where `fwidth(across)` spikes into a dotted artifact at wrap midpoints).
// The stroke drifts a little off the joint, swells and thins like a pen under changing pressure,
// and goes paler in places (by up to `fade`). `key` tells strokes apart. Returns x: ink, y: a faint lighter edge
// on one side of the stroke.
vec2 ink_line_aa(float across, float along, float aa, float width, float wobble, float fade, float key) {
	vec3 k = vec3(key * 7.31, key * 3.17, 0.0);
	float drift = (ink_noise(k + vec3(along * 1.7, 0.0, 0.0)) - 0.5) * 2.0 * wobble
		+ (ink_noise(k + vec3(along * 9.0, 5.0, 0.0)) - 0.5) * wobble * 0.6;
	float w = width * (0.55 + 0.9 * ink_noise(k + vec3(along * 4.3, 11.0, 0.0)));
	float pale = mix(1.0 - fade, 1.0, smoothstep(0.2, 0.55, ink_noise(k + vec3(along * 2.2, 23.0, 0.0))));
	float d = across - drift;
	float safe_aa = max(aa, 1e-5);
	float core = 1.0 - smoothstep(w * 0.5 - safe_aa, w * 0.5 + safe_aa, abs(d));
	float lit = 1.0 - smoothstep(w * 0.35 - safe_aa, w * 0.35 + safe_aa, abs(d - w * 1.1));
	return vec2(core * pale, lit * (1.0 - core) * 0.5);
}

vec2 ink_line(float across, float along, float width, float wobble, float fade, float key) {
	return ink_line_aa(across, along, fwidth(across), width, wobble, fade, key);
}
