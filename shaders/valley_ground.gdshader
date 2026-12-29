// أرض الوادي: طريق رملي يذوب في العشب بحافة عشوائية (UV2.x = البعد الجانبي عن المحور، UV2.y = 1 داخل الكهف).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying float v_big;      // تموج بعرض 80 م: يكفيه الحساب عند الرؤوس
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_big = textureLod(noise_tex, wp.zx * 0.011, 1.0).r; wn = NORMAL; }
void fragment() {
	float n = texture(noise_tex, wp.xz * 0.05).r;
	float n2 = texture(noise_tex, wp.xz * 0.21).r;
	float big = v_big;
	vec3 d = texture(dirt, wp.xz * 0.115).rgb;
	d *= 0.90 + 0.24 * big;
	// أثر مرور ناعم على طول الطريق
	float rx = abs(UV2.x) - 1.9 - (n - 0.5) * 0.8;
	d *= 1.0 - 0.16 * smoothstep(0.42, 0.10, abs(rx));                       // أثر عجلات
	d *= 1.0 + 0.10 * smoothstep(0.24, 0.05, abs(abs(rx) - 0.46));           // حافة مضيئة للأثر
	// ألواح ترابية مسطحة متشققة: بقع بحواف واضحة كما في المرجع
	#ifdef LITE
	float sl = n * 0.7 + n2 * 0.3;
#else
	float sl = texture(noise_tex, wp.xz * 0.045 + 0.37).r * 0.7 + n2 * 0.3;
#endif
	float slab = smoothstep(0.55, 0.60, sl);
	d *= 1.0 - 0.085 * slab;
	d *= mix(vec3(1.0), vec3(1.05, 0.97, 0.88), 0.8);
	vec3 g = texture(grass, wp.xz * 0.19).rgb;
	g *= mix(vec3(0.80, 0.90, 0.74), vec3(1.12, 1.06, 0.92), big) * (0.88 + 0.26 * n);
	float e = abs(UV2.x) - 6.15 + (n - 0.5) * 2.2 + (n2 - 0.5) * 0.9;
	float k = smoothstep(-0.10, 0.16, e);
	// ظل رقيق عند حافة العشب يعطيه سماكة
	d *= 1.0 - 0.32 * smoothstep(-0.55, 0.0, e) * (1.0 - k);
	// المنحدرات الحادة صخر
	float st = smoothstep(0.80, 0.66, abs(normalize(wn).y) + (n - 0.5) * 0.18) * step(6.5, abs(UV2.x));
	#ifdef LITE
	vec3 rk = mix(vec3(0.16, 0.17, 0.18), vec3(0.36, 0.37, 0.37), n) * (0.75 + 0.5 * n2);
#else
	vec3 rk = mix(vec3(0.16, 0.17, 0.18), vec3(0.36, 0.37, 0.37), n) * (0.75 + 0.5 * texture(noise_tex, vec2(wp.x + wp.z, wp.y * 2.2) * 0.09).r);
#endif
	g = mix(g, rk, st);
	vec3 c = mix(d, g, k);
	c = mix(c, c * vec3(0.62, 0.60, 0.68), UV2.y);
	// بقع ضوء تعبر الأوراق: ظلال ناعمة تتحرك ببطء، تزداد نحو الأشجار
	#ifdef LITE
	float dp = big * 0.62 + n2 * 0.38;
#else
	float dp = texture(noise_tex, wp.xz * 0.034 + vec2(TIME * 0.0016, 0.0)).r * 0.62 + texture(noise_tex, wp.zx * 0.11 - vec2(TIME * 0.0022, 0.0)).r * 0.38;
#endif
	float sh = smoothstep(0.53, 0.45, dp) * smoothstep(3.0, 8.5, abs(UV2.x)) * (1.0 - UV2.y);
	c *= mix(vec3(1.0), vec3(0.62, 0.70, 0.80), sh * 0.8);
	ALBEDO = c * COLOR.rgb;
	ROUGHNESS = 1.0;
}
