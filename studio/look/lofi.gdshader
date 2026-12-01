// The web cabin's lo-fi finish (data/ship.json `lofi`), as a full-screen pass: blacks lifted
// towards violet, a gentle pull to the reference's palette, a vignette and film grain.
// `amount` 0 turns it off (a clean picture), 1 is the web's look.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform vec3 shadow : source_color = vec3(0.165, 0.122, 0.290);
uniform float lift = 0.22;
uniform float grain = 0.05;
uniform float vignette = 0.38;
uniform vec3 tint : source_color = vec3(0.72, 0.62, 0.95);
uniform float tint_mix = 0.12;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 o = c;
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	// Lift the darks towards the violet shadow.
	o = mix(o, max(o, shadow), lift * (1.0 - smoothstep(0.0, 0.35, luma)) * 2.0);
	// Pull the mids a little to the palette's lilac.
	o = mix(o, o * tint * 1.25, tint_mix);
	vec2 v = SCREEN_UV - 0.5;
	o *= 1.0 - vignette * smoothstep(0.25, 0.8, length(v * vec2(1.1, 1.0)));
	o += (hash(SCREEN_UV * 1000.0 + fract(TIME) * 17.0) - 0.5) * grain;
	COLOR = vec4(mix(c, o, amount), 1.0);
}
