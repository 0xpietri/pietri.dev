// The floor (marcos, 2026-12-01: "si en el piso generamos dos o tres rectangulos de madera y los
// intercalamos"): planks laid in world space, each one of the three boards he painted with Gemini
// (textures/planks.webp, side by side), sometimes turned end for end, a little lighter or darker
// than its neighbours, with staggered ends. The boards bring their own straight inked outline.
// Random grime over it all.
shader_type spatial;

#include "res://look/ink.gdshaderinc"

// The three boards side by side, each drawn whole with its outline.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.7;
uniform float grime : hint_range(0.0, 1.0) = 0.22;
uniform float grime_scale = 0.8;
uniform float mottle : hint_range(0.0, 0.5) = 0.08;
uniform float seed = 0.0;
uniform float boards = 3.0;
// A plank's size, metres (the painted boards are about 6.8 times longer than wide). They run
// along z.
uniform vec2 plank = vec2(0.2, 1.36);
// How much a plank's tone can differ from its neighbours'.
uniform float tone_jitter : hint_range(0.0, 0.3) = 0.06;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 s = vec3(seed * 17.0);
	// Which plank: its column across x, then its place along z, each column shifted at random.
	float col = floor(world.x / plank.x);
	float along = world.z / plank.y + ink_hash(vec3(col, 2.0, seed));
	vec2 f = vec2(fract(world.x / plank.x), fract(along));
	vec3 id = vec3(col, floor(along), seed);
	float board = floor(ink_hash(id + 3.0) * boards);
	if (ink_hash(id + 5.0) > 0.5) {
		f = 1.0 - f;
	}
	vec2 uv = vec2((board + f.x) / boards, f.y);
	vec2 scale = vec2(1.0 / (plank.x * boards), 1.0 / plank.y);
	vec3 c = textureGrad(picture, uv, dFdx(world.xz) * scale, dFdy(world.xz) * scale).rgb * tint;
	c *= 1.0 + (ink_hash(id + 11.0) - 0.5) * 2.0 * tone_jitter;
	float blot = smoothstep(0.42, 0.78, ink_fbm(world * grime_scale + s));
	float fine = ink_fbm(world * grime_scale * 9.0 + s) - 0.47;
	c *= clamp(1.0 - grime * blot - mottle * fine, 0.0, 1.2);
	ALBEDO = c;
	ROUGHNESS = roughness;
}
