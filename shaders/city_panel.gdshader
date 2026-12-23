// لوح ضوئي (جسر أو مسرّع إيقاعي): on = مضاء، warn = يومض قبل الانطفاء.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(0.1, 0.85, 1.0, 1.0);
uniform float on = 1.0;
uniform float warn = 0.0;
uniform float arrows = 0.0;
void fragment() {
	vec2 u = UV;
	vec2 sz = UV2;
	vec2 ed = min(u, 1.0 - u) * sz;
	float b = smoothstep(0.16, 0.06, min(ed.x, ed.y));
	float m;
	if (arrows > 0.5) {
		float v = fract(u.y * 2.0 - TIME * 1.6 + abs(u.x - 0.5) * 1.2);
		m = smoothstep(0.0, 0.08, v) * smoothstep(0.52, 0.44, v);
	} else {
		vec2 g = abs(fract(u * sz / 1.0) - 0.5);
		m = 0.30 + 0.45 * smoothstep(0.40, 0.48, max(g.x, g.y)) + 0.35 * smoothstep(0.7, 1.0, sin(u.y * sz.y * 0.9 - TIME * 9.0));
	}
	vec3 k = mix(col.rgb, vec3(1.0, 0.25, 0.22), warn);
	float bl = mix(1.0, step(0.5, fract(TIME * 7.0)) * 0.75 + 0.25, warn);
	ALBEDO = k * (m * 0.80 * on * bl + b * mix(0.35, 1.0, on));
	ALPHA = 1.0;
}
