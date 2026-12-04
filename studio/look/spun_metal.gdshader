// Seamless 360-degree circumferential brushed/spun metal shader for cylindrical props
// (mate cup, silver bombilla, stainless thermos collar & base band).
// Combines triplanar FLUX brushed-metal PBR maps with circumferential Godot 4 anisotropy,
// Cycles AO, vertex-color material zones, and fine pen-ink bevel creases.
shader_type spatial;

#include "res://look/ink.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap;

uniform vec3 metal_color : source_color = vec3(0.812, 0.839, 0.902);
uniform vec3 anodized_color : source_color = vec3(0.450, 0.475, 0.560);
uniform vec3 dark_color : source_color = vec3(0.120, 0.125, 0.175);
uniform vec3 albedo_mean : source_color = vec3(0.740, 0.770, 0.830);

uniform float tile_m = 0.14;
uniform float metallic : hint_range(0.0, 1.0) = 0.92;
uniform float roughness_min : hint_range(0.05, 1.0) = 0.16;
uniform float roughness_max : hint_range(0.05, 1.0) = 0.34;
uniform float anodized_metallic : hint_range(0.0, 1.0) = 0.80;
uniform float anodized_roughness : hint_range(0.05, 1.0) = 0.38;
uniform float anisotropy_amount : hint_range(0.0, 1.0) = 0.78;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.16;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.55;

uniform float bevel_m = 0.0022;
uniform float ink_width = 0.0012;
uniform float ink_wobble = 0.0;
uniform vec3 ink_color : source_color = vec3(0.03, 0.025, 0.055);

varying vec3 local_pos;
varying vec3 local_n;
varying vec3 view_up;

void vertex() {
	local_pos = VERTEX;
	local_n = NORMAL;
	view_up = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec3 w = pow(abs(local_n), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-5);
	vec3 p = local_pos / tile_m;

	vec3 raw_alb = texture(albedo_tex, p.zy).rgb * w.x
		+ texture(albedo_tex, p.xz).rgb * w.y
		+ texture(albedo_tex, p.xy).rgb * w.z;
	vec3 detail = clamp(raw_alb / max(albedo_mean, vec3(0.05)), vec3(0.80), vec3(1.22));

	float rough_sample = texture(roughness_tex, p.zy).r * w.x
		+ texture(roughness_tex, p.xz).r * w.y
		+ texture(roughness_tex, p.xy).r * w.z;
	float base_rough = mix(roughness_min, roughness_max, clamp((rough_sample - 0.15) / 0.25, 0.0, 1.0));

	float zone = COLOR.g;
	float w_anod = smoothstep(0.15, 0.35, zone);
	float w_dark = smoothstep(0.65, 0.85, zone);

	vec3 zone_col = mix(metal_color, anodized_color, w_anod);
	zone_col = mix(zone_col, dark_color, w_dark);
	float zone_met = mix(metallic, anodized_metallic, w_anod);
	zone_met = mix(zone_met, 0.22, w_dark);
	float zone_rough = mix(base_rough, anodized_roughness, w_anod);
	zone_rough = mix(zone_rough, 0.72, w_dark);

	float ao = texture(ao_tex, UV).r;
	vec3 c = zone_col * mix(detail, vec3(1.0), w_dark * 0.65);
	c *= mix(1.0, ao, ao_strength);

	// Circumferential horizontal tangent in view space (seamless around 360 deg).
	vec3 up_v = normalize(view_up);
	vec3 tan_circ = cross(up_v, NORMAL);
	if (length(tan_circ) < 1e-3) {
		tan_circ = TANGENT;
	}
	tan_circ = normalize(tan_circ - NORMAL * dot(NORMAL, tan_circ));
	vec3 bin_circ = normalize(cross(NORMAL, tan_circ));

	vec2 nm = (texture(normal_tex, p.zy).xy * w.x
		+ texture(normal_tex, p.xz).xy * w.y
		+ texture(normal_tex, p.xy).xy * w.z) * 2.0 - 1.0;
	float groove_w = normal_strength * (1.0 - w_dark * 0.75);
	NORMAL = normalize(NORMAL + (tan_circ * nm.x + bin_circ * nm.y) * groove_w);
	TANGENT = normalize(tan_circ - NORMAL * dot(NORMAL, tan_circ));
	BINORMAL = normalize(cross(NORMAL, TANGENT));

	// Subtle pen-ink bevel creases from vertex color R and tight crevice AO.
	float across = (1.0 - clamp(COLOR.r, 0.0, 1.0)) * bevel_m;
	float along = local_pos.x + local_pos.y * 1.3 + local_pos.z * 0.7;
	float key = 3.0 + floor(zone * 3.0 + 0.5) * 4.3;
	vec2 stroke = ink_line(across, along, ink_width, ink_wobble, 0.35, key) * smoothstep(0.05, 0.25, COLOR.r);
	c += vec3(0.04, 0.045, 0.065) * stroke.y;
	float k = max(stroke.x, smoothstep(0.14, 0.02, ao) * 0.50);

	ALBEDO = mix(c, ink_color, k);
	METALLIC = zone_met * (1.0 - k);
	ROUGHNESS = mix(zone_rough, 0.96, k);
	SPECULAR = mix(0.75, 0.35, w_dark) * (1.0 - k);
	ANISOTROPY = anisotropy_amount * (1.0 - k) * (1.0 - w_dark);
	ANISOTROPY_FLOW = vec2(1.0, 0.0);
}
