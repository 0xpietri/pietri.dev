// Animated swimming fish shader (marcos, 2026-12-03):
// head-anchored traveling lateral wave for continuous tail-fin undulation,
// vibrant vertex-colored scales with subtle gouache texture, wet specular finish,
// and gentle self-illumination so fish read clearly inside the glass tank.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D paint_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint_mean : source_color = vec3(0.471, 0.466, 0.657);
uniform float contour_ink : hint_range(0.0, 1.0) = 0.36;
uniform vec3 ink_color : source_color = vec3(0.04, 0.025, 0.07);

instance uniform float swim_phase = 0.0;
instance uniform float body_length = 0.12;
instance uniform vec3 tint_shift = vec3(1.0, 1.0, 1.0);

varying vec3 local_pos;

void vertex() {
	// Nose sits at +Z = +body_length * 0.5, tail extends toward -Z.
	float t = clamp((body_length * 0.5 - VERTEX.z) / max(body_length, 0.01), 0.0, 1.0);
	float sway = sin(swim_phase - t * 5.2) * (t * t) * (body_length * 0.12);
	VERTEX.x += sway;
	local_pos = VERTEX;
}

void fragment() {
	vec3 paint = texture(paint_tex, local_pos.zy * 6.0).rgb;
	vec3 detail = clamp(paint / max(paint_mean, vec3(0.05)), vec3(0.86), vec3(1.16));
	vec3 base = COLOR.rgb * tint_shift * detail;

	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 3.4);
	float k = clamp(rim * contour_ink, 0.0, 0.65);

	ALBEDO = mix(base, ink_color, k);
	EMISSION = base * 0.05 * (1.0 - k);
	ROUGHNESS = mix(0.35, 0.92, k);
	METALLIC = 0.04 * (1.0 - k);
	SPECULAR = 0.45 * (1.0 - k);
}
