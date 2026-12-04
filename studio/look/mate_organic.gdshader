// Matte organic surface shader for cured calabaza gourd rim and textured yerba mate.
// Uses triplanar albedo + optional tangent-space normal map, Cycles AO, subtle world-space
// ink_fbm tonal modulation, and deep-violet crevice ink.
shader_type spatial;

#include "res://look/ink.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap;

uniform bool use_normal_map = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.65;
uniform float tile_m = 0.055;
uniform vec3 tint_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float ao_strength : hint_range(0.0, 1.0) = 0.62;
uniform float mottle : hint_range(0.0, 0.5) = 0.10;
uniform float roughness : hint_range(0.4, 1.0) = 0.88;
uniform float specular : hint_range(0.0, 0.5) = 0.14;
uniform vec3 ink_color : source_color = vec3(0.03, 0.02, 0.06);

varying vec3 local_pos;
varying vec3 local_n;
varying vec3 world_pos;

void vertex() {
	local_pos = VERTEX;
	local_n = NORMAL;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 w = pow(abs(local_n), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-5);
	vec3 p = local_pos / tile_m;

	vec3 alb = texture(albedo_tex, p.zy).rgb * w.x
		+ texture(albedo_tex, p.xz).rgb * w.y
		+ texture(albedo_tex, p.xy).rgb * w.z;

	float ao = texture(ao_tex, UV).r;
	float fbm = ink_fbm(world_pos * 18.0 + 7.3);
	vec3 c = alb * tint_color * mix(1.0 - mottle * 0.45, 1.0 + mottle * 0.25, fbm);
	c *= mix(1.0, ao, ao_strength);

	if (use_normal_map) {
		vec2 nm = (texture(normal_tex, p.zy).xy * w.x
			+ texture(normal_tex, p.xz).xy * w.y
			+ texture(normal_tex, p.xy).xy * w.z) * 2.0 - 1.0;
		vec3 ref_axis = abs(NORMAL.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 t_dir = normalize(cross(ref_axis, NORMAL));
		vec3 b_dir = normalize(cross(NORMAL, t_dir));
		NORMAL = normalize(NORMAL + (t_dir * nm.x + b_dir * nm.y) * normal_strength);
	}

	float k = smoothstep(0.16, 0.02, ao) * 0.60;

	ALBEDO = mix(c, ink_color, k);
	METALLIC = 0.0;
	ROUGHNESS = mix(roughness, 0.98, k);
	SPECULAR = specular * (1.0 - k);
}
