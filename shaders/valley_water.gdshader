// ماء كرتوني فيروزي: خلايا رغوة متحركة وبريق. flow = اتجاه الجريان بمحاور UV.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_opaque;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 deep : source_color = vec4(0.05, 0.52, 0.72, 1.0);
uniform vec4 light_c : source_color = vec4(0.20, 0.82, 0.88, 1.0);
uniform vec2 flow = vec2(0.0, 0.12);
uniform float alpha = 1.0;
uniform float cells = 0.32;
vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float cell(vec2 p) {
	vec2 i = floor(p), f = fract(p); float a = 8.0, b = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)); vec2 o = h2(i + g); o = 0.5 + 0.4 * sin(TIME * 0.7 + 6.283 * o);
		float d = length(g + o - f); if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return b - a;
}
void fragment() {
	vec2 u = UV + flow * TIME;
	float n = texture(noise_tex, u * 0.13).r;
	float c = cell(u * cells + (n - 0.5) * 0.9);
	float line = 1.0 - smoothstep(0.03, 0.10, c);
	float gl = smoothstep(0.62, 0.80, texture(noise_tex, u * vec2(0.10, 0.034) + TIME * 0.02).r);
	vec3 col = mix(deep.rgb, light_c.rgb, smoothstep(0.25, 0.75, n) * 0.8 + 0.1);
	col = mix(col, vec3(0.88, 0.99, 1.0), line * 0.55 + gl * 0.30);
	float edge = UV2.x;
	col = mix(col, vec3(1.0), smoothstep(0.55, 1.0, edge + (n - 0.5) * 0.5));
	ALBEDO = col;
	ALPHA = clamp(alpha + line * 0.25 * step(alpha, 0.99) + smoothstep(0.6, 1.0, edge) * 0.5 * step(alpha, 0.99), 0.0, 1.0);
}
