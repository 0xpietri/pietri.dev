// Ultra-subtle rising vapor wisps for the freshly poured mate.
// Uses soft world-space FBM curl, Gaussian horizontal falloff, smooth vertical
// dissipation, and grazing-angle view fade so crossed ribbons have zero hard edges.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

#include "res://look/ink.gdshaderinc"

uniform vec3 steam_color : source_color = vec3(0.84, 0.87, 0.98);
uniform float opacity : hint_range(0.0, 0.5) = 0.15;
uniform float rise_speed : hint_range(0.05, 1.0) = 0.28;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV.y = 1.0 at bottom near yerba, 0.0 at top; flip so h=0 is bottom, h=1 is top.
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float u_center = UV.x * 2.0 - 1.0;

	// Gentle lateral curl as warm vapor rises.
	float curl = sin(h * 5.2 - TIME * 1.15 + world_pos.x * 24.0) * 0.18 * h;
	float horiz = pow(clamp(1.0 - abs(u_center - curl), 0.0, 1.0), 2.2);

	float v_in = smoothstep(0.0, 0.16, h);
	float v_out = pow(1.0 - smoothstep(0.28, 1.0, h), 1.35);

	vec3 sample_p = vec3(
		world_pos.x * 22.0 + curl * 2.5,
		world_pos.y * 16.0 - TIME * rise_speed * 6.0,
		world_pos.z * 22.0
	);
	float wisp = smoothstep(0.32, 0.76, ink_fbm(sample_p));

	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float view_fade = smoothstep(0.12, 0.55, ndotv);

	ALBEDO = steam_color;
	ALPHA = opacity * horiz * v_in * v_out * wisp * view_fade;
}
