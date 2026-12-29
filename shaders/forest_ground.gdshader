// أرض الغابة: درب ترابي بحجارة مسطحة، طحلب فيروزي وعشب، وألواح جسور (COLOR.r = 1 ألواح، 0 درب). UV=(x,s)، UV2.x بعد جانبي ±6، UV2.y داخل نفق.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying float v_big;      // تموج بعرض 80 م: يكفيه الحساب عند الرؤوس
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_big = textureLod(noise_tex, wp.zx * 0.012, 1.0).r; wn = NORMAL; }
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float n = texture(noise_tex, wp.xz * 0.05).r;
	float n2 = texture(noise_tex, wp.xz * 0.22).r;
	float big = v_big;
	float ax = abs(UV2.x);
	// درب: تراب دافئ وحجارة خلوية مسطحة
	vec3 dirt = mix(vec3(0.27, 0.165, 0.115), vec3(0.43, 0.28, 0.185), n * 0.6 + n2 * 0.4);
	vec2 q = UV * vec2(0.62, 0.62);
#ifdef LITE
	q += (vec2(n, n2) - 0.5) * 0.7;      // الهاتف الضعيف: حجارة مصفوفة بدل الخلوية (كانت 9 دورات لكل بكسل)
	float srow = floor(q.y);
	q.x += 0.5 * mod(srow, 2.0) + h1(vec2(srow, 3.0)) * 0.3;
	vec2 id = vec2(floor(q.x), srow);
	vec2 sf = fract(q);
	float edge = min(min(sf.x, 1.0 - sf.x), min(sf.y, 1.0 - sf.y)) * 1.3 + (n2 - 0.5) * 0.10;
	float st = smoothstep(0.07, 0.15, edge) * step(0.22, h1(id + 3.1));
#else
	vec2 ip = floor(q);
	float d1 = 9.0; float d2 = 9.0; vec2 id = vec2(0.0);
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 c = ip + vec2(float(i), float(j));
		vec2 o = c + 0.5 + (vec2(h1(c), h1(c + 7.7)) - 0.5) * 0.72;
		float dd = length(q - o);
		if (dd < d1) { d2 = d1; d1 = dd; id = c; } else if (dd < d2) { d2 = dd; }
	}
	float edge = d2 - d1 + (n2 - 0.5) * 0.10;
	float st = smoothstep(0.07, 0.15, edge) * step(0.22, h1(id + 3.1));
#endif
	vec3 stone = mix(vec3(0.40, 0.36, 0.40), vec3(0.62, 0.55, 0.52), h1(id)) * (0.86 + 0.28 * n2);
	stone *= 1.0 + 0.22 * smoothstep(0.24, 0.14, edge);
	vec3 path = mix(dirt * mix(1.0, 0.72, smoothstep(0.02, 0.07, edge) * (1.0 - st)), stone, st);
	// ألواح خشب عرضية بمسامير
	float row = UV.y * 1.72;
	float ri = floor(row);
	float rf = fract(row);
	#ifdef LITE
	float grain = n2;
#else
	float grain = texture(noise_tex, vec2(UV.x * 0.10 + h1(vec2(ri, 1.0)) * 5.0, row * 0.42)).r;
#endif
	vec3 wood = mix(vec3(0.38, 0.215, 0.125), vec3(0.64, 0.40, 0.225), h1(vec2(ri, 4.0)) * 0.55 + grain * 0.45);
	float gap = smoothstep(0.05, 0.015, min(rf, 1.0 - rf));
	wood *= 1.0 + 0.20 * smoothstep(0.16, 0.06, rf);
	wood = mix(wood, vec3(0.10, 0.055, 0.045), gap);
	float nail = smoothstep(0.075, 0.05, length(vec2(ax - 5.2, (rf - 0.5) * 0.58)));
	wood = mix(wood, vec3(0.16, 0.13, 0.14), nail);
	vec3 road = mix(path, wood, COLOR.r);
	// طحلب وعشب
	vec3 g = texture(grass, wp.xz * 0.17).rgb;
	g = g * mix(vec3(0.34, 0.72, 0.62), vec3(0.66, 0.98, 0.70), big) * (0.80 + 0.36 * n);
	float e = ax - 6.0 + ((n - 0.5) * 2.4 + (n2 - 0.5) * 1.0) * (1.0 - COLOR.r);
	float k = smoothstep(-0.10, 0.16, e) * (1.0 - COLOR.r * step(ax, 6.9));
	road *= 1.0 - 0.30 * smoothstep(-0.7, 0.0, e) * (1.0 - k) * (1.0 - COLOR.r);
	float slope = smoothstep(0.80, 0.62, abs(normalize(wn).y) + (n - 0.5) * 0.16) * step(6.5, ax);
	#ifdef LITE
	float ly = n;
#else
	float ly = texture(noise_tex, vec2(wp.x + wp.z, wp.y * 2.0) * 0.07).r;
#endif
	vec3 rk = mix(vec3(0.12, 0.17, 0.23), vec3(0.32, 0.41, 0.46), ly) * (0.8 + 0.4 * n2);
	rk = mix(rk, vec3(0.13, 0.36, 0.27), smoothstep(0.55, 0.75, n));
	vec3 c = mix(road, mix(g, rk, slope), k);
	ALBEDO = mix(c, c * vec3(0.62, 0.78, 0.92), UV2.y);
	ROUGHNESS = 1.0;
	// بقع طحلب مضيء صغيرة بعيدًا عن الدرب
	float gl = smoothstep(0.985, 1.0, h1(floor(wp.xz * 2.2))) * k * (1.0 - slope);
	EMISSION = vec3(0.10, 0.85, 0.75) * gl * 0.55;
}
