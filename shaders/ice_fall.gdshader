// شلال متجمد: أعمدة جليد زرقاء ساكنة يلمع عليها ضوء بطيء. UV.x عرضي، UV.y من القمة إلى القاع، UV2 الأبعاد بالمتر.
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 m = vec2(UV.x * UV2.x, UV.y * UV2.y);
	float a = texture(noise_tex, vec2(m.x * 0.21, m.y * 0.012)).r;
	float b = texture(noise_tex, vec2(m.x * 0.55 + 0.3, m.y * 0.03)).r;
	float rib = abs(fract(m.x * 0.62 + (a - 0.5) * 0.9) - 0.5) * 2.0;
	vec3 col = mix(vec3(0.06, 0.34, 0.74), vec3(0.32, 0.74, 0.98), smoothstep(0.1, 0.9, rib * 0.6 + a * 0.5));
	col = mix(col, vec3(0.90, 0.99, 1.0), smoothstep(0.80, 0.97, rib) * 0.75 + smoothstep(0.58, 0.70, b) * 0.45);
	col += vec3(0.20, 0.45, 0.45) * smoothstep(0.62, 0.72, texture(noise_tex, vec2(m.x * 0.05, m.y * 0.04 - TIME * 0.05)).r);
	col = mix(col, vec3(1.0), smoothstep(0.10, 0.0, UV.y + (b - 0.5) * 0.10) + smoothstep(0.88, 1.0, UV.y + (b - 0.5) * 0.2));
	float ed = min(UV.x, 1.0 - UV.x) * UV2.x;
	if (ed + (a - 0.5) * 1.6 < 0.25) discard;
	if (UV.y > 0.72 + 0.28 * rib + (b - 0.5) * 0.2) discard;
	ALBEDO = col * 0.92;
}
