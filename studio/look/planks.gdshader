// The floor (marcos, 2026-12-01), laid the way a floor fitter would: planks along the room,
// 25 across so no column is cut at the side walls, ends staggered from one column to the next
// and never a piece shorter than `min_piece` against a wall. Each plank takes one of the three
// boards he painted with Gemini (textures/planks.webp, side by side, cleaned of their outline
// and grain), sometimes turned end for end, a little lighter or darker than its neighbours.
// The gaps between planks are drawn by hand in black ink. Random grime over it all.
shader_type spatial;

#include "res://look/ink.gdshaderinc"

// The three boards side by side, plain wood, edge to edge.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
uniform float grime : hint_range(0.0, 1.0) = 0.22;
uniform float grime_scale = 0.8;
uniform float mottle : hint_range(0.0, 0.5) = 0.08;
uniform float seed = 0.0;
uniform float boards = 3.0;
// The floor's corner (x, z) and size, metres: planks are laid from the walls, not from the
// origin.
uniform vec2 floor_from = vec2(-2.45, -3.4);
uniform vec2 floor_size = vec2(4.9, 6.8);
// Planks across the room, and their length, metres. They run along z.
uniform float columns = 25.0;
uniform float plank_length = 1.2;
// No piece shorter than this against a wall.
uniform float min_piece = 0.3;
// How much a plank's tone can differ from its neighbours'.
uniform float tone_jitter : hint_range(0.0, 0.3) = 0.07;
// The gaps: a black ink stroke, a little uneven, metres.
uniform float gap_width = 0.009;
uniform float gap_wobble = 0.0012;
uniform vec3 gap_color : source_color = vec3(0.02, 0.01, 0.02);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 s = vec3(seed * 17.0);
	vec2 p = world.xz - floor_from;
	float w = floor_size.x / columns;
	float L = plank_length;
	float col = floor(p.x / w);
	// The first piece in each column: staggered from its neighbours by the golden ratio, at
	// least `min_piece` long, and moved on if it would leave a sliver at the far wall.
	float first = min_piece + (L - 2.0 * min_piece) * fract(col * 0.618 + ink_hash(vec3(col, 2.0, seed)) * 0.15);
	if (mod(floor_size.y - first, L) < min_piece) {
		first += min_piece;
	}
	float along = (p.y - first) / L;
	vec2 f = vec2(fract(p.x / w), fract(along));
	vec3 id = vec3(col, floor(along), seed);
	float board = floor(ink_hash(id + 3.0) * boards);
	if (ink_hash(id + 5.0) > 0.5) {
		f = 1.0 - f;
	}
	vec2 uv = vec2((board + f.x) / boards, f.y);
	vec2 scale = vec2(1.0 / (w * boards), 1.0 / L);
	vec3 c = textureGrad(picture, uv, dFdx(world.xz) * scale, dFdy(world.xz) * scale).rgb * tint;
	c *= 1.0 + (ink_hash(id + 11.0) - 0.5) * 2.0 * tone_jitter;
	float blot = smoothstep(0.42, 0.78, ink_fbm(world * grime_scale + s));
	float fine = ink_fbm(world * grime_scale * 9.0 + s) - 0.47;
	c *= clamp(1.0 - grime * blot - mottle * fine, 0.0, 1.2);
	// The gaps: along each plank's sides, and across at its ends (not at the walls: the room's
	// corners have their own stroke).
	float side = (fract(p.x / w + 0.5) - 0.5) * w;
	float end_ = (fract(along + 0.5) - 0.5) * L;
	vec2 a = ink_line(side, p.y, gap_width, gap_wobble, 0.0, floor(p.x / w + 0.5) + 0.5);
	vec2 b = ink_line(end_, p.x, gap_width, gap_wobble, 0.0, floor(along + 0.5) * 3.7 + col * 7.0);
	float edge = min(abs(side), abs(end_));
	c *= 1.0 - 0.3 * exp(-edge / 0.01);
	c = mix(c, gap_color, max(a.x, b.x));
	ALBEDO = c;
	ROUGHNESS = roughness;
}
