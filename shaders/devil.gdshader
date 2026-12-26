// زوبعة رمل: مخروط شفاف بأشرطة دوّارة.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void vertex() {
	float h = UV.y;
	VERTEX.x += sin(TIME * 3.1 + h * 5.0) * 0.32 * h;
	VERTEX.z += cos(TIME * 2.6 + h * 4.0) * 0.32 * h;
}
void fragment() {
	float n = texture(noise_tex, vec2(UV.x * 1.0 + TIME * 0.9 + UV.y * 0.5, UV.y * 0.55 - TIME * 0.25)).r;
	float b = smoothstep(0.36, 0.66, n + 0.10 * sin((UV.x * 2.0 + UV.y * 1.6 + TIME * 1.4) * 6.2832));
	ALBEDO = mix(vec3(0.80, 0.52, 0.28), vec3(1.0, 0.88, 0.62), b);
	ALPHA = (b * 0.80 * smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.70, UV.y) + 0.10 * smoothstep(1.0, 0.5, UV.y)) * mix(0.12, 1.0, smoothstep(4.5, 12.0, -VERTEX.z));      // لا تحجب الشاشة حين تمر بها الكاميرا
}
