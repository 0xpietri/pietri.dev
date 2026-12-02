// Soft uniform additive holographic halo sweeping gently beneath all 3 workstation wings.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec3 beam_color : source_color = vec3(0.498, 0.973, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 0.15;
uniform float flicker : hint_range(0.0, 0.2) = 0.02;

void fragment() {
	// glTF flips V: UV.y = 1.0 is at the emitter base, UV.y = 0.0 is at the wing bottom edge.
	float from_emitter = clamp(UV.y, 0.0, 1.0);
	float vert = pow(from_emitter, 1.25) * smoothstep(0.0, 0.92, from_emitter);
	float horiz = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.86, 1.0, UV.x));
	float shimmer = 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 11.3));
	float alpha = clamp(vert * horiz * intensity * shimmer, 0.0, 1.0);

	// blend_add multiplies ALBEDO by ALPHA.
	ALBEDO = beam_color;
	ALPHA = alpha;
}
