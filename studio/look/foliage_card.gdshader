// Volumetric illustrated botanical foliage card shader (marcos, 2026-12-03):
// crisp alpha-cutout RGBA sprite cards with smooth dome normals, MultiMesh per-instance
// depth/tint shading, grow-light backlight translucency, and root-pinned breeze sway.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float sway_amount : hint_range(0.0, 0.02) = 0.002;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.1;
uniform float backlight_strength : hint_range(0.0, 1.5) = 0.38;

void vertex() {
	float w = clamp(VERTEX.y / 0.20, 0.0, 1.0) * sway_amount;
	vec3 inst_origin = MODEL_MATRIX[3].xyz;
	float phase = TIME * sway_speed
		+ inst_origin.x * 5.7 + inst_origin.y * 3.3 + inst_origin.z * 6.9
		+ VERTEX.x * 9.0 + VERTEX.z * 8.0;
	VERTEX.x += sin(phase) * w;
	VERTEX.z += cos(phase * 0.85 + 1.2) * w * 0.75;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;

	vec3 base = tex.rgb * tint_color * COLOR.rgb;
	ALBEDO = base;
	BACKLIGHT = base * backlight_strength;
	ROUGHNESS = 0.68;
	METALLIC = 0.0;
	SPECULAR = 0.22;
}
