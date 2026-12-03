// Hand-painted lo-fi furniture shader (marcos, 2026-12-02): layers a seamless painted
// texture (triplanar in local space) and baked ambient occlusion over vertex-color zones
// (G: 0.0 body, 0.5 recess, 1.0 dark hardware/plinths), and inks every beveled crease (R: 1.0
// at the ridge, 0.0 on flat faces) using the room's pen stroke (`look/ink.gdshaderinc`).
shader_type spatial;

#include "res://look/ink.gdshaderinc"

uniform sampler2D paint_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap;
// Mean colour of `paint_tex` so the painted brushwork modulates any zone colour cleanly.
uniform vec3 paint_mean : source_color = vec3(0.471, 0.466, 0.657);
uniform float paint_scale = 0.85;
uniform float paint_strength : hint_range(0.0, 2.0) = 1.0;

uniform vec3 body_color : source_color = vec3(0.345, 0.361, 0.510);
uniform vec3 recess_color : source_color = vec3(0.275, 0.286, 0.420);
uniform vec3 dark_color : source_color = vec3(0.141, 0.118, 0.212);

uniform float ao_strength : hint_range(0.0, 1.0) = 0.65;
uniform float grime : hint_range(0.0, 1.0) = 0.16;
uniform float roughness : hint_range(0.0, 1.0) = 0.78;
uniform float metallic : hint_range(0.0, 1.0) = 0.08;

uniform float bevel_m = 0.005;
uniform float ink_width = 0.0045;
uniform float ink_wobble = 0.0;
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
	vec3 p = local_pos / paint_scale;
	vec3 paint = texture(paint_tex, p.zy).rgb * w.x
		+ texture(paint_tex, p.xz).rgb * w.y
		+ texture(paint_tex, p.xy).rgb * w.z;

	vec3 detail = clamp(paint / max(paint_mean, vec3(0.05)), vec3(0.72), vec3(1.28));
	detail = mix(vec3(1.0), detail, paint_strength);

	float zone = COLOR.g;
	vec3 zone_col = mix(body_color, recess_color, smoothstep(0.15, 0.35, zone));
	zone_col = mix(zone_col, dark_color, smoothstep(0.65, 0.85, zone));

	float ao = texture(ao_tex, UV).r;
	float g = ink_fbm(world_pos * 2.4 + 13.7);
	vec3 c = zone_col * detail;
	c *= mix(1.0 - grime * 0.35, 1.0 + grime * 0.12, g);
	c *= mix(1.0, ao, ao_strength);

	// Crease ink from the 2-segment bevel ridge (COLOR.r = 1 at crease, 0 on flat faces).
	float across = (1.0 - clamp(COLOR.r, 0.0, 1.0)) * bevel_m;
	float along = local_pos.x + local_pos.y * 1.3 + local_pos.z * 0.7;
	float key = 1.0 + floor(zone * 3.0 + 0.5) * 4.3;
	vec2 stroke = ink_line(across, along, ink_width, ink_wobble, 0.35, key) * smoothstep(0.01, 0.15, COLOR.r);

	// Subtle light edge along the drawn bevel + deep crevice ink in tight drawer gaps.
	c += vec3(0.05, 0.05, 0.08) * stroke.y;
	float crevice_ink = smoothstep(0.18, 0.03, ao) * 0.65;
	float k = max(stroke.x, crevice_ink);

	ALBEDO = mix(c, ink_color, k);
	METALLIC = metallic * (1.0 - k);
	ROUGHNESS = mix(roughness, 1.0, k);
	SPECULAR = 0.35 * (1.0 - k);
}
