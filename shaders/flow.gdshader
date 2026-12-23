// تيار سريع على سطح النهر: خطوط رغوة وأسهم تجري للأمام. UV.x عرض 0..1، UV.y بالأمتار.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float y = UV.y - TIME * 9.0;
	float ch = fract((y + x * 1.6) / 4.0);
	float arrow = smoothstep(0.0, 0.05, ch) * smoothstep(0.26, 0.18, ch) * smoothstep(0.86, 0.74, x);
	float st = smoothstep(0.60, 0.72, texture(noise_tex, vec2(UV.x * 0.55, y * 0.018)).r);
	float ends = COLOR.a;
	ALBEDO = mix(vec3(0.50, 1.0, 0.95), vec3(1.0, 0.95, 0.42), arrow);
	ALPHA = (arrow * 0.85 + st * 0.35 + 0.26) * smoothstep(1.0, 0.80, x) * ends;
}
