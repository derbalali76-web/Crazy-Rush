// شلال: خيوط ماء نازلة بطبقتين ورغوة أعلى وأسفل. UV.x عرضي 0..1، UV.y من القمة 0 إلى القاع 1، UV2 = الأبعاد بالمتر.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float alpha = 1.0;
void fragment() {
	vec2 m = vec2(UV.x * UV2.x, UV.y * UV2.y);
	float a = texture(noise_tex, vec2(m.x * 0.16, m.y * 0.022 - TIME * 0.30)).r;
	float b = texture(noise_tex, vec2(m.x * 0.42 + 0.3, m.y * 0.045 - TIME * 0.52)).r;
	float s = a * 0.6 + b * 0.4;
	vec3 col = mix(vec3(0.16, 0.66, 0.90), vec3(0.55, 0.90, 1.0), smoothstep(0.36, 0.56, s));
	col = mix(col, vec3(1.0), smoothstep(0.55, 0.66, s) * 0.95);
	float foam = smoothstep(0.80, 1.0, UV.y + (b - 0.5) * 0.25) + smoothstep(0.07, 0.0, UV.y);
	col = mix(col, vec3(1.0), clamp(foam, 0.0, 1.0));
	float ed = min(UV.x, 1.0 - UV.x) * UV2.x;
	float cut = smoothstep(0.0, 0.55, ed + (a - 0.5) * 1.1);
	if (cut < 0.35) discard;
	ALBEDO = col;
	ALPHA = clamp(mix(alpha, 1.0, smoothstep(0.50, 0.66, s) * 0.8 + foam * 0.5), 0.0, 1.0);
}
