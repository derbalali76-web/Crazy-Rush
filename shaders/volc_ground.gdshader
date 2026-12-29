// أرض البركان: بلاط حجري بنفسجي على الطريق، ورماد متشقق على الجانبين تشع شقوقه مع كل لفة (heat).
// UV = (العرض، المسافة)، UV2.x البعد عن المحور (±6 حافة)، UV2.y داخل المنجم، COLOR.r = 1 بلاط / 0 تراب منجم.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float heat = 0.0;
varying vec3 wp;
varying vec3 wn;
varying float v_big;      // تموج بعرض 80 م: يكفيه الحساب عند الرؤوس
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_big = textureLod(noise_tex, wp.zx * 0.013, 1.0).r; wn = NORMAL; }
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float n = texture(noise_tex, wp.xz * 0.06).r;
	float n2 = texture(noise_tex, wp.xz * 0.27).r;
	float big = v_big;
	float ax = abs(UV2.x);
	// بلاط متداخل غير منتظم
	vec2 q = UV * vec2(0.52, 0.60) + (vec2(n, n2) - 0.5) * 0.22;
	float row = floor(q.y);
	q.x += 0.5 * mod(row, 2.0) + h1(vec2(row, 3.0)) * 0.35;
	vec2 id = vec2(floor(q.x), row);
	vec2 f = fract(q);
	float e = min(min(f.x, 1.0 - f.x) / 0.52, min(f.y, 1.0 - f.y) / 0.60);
	float joint = smoothstep(0.075, 0.025, e + (n2 - 0.5) * 0.05);
	float hv = h1(id);
	vec3 st = mix(vec3(0.215, 0.150, 0.235), vec3(0.42, 0.285, 0.36), hv * 0.7 + n * 0.3) * (0.82 + 0.36 * n2);
	st *= 1.0 + 0.28 * smoothstep(0.17, 0.08, e) * (1.0 - joint);
	st = mix(st, vec3(0.055, 0.03, 0.07), joint);
	float hotj = joint * smoothstep(0.62 - heat * 0.26, 0.74 - heat * 0.18, big * 0.55 + n * 0.45);
	vec3 dirt = mix(vec3(0.17, 0.115, 0.13), vec3(0.34, 0.225, 0.21), n * 0.6 + n2 * 0.4);
	st = mix(dirt, st, COLOR.r);
	hotj *= COLOR.r;
	// الجوانب: رماد وصخر
	vec3 ash = mix(vec3(0.145, 0.10, 0.165), vec3(0.34, 0.235, 0.30), smoothstep(0.25, 0.75, n * 0.55 + big * 0.45)) * (0.85 + 0.3 * n2);
	float slope = smoothstep(0.78, 0.60, abs(normalize(wn).y) + (n - 0.5) * 0.2) * step(6.5, ax);
	ash = mix(ash, mix(vec3(0.10, 0.065, 0.12), vec3(0.25, 0.165, 0.22), n), slope);
	#ifdef LITE
	float cr = abs(n - big);
#else
	float cr = abs(texture(noise_tex, wp.xz * 0.024).r - texture(noise_tex, wp.zx * 0.033 + 0.4).r);
#endif
	float wd = 0.006 + 0.012 * heat;
	float crack = smoothstep(wd * 2.4, wd * 0.6, cr) * smoothstep(0.40 - heat * 0.14, 0.60 - heat * 0.12, big);
	float ed = ax - 5.9 + (n - 0.5) * 1.1 + (n2 - 0.5) * 0.5;
	float k = smoothstep(-0.10, 0.16, ed);
	st *= 1.0 - 0.35 * smoothstep(-0.6, 0.0, ed) * (1.0 - k);
	vec3 c = mix(st, ash, k);
	c = mix(c, c * vec3(1.15, 0.86, 0.70), UV2.y);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float glow = max(hotj * (1.0 - k), crack * k * (1.0 - UV2.y));
	float pulse = 0.80 + 0.20 * sin(TIME * 1.9 + wp.x * 0.13 + wp.z * 0.17);
	EMISSION = mix(vec3(0.95, 0.22, 0.03), vec3(1.0, 0.72, 0.22), glow) * glow * pulse * (0.75 + 0.65 * heat) + vec3(0.30, 0.07, 0.02) * smoothstep(0.045, 0.0, cr) * k * (0.10 + 0.22 * heat) * (1.0 - UV2.y);
}
