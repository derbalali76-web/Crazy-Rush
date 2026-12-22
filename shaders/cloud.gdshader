// غيوم قطنية: حواف تتلاشى حسب زاوية النظر بدل كتل صلبة.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_back, fog_disabled;
varying vec3 wn;
void vertex() { wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(vec3(0.74, 0.85, 0.97), vec3(1.0, 1.0, 1.0), smoothstep(-0.6, 0.35, normalize(wn).y));
	ALPHA = smoothstep(0.10, 0.62, f) * 0.94;
}
