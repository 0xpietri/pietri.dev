// Backlit soft-white brand emblem shader for the pietri console fascia (marcos, 2026-12-02).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D logo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 light_color : source_color = vec3(0.965, 0.973, 1.0);
uniform float glow_energy : hint_range(0.0, 4.0) = 0.88;

void fragment() {
	vec4 tex = texture(logo_tex, UV);
	ALBEDO = light_color;
	EMISSION = light_color * glow_energy;
	ROUGHNESS = 0.2;
	METALLIC = 0.0;
	ALPHA = tex.a;
}
