// Dedicated PBR anisotropic brushed-metal shader for the pietri holographic console (marcos, 2026-12-02).
// Combines seamless FLUX + FFT brushed-titanium albedo, roughness, and micro-groove normal maps
// with real Godot 4 anisotropy, Cycles AO, vertex-color material zones, and fine pen-ink bevel creases.
shader_type spatial;

#include "res://look/ink.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap;

uniform vec3 metal_color : source_color = vec3(0.812, 0.831, 0.886);
uniform vec3 anodized_color : source_color = vec3(0.012, 0.012, 0.024);
uniform vec3 dark_color : source_color = vec3(0.071, 0.067, 0.102);
uniform vec3 albedo_mean : source_color = vec3(0.724, 0.744, 0.794);

uniform float tile_m = 0.16;
uniform float metallic : hint_range(0.0, 1.0) = 0.93;
uniform float roughness_min : hint_range(0.05, 1.0) = 0.15;
uniform float roughness_max : hint_range(0.05, 1.0) = 0.33;
uniform float anodized_metallic : hint_range(0.0, 1.0) = 0.04;
uniform float anodized_roughness : hint_range(0.05, 1.0) = 0.90;
uniform float anodized_specular : hint_range(0.0, 1.0) = 0.10;
uniform float anisotropy_amount : hint_range(0.0, 1.0) = 0.72;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.18;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.50;

uniform float bevel_m = 0.0018;
uniform float ink_width = 0.0016;
uniform float ink_wobble = 0.0;
uniform vec3 ink_color : source_color = vec3(0.03, 0.025, 0.055);

varying vec3 local_pos;
varying vec3 local_n;
varying vec3 view_x;
varying vec3 view_z;

void vertex() {
	local_pos = VERTEX;
	local_n = NORMAL;
	view_x = (MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	view_z = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
}

void fragment() {
	bool is_endcap = abs(local_n.x) >= 0.7;
	vec2 uv_brush = is_endcap
		? vec2(local_pos.z, local_pos.y) / tile_m
		: vec2(local_pos.x, local_pos.y + local_pos.z) / tile_m;

	vec3 raw_alb = texture(albedo_tex, uv_brush).rgb;
	vec3 detail = clamp(raw_alb / max(albedo_mean, vec3(0.05)), vec3(0.78), vec3(1.25));
	float rough_sample = texture(roughness_tex, uv_brush).r;
	float base_rough = mix(roughness_min, roughness_max, clamp((rough_sample - 0.15) / 0.25, 0.0, 1.0));

	float zone = COLOR.g;
	float w_anod = smoothstep(0.15, 0.35, zone);
	float w_dark = smoothstep(0.65, 0.85, zone);

	vec3 zone_col = mix(metal_color, anodized_color, w_anod);
	zone_col = mix(zone_col, dark_color, w_dark);
	float zone_met = mix(metallic, anodized_metallic, w_anod);
	zone_met = mix(zone_met, 0.10, w_dark);
	float zone_rough = mix(base_rough, anodized_roughness, w_anod);
	zone_rough = mix(zone_rough, 0.88, w_dark);

	float ao = texture(ao_tex, UV).r;
	vec3 c = zone_col * mix(detail, vec3(1.0), clamp(w_anod * (1.0 - anodized_metallic) * 0.90 + w_dark * 0.75, 0.0, 1.0));
	c *= mix(1.0, ao, ao_strength);

	// Horizontal brushed-metal tangent in view space for Godot 4 anisotropic highlights.
	vec3 t_raw = is_endcap ? view_z : view_x;
	vec3 tan_ortho = t_raw - NORMAL * dot(NORMAL, t_raw);
	if (length(tan_ortho) < 1e-4) {
		tan_ortho = TANGENT;
	}
	tan_ortho = normalize(tan_ortho);
	vec3 bin_ortho = normalize(cross(NORMAL, tan_ortho));

	vec2 nm = texture(normal_tex, uv_brush).xy * 2.0 - 1.0;
	float groove_weight = normal_strength * mix(1.0, anodized_metallic, w_anod) * (1.0 - w_dark);
	NORMAL = normalize(NORMAL + (tan_ortho * nm.x + bin_ortho * nm.y) * groove_weight);
	TANGENT = normalize(tan_ortho - NORMAL * dot(NORMAL, tan_ortho));
	BINORMAL = normalize(cross(NORMAL, TANGENT));

	// Fine pen-ink bevel creases from vertex color R.
	float across = (1.0 - clamp(COLOR.r, 0.0, 1.0)) * bevel_m;
	float along = local_pos.x + local_pos.y * 1.3 + local_pos.z * 0.7;
	float key = 1.0 + floor(zone * 3.0 + 0.5) * 4.3;
	vec2 stroke = ink_line(across, along, ink_width, ink_wobble, 0.35, key) * smoothstep(0.01, 0.15, COLOR.r);
	c += vec3(0.04, 0.045, 0.065) * stroke.y;
	float k = max(stroke.x, smoothstep(0.16, 0.03, ao) * 0.55);

	ALBEDO = mix(c, ink_color, k);
	METALLIC = zone_met * (1.0 - k);
	ROUGHNESS = mix(zone_rough, 0.96, k);
	SPECULAR = mix(mix(0.75, anodized_specular, w_anod), 0.25, w_dark) * (1.0 - k);
	ANISOTROPY = anisotropy_amount * (1.0 - k) * mix(1.0, anodized_metallic, w_anod) * (1.0 - w_dark);
	ANISOTROPY_FLOW = vec2(1.0, 0.0);
}
