// عناصر المدينة: ألفا اللون = نوع السطح (1 صلب، 0 نيون، 0.5 جدار نوافذ يُرسم هنا).
shader_type spatial;
render_mode cull_back, specular_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float emit = 0.0;
uniform float win = 1.0;
uniform float fade0 = 1.5;
uniform float fade_w = 2.4;
uniform vec4 tint : source_color = vec4(1.0);
varying vec3 v_l;
varying vec3 v_n;
varying flat float v_r;
varying float v_up;
varying float v_k;
varying float v_y;
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
#ifdef VLIT
// نسخة بمرور واحد: ضوء الشمس يُحسب عند الرؤوس. المحرك يرسم الشمس ذات الظل في مرور ثانٍ يُجمع بعد ترميز sRGB، والألوان هنا بذلك الترميز، فالجمع مباشر.
global uniform vec3 sun_dir;
global uniform vec3 sun_col;
global uniform vec3 amb_col;
global uniform vec3 amb_v;
global uniform vec3 refl;      // انعكاس السماء الخافت الذي يضيفه المحرك
varying vec3 v_sun;
vec3 lit(vec3 a, vec3 e) { return a * v_sun + pow(pow(a, vec3(2.2)) * amb_col + pow(e, vec3(2.2)) + refl, vec3(0.4545)); }
#endif
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	v_r = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	v_l = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_n = NORMAL;
	v_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	v_k = COLOR.a;
	v_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
#ifdef VLIT
	{
		float w = clamp(dot(normalize(MODEL_NORMAL_MATRIX * NORMAL), sun_dir) * 0.60 + 0.40, 0.0, 1.0);
		v_sun = pow(sun_col * mix(vec3(0.42, 0.34, 0.80), vec3(1.0), smoothstep(0.10, 0.74, w)) + amb_v, vec3(0.4545));
	}
#endif
}
void fragment() {
	float dist = length(VERTEX);
	float fd = clamp((dist - fade0) / fade_w, 0.0, 1.0);
	if (!(fade0 < 3.0 && v_up > 0.6 && v_y < CAMERA_POSITION_WORLD.y - 0.8) && fd < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	vec3 c = COLOR.rgb * tint.rgb;
	vec3 e = c * emit;
	if (v_k < 0.25) {
		float p = 0.90 + 0.10 * sin(TIME * 3.0 + v_r * 20.0 + v_l.y * 0.4);
		e = COLOR.rgb * 1.30 * p + vec3(0.10);
		c *= 0.2;
	} else if (v_k < 0.75) {
		vec3 n = abs(v_n);
		vec2 q = vec2(n.x > n.z ? v_l.z : v_l.x, v_l.y) / vec2(1.55, 2.3);
		vec2 id = floor(q);
		vec2 f = fract(q);
		vec2 fw = fwidth(q);
		float sm = max(fw.x, fw.y);
		vec2 w = smoothstep(vec2(0.16) - fw, vec2(0.16) + fw, f) * smoothstep(vec2(0.84) + fw, vec2(0.84) - fw, f);
		float r = h1(id + floor(v_r * 97.0) + step(n.z, n.x) * 17.0);
		float band = h1(vec2(id.y, floor(v_r * 53.0)));
		float on = step(0.60 - 0.22 * step(0.80, band), r) * win;
		float far = smoothstep(0.35, 0.95, sm);
		float m = mix(w.x * w.y * on, 0.22, far);
		vec3 lc = r > 0.93 ? vec3(1.0, 0.36, 0.80) : r > 0.80 ? vec3(0.34, 0.86, 1.0) : mix(vec3(1.0, 0.72, 0.34), vec3(1.0, 0.86, 0.60), band);
		lc = mix(lc, vec3(0.75, 0.62, 0.80), far);
		c *= mix(1.0, 0.55, w.x * w.y * (1.0 - far));
		c += vec3(0.07, 0.03, 0.12) * smoothstep(26.0, 0.0, v_l.y);
		e = lc * m * (0.62 + 0.38 * fract(r * 31.0)) * 0.95 + c * 0.30;
	} else {
		e += vec3(0.05, 0.10, 0.20) * smoothstep(0.2, -0.9, v_up) + c * 0.10;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = e;
#ifdef VLIT
	ALBEDO = lit(ALBEDO, EMISSION);
#endif
}
void light() {
	float w = clamp(dot(NORMAL, LIGHT) * 0.60 + 0.40, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(vec3(0.42, 0.34, 0.80), vec3(1.0), smoothstep(0.10, 0.74, w) * ATTENUATION);
}
