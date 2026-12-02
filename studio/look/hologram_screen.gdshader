// Translucent 9:16 vertical hologram display shader (marcos, 2026-12-02).
// Keeps the glass field dark and transparent so stars show through, while pushing
// alpha-masked planetary & telemetry graphics into HDR bloom for real glow.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D screen_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 holo_tint : source_color = vec3(0.498, 0.973, 1.0);
uniform float tint_mix : hint_range(0.0, 1.0) = 0.22;
uniform float base_opacity : hint_range(0.0, 1.0) = 0.18;
uniform float content_opacity : hint_range(0.0, 1.0) = 0.96;
uniform float brightness : hint_range(0.1, 4.0) = 1.85;
uniform float border_width : hint_range(0.002, 0.04) = 0.0075;
uniform float scanline_density : hint_range(20.0, 500.0) = 180.0;
uniform float scanline_strength : hint_range(0.0, 0.5) = 0.08;
uniform float fresnel_boost : hint_range(0.0, 1.0) = 0.28;
uniform float flicker : hint_range(0.0, 0.2) = 0.02;
uniform float aspect = 0.5625;

void fragment() {
	vec4 tex = texture(screen_tex, UV);
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float content_mask = smoothstep(0.03, 0.92, tex.a);

	// Uniform-aspect edge distance in normalized-height units.
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	vec2 half_ext = vec2(aspect * 0.5, 0.5);
	vec2 edge_dist = half_ext - abs(p);
	float d_in = min(edge_dist.x, edge_dist.y);

	// Sleek perimeter line + crisp glowing corner L-brackets.
	float rim_line = 1.0 - smoothstep(border_width * 0.22, border_width * 0.72, abs(d_in - border_width * 0.55));
	float outer_fade = smoothstep(0.0, border_width * 0.4, d_in);
	float in_corner_x = step(half_ext.x - 0.075, abs(p.x));
	float in_corner_y = step(half_ext.y - 0.075, abs(p.y));
	float bracket = (1.0 - smoothstep(border_width * 0.30, border_width * 0.95, abs(d_in - border_width * 0.55)))
		* max(in_corner_x * step(edge_dist.y, border_width * 1.4), in_corner_y * step(edge_dist.x, border_width * 1.4));
	float border_mask = clamp(rim_line * 0.42 + bracket * 0.92, 0.0, 1.0);

	// Subtle horizontal scanlines and gentle power shimmer.
	float scan = 1.0 - scanline_strength * (0.5 + 0.5 * sin(UV.y * scanline_density * 6.2831853 + TIME * 2.5));
	float pulse = 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 11.3));

	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(1.0 - clamp(ndotv, 0.0, 1.0), 2.4) * fresnel_boost;

	// Dark deep-space cyan backing (zero bloom) vs. HDR-boosted graphic lines (real bloom).
	vec3 glass_bg = vec3(0.012, 0.045, 0.075) + holo_tint * fresnel * 0.25;
	vec3 content_col = mix(tex.rgb, holo_tint * max(lum * 1.15, 0.35), tint_mix);
	float hdr_boost = brightness * mix(1.0, 1.55, smoothstep(0.45, 0.95, lum));
	vec3 glowing_content = content_col * hdr_boost * scan * pulse;

	vec3 col = mix(glass_bg, glowing_content, content_mask);
	col = mix(col, holo_tint * 1.45 * pulse, border_mask);

	float alpha = mix(base_opacity + fresnel * 0.12, content_opacity, content_mask);
	alpha = max(alpha, border_mask * 0.88);
	alpha *= mix(0.35, 1.0, outer_fade);

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
