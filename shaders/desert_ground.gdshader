// أرض الصحراء: رمل بتموجات الريح، ودرب مدكوك، وبلاط حجر رملي (COLOR.r = 1). UV2.x البعد عن المحور (±6 حافة الطريق).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying float v_big;      // تموج بعرض 80 م: يكفيه الحساب عند الرؤوس
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_big = textureLod(noise_tex, wp.zx * 0.010, 1.0).r; wn = NORMAL; }
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float n = texture(noise_tex, wp.xz * 0.05).r;
	float n2 = texture(noise_tex, wp.xz * 0.23).r;
	float big = v_big;
	float ax = abs(UV2.x);
	float dist = length(VERTEX);
	// رمل: تموجات رفيعة متعرجة
	float rp = sin((wp.x * 0.86 + wp.z * 0.50) * 5.2 + n * 9.0 + big * 14.0);
	float fade = smoothstep(60.0, 14.0, dist);
	vec3 sand = mix(vec3(0.80, 0.50, 0.235), vec3(0.96, 0.70, 0.36), smoothstep(0.25, 0.75, big * 0.6 + n * 0.4));
	sand *= 1.0 + (0.085 * rp * fade) + (n2 - 0.5) * 0.10;
#ifdef LITE
	float pat = big * 0.5 + n * 0.5;
#else
	float pat = texture(noise_tex, wp.xz * 0.045 + 0.4).r;
#endif
	// الدرب: أفتح ومدكوك مع أثر أقدام
	vec3 path = mix(vec3(0.86, 0.60, 0.33), vec3(0.98, 0.78, 0.48), n * 0.6 + n2 * 0.4) * (1.0 - 0.12 * smoothstep(0.55, 0.62, pat));
	// بلاط
	vec2 q = UV * vec2(0.42, 0.46) + (vec2(n, n2) - 0.5) * 0.12;
	float row = floor(q.y);
	q.x += 0.5 * mod(row, 2.0) + h1(vec2(row, 3.0)) * 0.3;
	vec2 id = vec2(floor(q.x), row);
	vec2 f = fract(q);
	float e = min(min(f.x, 1.0 - f.x) / 0.42, min(f.y, 1.0 - f.y) / 0.46);
	float jt = smoothstep(0.085, 0.03, e + (n2 - 0.5) * 0.05);
	vec3 st = mix(vec3(0.74, 0.50, 0.29), vec3(0.96, 0.75, 0.47), h1(id) * 0.65 + n * 0.35) * (0.90 + 0.20 * n2);
	st *= 1.0 + 0.20 * smoothstep(0.20, 0.09, e) * (1.0 - jt);
	st = mix(st, vec3(0.34, 0.20, 0.12), jt * 0.85);
	vec3 road = mix(path, st, COLOR.r);
	float ed = ax - 6.0 + (n - 0.5) * mix(2.2, 0.35, COLOR.r) + (n2 - 0.5) * mix(0.9, 0.2, COLOR.r);
	float k = smoothstep(-0.12, 0.20, ed);
	road *= 1.0 - 0.16 * smoothstep(-0.8, 0.0, ed) * (1.0 - k);
	// المنحدرات الحادة: طبقات صخر
	float slope = smoothstep(0.80, 0.62, abs(normalize(wn).y) + (n - 0.5) * 0.14) * step(6.6, ax);
	float ly = abs(fract(wp.y * 0.17 + n * 0.55 + big * 0.7) * 2.0 - 1.0);
	vec3 rk = mix(vec3(0.60, 0.30, 0.17), vec3(0.88, 0.55, 0.30), smoothstep(0.2, 0.8, ly)) * (0.82 + 0.36 * n2);
	vec3 c = mix(road, mix(sand, rk, slope), k);
	ALBEDO = mix(c, c * vec3(0.66, 0.60, 0.66), UV2.y);
	ROUGHNESS = 1.0;
	EMISSION = vec3(1.0, 0.86, 0.55) * smoothstep(0.985, 1.0, h1(floor(wp.xz * 9.0))) * k * (1.0 - slope) * fade * 0.10;
}
