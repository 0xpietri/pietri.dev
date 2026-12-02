// 3D volumetric hologram shader (marcos, 2026-12-02).
// Uses per-part linear vertex colors (cyan, pink, lilac) and COLOR.a to separate
// translucent Fresnel shells (< 0.75) from crisp glowing wireframe/rings/tubes (>= 0.75).
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform float brightness : hint_range(0.1, 4.0) = 1.65;
uniform float scanline_density : hint_range(20.0, 500.0) = 240.0;
uniform float scanline_strength : hint_range(0.0, 0.4) = 0.08;
uniform float flicker : hint_range(0.0, 0.2) = 0.02;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(1.0 - clamp(ndotv, 0.0, 1.0), 1.6);

	float is_wire = step(0.75, COLOR.a);
	float shell_alpha = mix(0.24, 0.95, fresnel) * COLOR.a;
	float wire_alpha = mix(0.78, 1.0, fresnel);
	float alpha = mix(shell_alpha, wire_alpha, is_wire);

	float scan = 1.0 - scanline_strength * (0.5 + 0.5 * sin(world_y * scanline_density + TIME * 2.5));
	float pulse = 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 11.3));

	ALBEDO = COLOR.rgb * brightness * scan * pulse;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
