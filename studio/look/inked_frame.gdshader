// The window frames: painted metal with every crease of their profile drawn in ink, like the
// rest of the room (marcos, 2026-12-01). The frame's mesh carries, in UV2, how far each point
// is from its band's two creases; UV runs round the outline in picture units.
shader_type spatial;

#include "res://look/ink.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 color : source_color = vec3(0.545, 0.533, 0.667);
uniform float metallic : hint_range(0.0, 1.0) = 0.45;
uniform float roughness : hint_range(0.0, 1.0) = 0.42;
// Metres per picture along UV (the mesh's UV is in pictures of this size).
uniform float picture_m = 1.2;
uniform float ink_width = 0.0075;
uniform float ink_wobble = 0.0;
uniform vec3 ink_color : source_color = vec3(0.04, 0.03, 0.07);
uniform float seam_step = 1.2;
uniform float panel_var : hint_range(0.0, 0.15) = 0.035;

void fragment() {
	vec3 c = texture(picture, UV).rgb * color;
	float along = UV.x * picture_m;
	// Each crease is shared by two bands, so each draws half the stroke; both know the crease by
	// its place across the profile, so the halves swell and fade together.
	float v = UV.y * picture_m;
	vec2 a = ink_line(UV2.x, along, ink_width, ink_wobble, 0.22, floor((v - UV2.x) * 200.0 + 0.5));
	vec2 b = ink_line(UV2.y, along, ink_width, ink_wobble, 0.22, floor((v + UV2.y) * 200.0 + 0.5));
	float k = max(a.x, b.x);
	float lit = max(a.y, b.y);
	if (seam_step > 0.0) {
		float g = along / seam_step;
		float ig = floor(g + 0.5);
		float a_seam = (g - ig) * seam_step;
		float seg_h = ink_hash(vec3(floor(g), 17.3, 4.1));
		c *= 1.0 + (seg_h - 0.5) * 2.0 * panel_var;
		float aa_seam = max(fwidth(along), 1e-5);
		vec2 sc = ink_line_aa(a_seam, v, aa_seam, ink_width * 0.85, ink_wobble, 0.22, ig * 3.17 + 9.4);
		float groove = 1.0 - smoothstep(0.0, 0.010, abs(a_seam));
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
