// Hand-painted lo-fi upholstery shader (marcos, 2026-12-03): layers a seamless painted
// boucle fabric texture (triplanar in local space) and baked ambient occlusion over
// vertex-color zones (G: 0.0 main upholstery, 0.5 tailored piping/welt, 1.0 dark underside),
// soft cloth Fresnel sheen, and fine pen-inked tailoring seams (R: 1.0 on seam ridges).
shader_type spatial;

#include "res://look/ink.gdshaderinc"

uniform sampler2D fabric_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap;
// Mean colour of `fabric_tex` so the painted weave modulates any upholstery colour cleanly.
uniform vec3 fabric_mean : source_color = vec3(0.72, 0.40, 0.30);
uniform float fabric_scale = 0.38;
uniform float fabric_strength : hint_range(0.0, 2.0) = 1.0;

uniform vec3 fabric_color : source_color = vec3(0.76, 0.41, 0.30);
uniform vec3 recess_color : source_color = vec3(0.65, 0.32, 0.24);
uniform vec3 dark_color : source_color = vec3(0.22, 0.12, 0.14);
uniform vec3 sheen_color : source_color = vec3(0.92, 0.63, 0.52);
uniform float sheen_strength : hint_range(0.0, 0.6) = 0.14;

uniform float ao_strength : hint_range(0.0, 1.0) = 0.60;
uniform float grime : hint_range(0.0, 1.0) = 0.10;
uniform float roughness : hint_range(0.5, 1.0) = 0.92;

uniform float bevel_m = 0.0035;
uniform float ink_width = 0.0012;
uniform float ink_wobble = 0.0;
uniform vec3 ink_color : source_color = vec3(0.045, 0.022, 0.055);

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
	vec3 p = local_pos / fabric_scale;
	vec3 weave = texture(fabric_tex, p.zy).rgb * w.x
		+ texture(fabric_tex, p.xz).rgb * w.y
		+ texture(fabric_tex, p.xy).rgb * w.z;

	vec3 detail = clamp(weave / max(fabric_mean, vec3(0.05)), vec3(0.75), vec3(1.25));
	detail = mix(vec3(1.0), detail, fabric_strength);

	float zone = COLOR.g;
	float w_recess = smoothstep(0.15, 0.35, zone);
	float w_dark = smoothstep(0.65, 0.85, zone);
	vec3 zone_col = mix(fabric_color, recess_color, w_recess);
	zone_col = mix(zone_col, dark_color, w_dark);

	float ao = texture(ao_tex, UV).r;
	float g = ink_fbm(world_pos * 2.2 + 7.9);
	vec3 c = zone_col * detail;
	c *= mix(1.0 - grime * 0.25, 1.0 + grime * 0.12, g);
	c *= mix(1.0, ao, ao_strength);

	// Soft cloth Fresnel sheen on curved upholstered faces so boucle reads cozy, not plastic.
	float fresnel = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 3.0);
	c += sheen_color * (fresnel * sheen_strength * (1.0 - w_dark) * mix(0.4, 1.0, ao));

	// Tailored seam ink only along actual piping/welt ridges (COLOR.r near 1.0).
	float across = (1.0 - clamp(COLOR.r, 0.0, 1.0)) * bevel_m;
	float along = local_pos.x + local_pos.y * 1.3 + local_pos.z * 0.7;
	float key = 1.0 + floor(zone * 3.0 + 0.5) * 4.3;
	vec2 stroke = ink_line(across, along, ink_width, ink_wobble, 0.35, key) * smoothstep(0.50, 0.92, COLOR.r);

	c += vec3(0.04, 0.025, 0.03) * stroke.y;
	float crevice_ink = smoothstep(0.14, 0.02, ao) * 0.45;
	float k = max(stroke.x, crevice_ink);

	ALBEDO = mix(c, ink_color, k);
	METALLIC = 0.0;
	ROUGHNESS = mix(roughness, 1.0, k);
	SPECULAR = 0.12 * (1.0 - k);
}
