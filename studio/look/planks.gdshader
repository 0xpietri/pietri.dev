// The floor (marcos, 2026-12-01; updated 2026-12-02 with local FLUX.1 Kontext woods): laid
// the way a floor fitter would — planks along the room, 25 across so no column is cut at the side
// walls, ends staggered from one column to the next and never a piece shorter than `min_piece`
// against a wall. Each plank takes one of the three hand-painted wood boards in `textures/planks.webp`
// (side by side), sometimes turned end for end, with subtle tonal variation and world-space grime.
// Plank gaps are inked with straight pen-pressure strokes (`ink_line`) congruent with the walls,
// frames, and furniture.
shader_type spatial;

#include "res://look/ink.gdshaderinc"

// The three wood boards side by side, edge to edge.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.72;
uniform float grime : hint_range(0.0, 1.0) = 0.22;
uniform float grime_scale = 0.8;
uniform float mottle : hint_range(0.0, 0.5) = 0.08;
uniform float seed = 0.0;
uniform float boards = 2.0;
// The floor's corner (x, z) and size, metres: planks are laid from the walls, not from the
// origin.
uniform vec2 floor_from = vec2(-3.0, -3.455);
uniform vec2 floor_size = vec2(6.0, 6.783);
// Planks across the room, and their length, metres. They run along z.
uniform float columns = 30.0;
uniform float plank_length = 1.2;
// No piece shorter than this against a wall.
uniform float min_piece = 0.3;
// How much a plank's tone can differ from its neighbours'.
uniform float tone_jitter : hint_range(0.0, 0.3) = 0.055;
// The gaps: straight hand-drawn pen ink strokes matching the room's other inked shaders.
uniform float gap_width = 0.0085;
uniform float gap_wobble = 0.0;
uniform float gap_fade : hint_range(0.0, 0.8) = 0.28;
uniform vec3 gap_color : source_color = vec3(0.04, 0.025, 0.065);
uniform float seam_grime : hint_range(0.0, 1.0) = 0.18;
uniform float seam_spread = 0.035;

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
	// Inset horizontal board UV slightly so mipmaps never bleed between neighbouring boards.
	float bx = mix(0.025, 0.975, f.x);
	vec2 uv = vec2((board + bx) / boards, f.y);
	vec2 scale = vec2(0.95 / (w * boards), 1.0 / L);
	vec3 c = textureGrad(picture, uv, dFdx(world.xz) * scale, dFdy(world.xz) * scale).rgb * tint;
	c *= 1.0 + (ink_hash(id + 11.0) - 0.5) * 2.0 * tone_jitter;
	float blot = smoothstep(0.42, 0.78, ink_fbm(world * grime_scale + s));
	float fine = ink_fbm(world * grime_scale * 9.0 + s) - 0.47;
	c *= clamp(1.0 - grime * blot - mottle * fine, 0.0, 1.2);

	// The gaps: along each plank's sides and ends, suppressed near the outer walls so they do not
	// double-ink against Room._corners. Use continuous pre-wrap derivatives for `ink_line_aa`
	// so `fwidth` never spikes at the `fract` midpoint wrap.
	float mask_x = step(0.025, p.x) * step(0.025, floor_size.x - p.x);
	float mask_z = step(0.025, p.y) * step(0.025, floor_size.y - p.y);
	float aa_x = max(fwidth(p.x), 1e-5);
	float aa_z = max(fwidth(p.y), 1e-5);
	float side = (fract(p.x / w + 0.5) - 0.5) * w;
	float end_ = (fract(along + 0.5) - 0.5) * L;
	vec2 a = ink_line_aa(side, p.y, aa_x, gap_width, gap_wobble, gap_fade, floor(p.x / w + 0.5) + 0.5) * mask_x;
	vec2 b = ink_line_aa(end_, p.x, aa_z, gap_width, gap_wobble, gap_fade, floor(along + 0.5) * 3.7 + col * 7.0) * mask_z;
	float ink_mask = max(a.x, b.x);
	float lit_mask = max(a.y, b.y);

	float edge = min(mix(10.0, abs(side), mask_x), mix(10.0, abs(end_), mask_z));
	float near = exp(-edge / seam_spread);
	c *= 1.0 - seam_grime * near * smoothstep(0.3, 0.7, ink_fbm(world * 6.0 + s + 9.0));
	float groove = 1.0 - smoothstep(0.0, 0.012, edge);
	c *= 1.0 - 0.16 * groove;

	c += vec3(0.018, 0.012, 0.024) * lit_mask;
	c = mix(c, gap_color, ink_mask);
	ALBEDO = c;
	ROUGHNESS = mix(roughness, 0.98, ink_mask);
	SPECULAR = 0.35 * (1.0 - ink_mask);
}
