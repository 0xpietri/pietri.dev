// Space through the windows: deep violet, faint nebulae and stars, after the web's `space`
// colours in data/ship.json. A stand-in: the real sky (origen's stars and bodies at their real
// directions) comes from @origen/sky in a later step.
shader_type sky;

uniform vec3 deep : source_color = vec3(0.027, 0.024, 0.102);
uniform vec3 mid : source_color = vec3(0.071, 0.059, 0.180);
uniform vec3 nebula_a : source_color = vec3(0.227, 0.122, 0.361);
uniform vec3 nebula_b : source_color = vec3(0.122, 0.290, 0.361);
uniform vec3 nebula_c : source_color = vec3(0.361, 0.125, 0.282);
uniform float nebula_k = 0.55;
uniform float star_density = 0.55;
uniform float star_bright = 2.5;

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
		n += hash13(i + o) * w.x * w.y * w.z;
	}
	return n;
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

// One layer of stars: a star in some cells of a grid on the sphere.
vec3 stars(vec3 d, float scale, float density) {
	vec3 p = d * scale;
	vec3 cell = floor(p);
	float h = hash13(cell);
	if (h > density) {
		return vec3(0.0);
	}
	vec3 at = cell + 0.5 + (vec3(hash13(cell + 7.1), hash13(cell + 3.7), hash13(cell + 1.3)) - 0.5) * 0.7;
	float r = length(p - at);
	float size = mix(0.04, 0.11, hash13(cell + 11.0));
	float core = smoothstep(size, 0.0, r);
	float tint = hash13(cell + 5.0);
	vec3 col = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.8, 0.9), step(0.7, tint));
	col = mix(col, vec3(0.6, 1.0, 1.0), step(0.9, tint));
	return col * core * (0.4 + h / density);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float band = fbm(d * 2.2 + vec3(3.0, 1.0, 7.0));
	float wisps = fbm(d * 5.0 + band * 2.0);
	vec3 col = mix(deep, mid, smoothstep(0.35, 0.75, band));
	vec3 neb = mix(nebula_a, nebula_b, smoothstep(0.3, 0.7, fbm(d * 1.4 + 9.0)));
	neb = mix(neb, nebula_c, smoothstep(0.55, 0.8, fbm(d * 1.9 + 2.0)));
	col += neb * nebula_k * smoothstep(0.45, 0.85, wisps) * 0.6;
	col += stars(d, 90.0, star_density * 0.35) * star_bright;
	col += stars(d, 220.0, star_density * 0.5) * star_bright * 0.6;
	col += stars(d, 30.0, star_density * 0.08) * star_bright * 1.6;
	COLOR = col;
}
