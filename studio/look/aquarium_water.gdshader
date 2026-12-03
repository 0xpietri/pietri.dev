// Translucent animated aquarium water surface (marcos, 2026-12-03):
// dual-layer sinusoidal ripples, Fresnel surface sheen, and faint underwater caustic shimmer.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;

uniform vec3 water_color : source_color = vec3(0.533, 0.910, 0.941);
uniform float base_alpha : hint_range(0.0, 0.8) = 0.24;
uniform float ripple_speed : hint_range(0.0, 5.0) = 1.4;
uniform float ripple_amp : hint_range(0.0, 0.01) = 0.0018;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
	float t = TIME * ripple_speed;
	float wave = sin(VERTEX.x * 14.0 + t * 1.7) * cos(VERTEX.z * 22.0 - t * 1.3);
	float wave2 = sin(VERTEX.x * 29.0 - t * 2.1 + VERTEX.z * 17.0);
	VERTEX.y += (wave * 0.65 + wave2 * 0.35) * ripple_amp;
}

void fragment() {
	float t = TIME * ripple_speed;
	float dx = cos(local_pos.x * 16.0 + t * 1.8) * 0.06 + cos(local_pos.x * 31.0 - t * 2.2) * 0.03;
	float dz = sin(local_pos.z * 24.0 - t * 1.4) * 0.06 + sin(local_pos.z * 37.0 + t * 1.9) * 0.03;
	NORMAL = normalize(NORMAL + vec3(dx, 0.0, dz));

	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float sparkle = pow(max(0.0, sin(local_pos.x * 23.0 + t * 2.0) * cos(local_pos.z * 27.0 - t * 1.7)), 6.0);

	ALBEDO = water_color + vec3(0.18, 0.24, 0.26) * sparkle;
	EMISSION = water_color * (0.08 + sparkle * 0.22);
	ALPHA = clamp(base_alpha + fresnel * 0.28 + sparkle * 0.10, 0.08, 0.72);
	ROUGHNESS = 0.08;
	METALLIC = 0.04;
	SPECULAR = 0.85;
}
