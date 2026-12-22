// أرض الوادي: طريق رملي يذوب في العشب بحافة عشوائية (UV2.x = البعد الجانبي عن المحور، UV2.y = 1 داخل الكهف).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(noise_tex, wp.xz * 0.05).r;
	float n2 = texture(noise_tex, wp.xz * 0.21).r;
	float big = texture(noise_tex, wp.zx * 0.011).r;
	vec3 d = texture(dirt, wp.xz * 0.115).rgb;
	d *= 0.90 + 0.24 * big;
	// أثر مرور ناعم على طول الطريق
	float lane = smoothstep(0.55, 0.0, abs(abs(UV2.x) - 2.0) - 0.15 * (n2 - 0.5)) * 0.10;
	d *= 1.0 - lane;
	vec3 g = texture(grass, wp.xz * 0.19).rgb;
	g *= mix(vec3(0.80, 0.90, 0.74), vec3(1.12, 1.06, 0.92), big) * (0.88 + 0.26 * n);
	float e = abs(UV2.x) - 6.15 + (n - 0.5) * 2.2 + (n2 - 0.5) * 0.9;
	float k = smoothstep(-0.10, 0.16, e);
	// ظل رقيق عند حافة العشب يعطيه سماكة
	d *= 1.0 - 0.32 * smoothstep(-0.55, 0.0, e) * (1.0 - k);
	vec3 c = mix(d, g, k);
	c = mix(c, c * vec3(0.62, 0.60, 0.68), UV2.y);
	ALBEDO = c * COLOR.rgb;
	ROUGHNESS = 1.0;
}
