// شريط الأثر على الأرض خلف المتسابق. UV.x عبر العرض، UV.y من القدمين (0) إلى الذيل (1).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform vec4 col_a : source_color = vec4(1.0);
uniform vec4 col_b : source_color = vec4(1.0);
uniform int mode = 0;
uniform float power = 1.0;
uniform float flow = 0.0;
// يُقرَّب من الكاميرا على خط النظر نفسه كي لا تبتلعه ألواح الطريق وتموّجاته
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - min(0.45 / max(length(v.xyz), 0.1), 0.5);
	POSITION = PROJECTION_MATRIX * v;
}
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = UV.y;
	float w = 1.0 - y * 0.55;
	float edge = 1.0 - smoothstep(w * 0.72, w, abs(x));
	vec3 c = mix(col_a.rgb, col_b.rgb, clamp(y * 1.2 + abs(x) * 0.35, 0.0, 1.0));
	float a = edge * pow(1.0 - y, 1.3);
	if (mode == 1) {
		c = mix(hue((x / w * 0.5 + 0.5) * 0.83), vec3(1.0), 0.12);
		a = edge * pow(1.0 - y, 0.9) * 0.95;
	} else if (mode == 2) {
		float n = sin(x * 9.0 + flow * 9.0 + sin(y * 14.0 - flow * 16.0) * 1.6) * 0.5 + 0.5;
		float k = clamp(1.25 - y * 1.7 - abs(x) * 0.75 + n * 0.45, 0.0, 1.0);
		c = mix(col_b.rgb, mix(col_a.rgb, vec3(1.0, 1.0, 0.85), smoothstep(0.75, 1.0, k)), smoothstep(0.25, 0.8, k));
		a = smoothstep(0.08, 0.45, k) * edge;
	} else if (mode == 3) {
		float z = abs(fract(y * 5.0 - flow * 3.0) * 2.0 - 1.0) * 1.1 - 0.55;
		float d1 = abs(x - z * w), d2 = abs(x + z * w);
		float l = (0.10 / (d1 + 0.05) + 0.07 / (d2 + 0.05)) * 0.9;
		c = mix(col_b.rgb, vec3(1.0), clamp(l - 0.35, 0.0, 1.0)) ;
		c = mix(c, col_a.rgb, 0.35);
		float band = (1.0 - smoothstep(0.35, 0.95, abs(x) / w)) * 0.55;
		c = mix(col_b.rgb * 0.85, c, clamp(l * 1.1, 0.0, 1.0));
		a = max(clamp(l, 0.0, 1.0), band) * (1.0 - y) * edge;
	} else {
		float s = 0.75 + 0.25 * sin(y * 26.0 - flow * 22.0);
		float rim = smoothstep(w * 0.45, w * 0.8, abs(x)) * edge;
		c = mix(c, vec3(1.0), rim * 0.55);
		a *= (0.62 + rim * 0.45) * s;
	}
	ALBEDO = c;
	ALPHA = clamp(a * power * 1.15, 0.0, 1.0);
}
