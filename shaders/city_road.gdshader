// طريق المدينة: إسفلت مبلل تنعكس فيه أضواء النيون، خطوط مسارات مضيئة ونبضات تجري مع الاتجاه.
// UV = (العرض، المسافة)، UV2 = (نصف العرض، النوع: 0 شارع، 1 سطح برج، 2 أنبوب).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float ln(float d, float w, float a) { return smoothstep(w + a, w - a, abs(d)); }
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float x = UV.x;
	float s = UV.y;
	float hw = UV2.x;
	float aa = max(fwidth(x), 0.012);
	float n = texture(noise_tex, wp.xz * 0.05).r;
	#ifdef LITE
	float n2 = n;
#else
	float n2 = texture(noise_tex, wp.xz * 0.31).r;
#endif
	vec3 c = mix(vec3(0.120, 0.110, 0.185), vec3(0.215, 0.190, 0.285), n * 0.6 + n2 * 0.4);
	vec3 e = vec3(0.0);
	#ifdef LITE
	float wet = smoothstep(0.42, 0.60, n);
#else
	float wet = smoothstep(0.42, 0.60, texture(noise_tex, wp.zx * 0.021 + 0.3).r);
#endif
	vec3 vv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float gr = pow(1.0 - clamp(abs(vv.y), 0.0, 1.0), 2.2);
	if (UV2.y > 1.5) {      // الأنبوب: ألواح زجاجية سداسية الإيقاع تتوهج عند الجدران
		vec2 q = vec2(x / 1.45, s / 2.9);
		vec2 f = abs(fract(q) - 0.5);
		vec2 fw = fwidth(q);
		float g = max(smoothstep(0.5 - 0.035 - fw.x, 0.5 - fw.x * 0.5, f.x), smoothstep(0.5 - 0.018 - fw.y, 0.5 - fw.y * 0.5, f.y));
		float wall = smoothstep(2.2, 8.0, abs(x));
		c = mix(c, vec3(0.16, 0.08, 0.34), wall);
		vec3 k = mix(vec3(0.10, 0.75, 1.0), vec3(1.0, 0.22, 0.78), 0.5 + 0.5 * sin(s * 0.045));
		e += k * g * (0.20 + 0.45 * wall);
		float cell = h1(floor(q) + 7.0);
		float wave = smoothstep(0.90, 1.0, sin(s * 0.16 - TIME * 5.0 + cell * 0.8));
		e += k * wave * step(0.45, cell) * (0.10 + 0.40 * wall);
	} else if (UV2.y > 0.5) {      // أسطح الأبراج: بلاط كبير وحواف صفراء
		vec2 q = vec2(x, s) / 3.0;
		vec2 f = abs(fract(q) - 0.5);
		vec2 fw = fwidth(q);
		c = mix(vec3(0.17, 0.17, 0.32), vec3(0.24, 0.22, 0.40), h1(floor(q)));
		c *= 1.0 - 0.45 * max(smoothstep(0.47 - fw.x, 0.5, f.x), smoothstep(0.47 - fw.y, 0.5, f.y));
	}
	// انعكاسات طولية للأضواء
	float st = texture(noise_tex, vec2(x * 0.085, s * 0.006)).r;
	float st2 = texture(noise_tex, vec2(x * 0.13 + 0.5, s * 0.009 + 0.2)).r;
	vec3 rf = vec3(0.12, 0.62, 1.0) * smoothstep(0.52, 0.72, st) + vec3(1.0, 0.22, 0.72) * smoothstep(0.54, 0.74, st2) + vec3(1.0, 0.62, 0.22) * smoothstep(0.66, 0.80, st * 0.5 + st2 * 0.5);
	e += rf * (0.10 + 0.55 * gr) * (0.45 + 0.75 * wet) * (UV2.y > 1.5 ? 0.35 : 0.62);
	// خطوط المسارات والحواف
	if (UV2.y < 1.5) {
		float dash = step(0.45, fract(s / 5.0));
		e += vec3(0.62, 0.72, 1.0) * max(ln(x - 2.0, 0.055, aa), ln(x + 2.0, 0.055, aa)) * dash * 0.75 * step(4.5, hw);
	}
	float ed = hw - abs(x);
	vec3 ec = x > 0.0 ? vec3(1.0, 0.20, 0.74) : vec3(0.10, 0.80, 1.0);
	float pulse = 0.55 + 0.9 * pow(0.5 + 0.5 * sin(s * 0.22 - TIME * 7.0), 6.0);
	ec *= x > 0.0 ? COLOR.g : COLOR.r;
	e += ec * ln(ed - 0.30, 0.075, aa) * 1.15 * pulse + ec * 0.16 * smoothstep(1.5, 0.0, ed);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = e;
}
