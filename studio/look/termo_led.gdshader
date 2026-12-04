// Curved dark-glass OLED telemetry shader for the futuristic thermos display.
// Keeps 77°C and 555 ml crisp below bloom washout while adding gentle OLED breathing,
// micro-scanlines, and realistic curved glass fresnel specular.
shader_type spatial;
render_mode cull_back;

uniform sampler2D screen_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float brightness : hint_range(0.0, 2.0) = 1.05;
uniform float roughness : hint_range(0.05, 0.6) = 0.16;
uniform float reflection : hint_range(0.0, 1.0) = 0.22;
uniform float scanline_strength : hint_range(0.0, 0.3) = 0.08;

void fragment() {
	vec3 tex_col = texture(screen_tex, UV).rgb;
	float pulse = 0.95 + 0.05 * sin(TIME * 1.6);
	float scan = 1.0 - scanline_strength * (0.5 + 0.5 * sin(UV.y * 260.0));

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.2);

	ALBEDO = vec3(0.015, 0.018, 0.032);
	EMISSION = tex_col * brightness * pulse * scan;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = reflection * (0.30 + 0.70 * fresnel);
}
