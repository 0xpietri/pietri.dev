// Hand-painted lo-fi textured botanical foliage shader (marcos, 2026-12-03):
// renders Poly Haven CC0 leaf meshes (MultiMeshInstance3D) with real leaf diffuse/normal
// maps harmonized with subtle studio gouache brushwork, per-instance COLOR tinting,
// height-weighted gentle sway, grow-light backlight translucency, and soft deep-plum rim ink.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint_mean : source_color = vec3(0.471, 0.466, 0.657);
uniform float paint_strength : hint_range(0.0, 1.0) = 0.35;

uniform vec3 tint_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 0.65;
uniform float sway_amount : hint_range(0.0, 0.04) = 0.0025;
uniform float sway_speed : hint_range(0.0, 6.0) = 1.15;
uniform float backlight_strength : hint_range(0.0, 1.5) = 0.34;
uniform float contour_ink : hint_range(0.0, 1.0) = 0.28;
uniform vec3 ink_color : source_color = vec3(0.03, 0.02, 0.06);
uniform float roughness : hint_range(0.0, 1.0) = 0.64;

varying vec3 local_pos;
varying vec3 local_n;

void vertex() {
	local_pos = VERTEX;
	local_n = NORMAL;
	float w = clamp(VERTEX.y / 0.20, 0.0, 1.0) * sway_amount;
	vec3 inst_origin = MODEL_MATRIX[3].xyz;
	float phase = TIME * sway_speed
		+ inst_origin.x * 5.7 + inst_origin.y * 3.1 + inst_origin.z * 6.9
		+ VERTEX.x * 11.0 + VERTEX.z * 9.5;
	VERTEX.x += sin(phase) * w;
	VERTEX.z += cos(phase * 0.87 + 1.3) * w * 0.75;
}

void fragment() {
	vec3 leaf_alb = texture(albedo_tex, UV).rgb;

	vec3 w = pow(abs(local_n), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-5);
	vec3 p = local_pos / 0.22;
	vec3 paint = texture(paint_tex, p.zy).rgb * w.x
		+ texture(paint_tex, p.xz).rgb * w.y
		+ texture(paint_tex, p.xy).rgb * w.z;
	vec3 detail = clamp(paint / max(paint_mean, vec3(0.05)), vec3(0.84), vec3(1.18));
	detail = mix(vec3(1.0), detail, paint_strength);

	vec3 base = leaf_alb * tint_color * COLOR.rgb * detail;
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 3.4);
	float k = clamp(rim * contour_ink, 0.0, 0.60);

	ALBEDO = mix(base, ink_color, k);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	BACKLIGHT = base * backlight_strength * (1.0 - k);
	METALLIC = 0.0;
	ROUGHNESS = mix(roughness, 0.96, k);
	SPECULAR = 0.26 * (1.0 - k);
}
