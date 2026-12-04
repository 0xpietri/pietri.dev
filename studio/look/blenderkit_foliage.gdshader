// Hand-painted lo-fi foliage for marcos's BlenderKit plants (2026-12-04): the plants keep
// their own leaf/flower colour (texture or flat colour, with the leaf cut-out in alpha) and
// get the studio's treatment on top: calm gouache brushwork from desk_paint, a per-plant
// tint toward the cabin's violet, gentle height-weighted sway, grow-light backlight
// translucency and a soft deep-plum rim ink. Same family as polyhaven_foliage.gdshader.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D paint_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint_mean : source_color = vec3(0.471, 0.466, 0.657);
uniform float paint_strength : hint_range(0.0, 1.0) = 0.35;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.45;

uniform vec3 tint_color : source_color = vec3(1.0);
uniform float saturation : hint_range(0.0, 1.5) = 0.78;
uniform float brightness : hint_range(0.2, 3.0) = 1.0;
// Sway grows from 0 at `sway_base` to full at `sway_base + sway_height` (model space, metres);
// negative heights sway the hanging tips (they grow downward).
uniform float sway_amount : hint_range(0.0, 0.05) = 0.004;
uniform float sway_speed : hint_range(0.0, 6.0) = 1.0;
uniform float sway_base = 0.0;
uniform float sway_height = 0.4;
uniform float backlight_strength : hint_range(0.0, 1.5) = 0.30;
uniform float contour_ink : hint_range(0.0, 1.0) = 0.26;
uniform vec3 ink_color : source_color = vec3(0.03, 0.02, 0.06);
uniform float roughness : hint_range(0.0, 1.0) = 0.70;

varying vec3 local_pos;
varying vec3 local_n;

void vertex() {
	local_pos = VERTEX;
	local_n = NORMAL;
	float w = clamp((VERTEX.y - sway_base) / sway_height, 0.0, 1.0) * sway_amount;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = TIME * sway_speed + origin.x * 5.7 + origin.z * 6.9
		+ VERTEX.x * 9.0 + VERTEX.z * 7.5;
	VERTEX.x += sin(phase) * w;
	VERTEX.z += cos(phase * 0.87 + 1.3) * w * 0.75;
}

void fragment() {
	vec4 src = texture(albedo_tex, UV) * albedo_color;
	if (src.a < alpha_cut) {
		discard;
	}

	vec3 w = pow(abs(local_n), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-5);
	vec3 p = local_pos / 0.22;
	vec3 paint = texture(paint_tex, p.zy).rgb * w.x
		+ texture(paint_tex, p.xz).rgb * w.y
		+ texture(paint_tex, p.xy).rgb * w.z;
	vec3 detail = clamp(paint / max(paint_mean, vec3(0.05)), vec3(0.84), vec3(1.18));
	detail = mix(vec3(1.0), detail, paint_strength);

	float luma = dot(src.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 base = mix(vec3(luma), src.rgb, saturation) * tint_color * brightness * detail;
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 3.4);
	float k = clamp(rim * contour_ink, 0.0, 0.60);

	ALBEDO = mix(base, ink_color, k);
	BACKLIGHT = base * backlight_strength * (1.0 - k);
	METALLIC = 0.0;
	ROUGHNESS = mix(roughness, 0.96, k);
	SPECULAR = 0.22 * (1.0 - k);
}
