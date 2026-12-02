// Painted metal boxes with every edge drawn in ink, like the reference's hand-drawn light casings
// (marcos, 2026-12-01). The picture is laid triplanar in world space; each box tells the shader
// its half size (instance uniform `half_size`) so the strokes sit on its edges.
shader_type spatial;

#include "res://look/ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 color : source_color = vec3(0.23, 0.2, 0.32);
uniform float picture_m = 1.2;
// How much of the metal picture shows (0: plain paint with a soft, random mottling, no streaks).
uniform float picture_amount : hint_range(0.0, 1.0) = 1.0;
uniform float metallic : hint_range(0.0, 1.0) = 0.4;
uniform float roughness : hint_range(0.0, 1.0) = 0.5;
uniform float ink_width = 0.0055;
uniform float ink_wobble = 0.0;
uniform vec3 ink_color : source_color = vec3(0.04, 0.03, 0.07);
uniform float seam_step = 0.0;
uniform float panel_var : hint_range(0.0, 0.15) = 0.03;
instance uniform vec3 half_size = vec3(0.5);

varying vec3 world;
varying vec3 world_n;
varying vec3 local;
varying vec3 local_n;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	local = VERTEX;
	local_n = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(world_n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 p = world / picture_m;
	vec3 metal = texture(picture, p.zy).rgb * w.x + texture(picture, p.xz).rgb * w.y
		+ texture(picture, p.xy).rgb * w.z;
	vec3 paint = vec3(0.9 + 0.2 * ink_fbm(world * 4.0));
	vec3 c = mix(paint, metal, picture_amount) * color;
	// On this face, the two directions along it: distance to the nearer edge in each.
	vec3 n = abs(local_n);
	vec3 gap = half_size - abs(local);
	vec2 across;
	vec2 along;
	vec2 key;
	if (n.x > 0.5) {
		across = gap.yz; along = local.zy; key = sign(local.yz) + vec2(1.0, 3.0);
	} else if (n.y > 0.5) {
		across = gap.xz; along = local.zx; key = sign(local.xz) + vec2(5.0, 7.0);
	} else {
		across = gap.xy; along = local.yx; key = sign(local.xy) + vec2(9.0, 11.0);
	}
	vec3 box = floor(world - local) * 3.1;
	vec2 a = ink_line(across.x, along.x, ink_width, ink_wobble, 0.22, key.x + box.x + box.z);
	vec2 b = ink_line(across.y, along.y, ink_width, ink_wobble, 0.22, key.y + box.x + box.z);
	float k = max(a.x, b.x);
	float lit = max(a.y, b.y);
	if (seam_step > 0.0 && half_size.x > seam_step * 0.6 && abs(local_n.x) < 0.5) {
		float g = local.x / seam_step + 0.5;
		float ig = floor(g + 0.5);
		float a_seam = (g - ig) * seam_step;
		float end_mask = step(0.08, half_size.x - abs(local.x));
		float seg_h = ink_hash(vec3(floor(g), 11.7, 3.3));
		c *= 1.0 + (seg_h - 0.5) * 2.0 * panel_var;
		float aa_seam = max(fwidth(local.x), 1e-5);
		vec2 sc = ink_line_aa(a_seam, local.y + local.z, aa_seam, ink_width * 0.85, ink_wobble, 0.22, ig * 2.71 + 4.3) * end_mask;
		float groove = (1.0 - smoothstep(0.0, 0.008, abs(a_seam))) * end_mask;
		c *= 1.0 - 0.10 * groove;
		k = max(k, sc.x);
		lit = max(lit, sc.y);
	}
	c += vec3(0.035, 0.03, 0.055) * lit;
	ALBEDO = mix(c, ink_color, k);
	METALLIC = metallic * (1.0 - k);
	ROUGHNESS = mix(roughness, 1.0, k);
	SPECULAR = 0.5 * (1.0 - k);
}
