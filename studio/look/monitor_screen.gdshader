// Swappable 16:9 curved frameless monitor display shader (marcos, 2026-12-02).
// Front face stays solid and below the glow threshold so Pop!_OS text/icons stay razor-sharp;
// back face renders a subtle dim violet-cyan hard-light backing when viewed from behind.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D screen_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float brightness : hint_range(0.0, 2.0) = 0.96;
uniform float reflection : hint_range(0.0, 1.0) = 0.14;
uniform float roughness : hint_range(0.05, 1.0) = 0.22;
uniform float vignette : hint_range(0.0, 0.5) = 0.06;

void fragment() {
	if (FRONT_FACING) {
		vec3 tex_col = texture(screen_tex, UV).rgb;
		vec2 centered = UV * 2.0 - 1.0;
		float vig = 1.0 - vignette * dot(centered, centered) * 0.5;

		float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float fresnel = pow(1.0 - ndotv, 3.5);

		ALBEDO = vec3(0.02, 0.018, 0.035);
		EMISSION = tex_col * brightness * max(vig, 0.0);
		ROUGHNESS = roughness;
		METALLIC = 0.0;
		SPECULAR = reflection * (0.35 + 0.65 * fresnel);
	} else {
		ALBEDO = vec3(0.02, 0.02, 0.04);
		EMISSION = vec3(0.06, 0.08, 0.14);
		ROUGHNESS = 0.45;
		METALLIC = 0.2;
		SPECULAR = 0.1;
	}
}
