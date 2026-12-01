// The room's painted walls and ceiling (marcos, 2026-12-01): his Gemini picture, tiled, darkened
// or lit by `tint`, with random grime laid over it in world space so it never repeats with the
// tiles (soft blotches and a fine mottling, no streaks), dirtier near the joints, and every
// joint between panels drawn over with a straight ink stroke that swells and fades like a pen.
shader_type spatial;

#include "res://look/ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Multiplies the picture (1 leaves it as painted).
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
// How dark the blotches get (0 clean).
uniform float grime : hint_range(0.0, 1.0) = 0.22;
// Blotches per metre.
uniform float grime_scale = 0.8;
// The fine mottling's strength.
uniform float mottle : hint_range(0.0, 0.5) = 0.08;
uniform float seed = 0.0;
// The picture's size on the surface, metres, and its panels across (the joints are drawn there).
uniform float tile_m = 2.4;
uniform float panels = 2.0;
// The joints' ink: stroke width and how far it wanders off the joint, metres (0 width: none;
// marcos wants them straight, 2026-12-01).
uniform float ink_width = 0.01;
uniform float ink_wobble = 0.0;
uniform vec3 ink_color : source_color = vec3(0.07, 0.05, 0.1);
// Extra grime along the joints, and how far it spreads, metres.
uniform float seam_grime : hint_range(0.0, 1.0) = 0.25;
uniform float seam_spread = 0.06;
// Light the surface gives back on its own, as a share of its colour: the ceiling's makes up for
// the tubes lighting it only at a graze (0 for the walls).
uniform float fill = 0.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 s = vec3(seed * 17.0);
	vec3 c = texture(picture, UV).rgb * tint;
	float blot = smoothstep(0.42, 0.78, ink_fbm(world * grime_scale + s));
	float fine = ink_fbm(world * grime_scale * 9.0 + s) - 0.47;
	c *= clamp(1.0 - grime * blot - mottle * fine, 0.0, 1.2);
	if (ink_width > 0.0) {
		// Panel units: joints at whole numbers.
		vec2 p = UV * panels;
		vec2 across = (fract(p + 0.5) - 0.5) * tile_m / panels;
		vec2 key = floor(p + 0.5) + seed * 13.0;
		vec2 along = p * tile_m / panels;
		// Vertical joints run along v, horizontal ones along u.
		vec2 vx = ink_line(across.x, along.y, ink_width, ink_wobble, 0.45, key.x * 1.3 + 0.7);
		vec2 vy = ink_line(across.y, along.x, ink_width, ink_wobble, 0.45, key.y * 2.9 + 4.1);
		float near = exp(-min(abs(across.x), abs(across.y)) / seam_spread);
		c *= 1.0 - seam_grime * near * smoothstep(0.3, 0.7, ink_fbm(world * 6.0 + s + 9.0));
		c += vec3(0.05, 0.04, 0.07) * max(vx.y, vy.y);
		c = mix(c, ink_color, max(vx.x, vy.x));
	}
	ALBEDO = c;
	EMISSION = c * fill;
	ROUGHNESS = roughness;
}
