// فقاعة صابون: حافة لامعة بألوان قوس قزح ووسط شفاف
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled;
varying vec3 lp;
void vertex() {
	lp = VERTEX;
	VERTEX *= 1.0 + 0.03 * sin(TIME * 6.0 + VERTEX.y * 5.0);
}
void fragment() {
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 rb = 0.72 + 0.28 * cos(6.283 * (f * 1.6 + lp.y * 0.35 + TIME * 0.12) + vec3(0.0, 2.1, 4.2));
	float spec = smoothstep(0.93, 0.97, dot(normalize(NORMAL), normalize(vec3(-0.45, 0.62, 0.62))));
	ALBEDO = mix(vec3(0.55, 0.85, 1.0), rb, 0.65) + spec;
	ALPHA = clamp(pow(f, 2.2) * 0.95 + 0.10 + spec, 0.0, 0.96);
}
