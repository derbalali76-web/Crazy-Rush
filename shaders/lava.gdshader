// حمم سائلة: قشور داكنة تنجرف فوق توهج أصفر برتقالي. flow = اتجاه الجريان بمحاور UV، fall = 1 لشلال الحمم.
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 flow = vec2(0.10, 0.06);
uniform float fall = 0.0;
uniform float bright = 1.0;
void vertex() { if (fall < 0.5) VERTEX.y += 0.10 * sin(TIME * 1.3 + VERTEX.x * 0.21 + VERTEX.z * 0.17); }
void fragment() {
	vec2 u = fall > 0.5 ? vec2(UV.x * UV2.x * 0.22, UV.y * UV2.y * 0.05) : UV * 0.060;
	vec2 f = flow * TIME;
	float a = texture(noise_tex, u + f * 0.35).r;
	float b = texture(noise_tex, u * 2.1 - f * 0.22 + a * 0.10).r;
	float s = a * 0.62 + b * 0.38;
	float ridge = 1.0 - smoothstep(0.0, 0.085, abs(a - b * 0.55 - 0.23));
	vec3 col = mix(vec3(0.88, 0.17, 0.015), vec3(1.0, 0.52, 0.05), smoothstep(0.36, 0.60, s));
	col = mix(col, vec3(1.0, 0.90, 0.42), smoothstep(0.57, 0.70, s) + ridge * 0.55);
	float crust = smoothstep(0.43, 0.33, s) * (fall > 0.5 ? 0.45 : 0.90);
	col = mix(col, vec3(0.20, 0.045, 0.05), crust);
	if (fall > 0.5) {
		float ed = min(UV.x, 1.0 - UV.x) * UV2.x;
		if (ed + (a - 0.5) * 1.8 < 0.30) discard;
		col = mix(col, vec3(1.0, 0.92, 0.50), smoothstep(0.86, 1.0, UV.y + (b - 0.5) * 0.25) + smoothstep(0.08, 0.0, UV.y));
	}
	ALBEDO = col * bright;
}
