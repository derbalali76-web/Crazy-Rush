// ثلج الطريق وجوانبه. UV2.x البعد عن المحور (±6 حافة)، UV2.y داخل الكهف، COLOR.r = 1 ثلج / 0 جليد.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying float ice;
varying float v_big;      // تموج بعرض 80 م: يكفيه الحساب عند الرؤوس
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_big = textureLod(noise_tex, wp.zx * 0.012, 1.0).r; wn = NORMAL; ice = 1.0 - COLOR.r; }
void fragment() {
	float n = texture(noise_tex, wp.xz * 0.05).r;
	float n2 = texture(noise_tex, wp.xz * 0.23).r;
	float big = v_big;
	float ax = abs(UV2.x);
	// الطريق: ثلج مضغوط أزرق بخطوط تزلج لامعة
	vec3 road = mix(vec3(0.42, 0.62, 0.90), vec3(0.60, 0.78, 0.98), n * 0.7 + big * 0.3);
	float tr = 0.0;
	for (int i = 0; i < 3; i++) {
		float c = float(i) * 1.7 - 1.7 + sin(UV.y * (0.045 + 0.013 * float(i)) + float(i) * 2.1) * 1.7 + sin(UV.y * 0.11 + float(i)) * 0.35;
		tr += smoothstep(0.13, 0.05, abs(abs(UV2.x - c) - 0.24));
	}
	road = mix(road, vec3(0.86, 0.95, 1.0), clamp(tr, 0.0, 1.0) * 0.55);
	// الجليد: عمق فيروزي وشقوق بيضاء
	#ifdef LITE
	float cr = abs(n - big);
#else
	float cr = abs(texture(noise_tex, wp.xz * 0.031).r - texture(noise_tex, wp.zx * 0.043 + 0.4).r);
#endif
	float crack = smoothstep(0.022, 0.004, cr);
	vec3 ic = mix(vec3(0.10, 0.42, 0.78), vec3(0.34, 0.76, 0.96), smoothstep(0.30, 0.70, big * 0.5 + n * 0.5));
	ic = mix(ic, vec3(0.90, 0.98, 1.0), crack * 0.55 + smoothstep(0.62, 0.74, n2) * 0.28 + clamp(tr, 0.0, 1.0) * 0.30);
	float ik = smoothstep(0.30, 0.62, ice + (n - 0.5) * 0.5 * step(0.02, ice));
	road = mix(road, ic, ik);
	// الثلج الجانبي
	vec3 sn = mix(vec3(0.74, 0.84, 1.0), vec3(1.0, 1.0, 1.0), smoothstep(0.25, 0.75, n * 0.6 + big * 0.4));
	sn *= 0.95 + 0.10 * n2;
	float st = smoothstep(0.74, 0.58, abs(normalize(wn).y) + (n - 0.5) * 0.20) * step(13.0, ax);
	sn = mix(sn, mix(vec3(0.15, 0.20, 0.36), vec3(0.34, 0.42, 0.64), n), st);
	sn = mix(sn, ic, ik * step(7.0, ax));
	float e = ax - 5.9 + (n - 0.5) * 1.3 + (n2 - 0.5) * 0.6;
	float k = smoothstep(-0.12, 0.18, e);
	road *= 1.0 - 0.25 * smoothstep(-0.6, 0.0, e) * (1.0 - k);
	vec3 c = mix(road, sn, k);
	c = mix(c, c * vec3(0.80, 1.05, 1.25), UV2.y * 0.6);
	// شفق ينعكس على الثلج والجليد
	#ifdef LITE
	float au = big;
#else
	float au = texture(noise_tex, wp.xz * 0.006 + vec2(TIME * 0.004, 0.0)).r;
#endif
	ALBEDO = c;
#ifdef LITE
	float sp = 0.0;
#else
	vec2 sg = wp.xz * 7.0; vec2 si = floor(sg); float sh = fract(sin(dot(si, vec2(12.9898, 78.233))) * 43758.5453);
	float sp = step(0.965, sh) * smoothstep(0.22, 0.06, length(fract(sg) - 0.5)) * smoothstep(0.2, 1.0, sin(TIME * 2.2 + sh * 900.0)) * smoothstep(24.0, 5.0, length(VERTEX));
#endif
	EMISSION = vec3(0.02, 0.17, 0.20) * smoothstep(0.42, 0.70, au) * (0.25 + 0.75 * ik) * (1.0 - UV2.y) + vec3(0.75) * sp * (1.0 - st) + ic * ik * 0.10;
	ROUGHNESS = 1.0;
}
