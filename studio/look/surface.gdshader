// The room's painted surfaces (marcos, 2026-12-01): his Gemini picture, tiled, darkened or lit
// by `tint`, with random grime laid over it in world space, so it never repeats with the tiles:
// soft blotches and a fine mottling, no streaks.
shader_type spatial;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Multiplies the picture (1 leaves it as painted).
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
// How dark the blotches get (0 clean).
uniform float grime : hint_range(0.0, 1.0) = 0.22;
// Blotches per metre.
uniform float grime_scale = 0.8;
// The fine mottling's strength.
uniform float mottle : hint_range(0.0, 0.5) = 0.08;
uniform float seed = 0.0;

varying vec3 world;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = 0.0;
	for (int k = 0; k < 8; k++) {
		vec3 o = vec3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1));
		vec3 w = mix(1.0 - f, f, o);
		n += hash13(i + o + seed * 17.0) * w.x * w.y * w.z;
	}
	return n;
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * noise(p);
		p = p * 2.07 + 3.1;
		a *= 0.5;
	}
	return s;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = texture(picture, UV).rgb * tint;
	float blot = smoothstep(0.42, 0.78, fbm(world * grime_scale));
	float fine = fbm(world * grime_scale * 9.0) - 0.47;
	c *= clamp(1.0 - grime * blot - mottle * fine, 0.0, 1.2);
	ALBEDO = c;
	ROUGHNESS = roughness;
}
