// عناصر البركان: لون رأسي + حبيبات + ضوء غروب دافئ وظلال بنفسجية + توهج للأجزاء البرتقالية + وهج من الأسفل.
shader_type spatial;
render_mode cull_back, specular_disabled;
uniform float fade0 = 1.5;
uniform float fade_w = 2.2;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float grain = 0.22;
uniform float emit = 0.0;
uniform float hot_k = 1.0;       // 0 = ذهب معدني لا يشع
uniform float under = 0.35;
uniform vec4 tint : source_color = vec4(1.0);
uniform float cloth = 0.0;      // 1 راية معلقة من أعلى، 2 علم مثبّت من جانبه
varying vec3 v_wp;
varying vec3 v_wn;
varying float v_r;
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
	if (cloth > 0.5 && COLOR.a < 0.97) {      // قماش: موجة تكبر كلما ابتعدنا عن الطرف المثبّت، والطيات تلتقط الضوء
		bool fl = cloth > 1.5;
		float t = fl ? clamp(VERTEX.x / 1.2, 0.0, 1.0) : clamp((5.3 - VERTEX.y) / 3.1, 0.0, 1.0);
		float q = (fl ? VERTEX.x * 5.0 : t * 6.5 + VERTEX.x * 1.1) - TIME * 4.6 - fract(MODEL_MATRIX[3].x * 0.137 + MODEL_MATRIX[3].z * 0.091) * 6.28;
		float a = (fl ? 0.17 : 0.30) * t;
		VERTEX.z -= (sin(q) + 0.35 * sin(q * 1.7)) * a;
		VERTEX.x += fl ? 0.0 : sin(q * 0.55 + 0.8) * 0.22 * t;
		VERTEX.y += fl ? sin(q * 0.8) * 0.10 * t : abs(sin(q * 0.5)) * 0.12 * t;
		COLOR.rgb *= 1.0 + 0.45 * cos(q) * min(t * 1.6, 1.0);
		float dz = cos(q) * a * (fl ? 5.0 : 2.1);
		NORMAL = normalize(NORMAL + (fl ? vec3(dz, 0.0, 0.0) : vec3(0.0, -dz, 0.0)) * sign(NORMAL.z) * 1.5);
	}
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = (1.0 - COLOR.a) * 0.55 * step(cloth, 0.5);
	if (k > 0.001) {
		mat3 im = mat3(MODEL_MATRIX);      // أعمدة متعامدة: قسمة على مربع الطول بدل معكوس المصفوفة لكل رأس (والنسخة المنقولة مقياسها صفر)
		VERTEX += ((vec3(sin(TIME * 7.0 + v_r * 9.0 + p.y * 2.5), sin(TIME * 11.0 + v_r * 5.0) * 0.8, cos(TIME * 8.0 + p.y * 2.0)) * k * 0.16) * im) / max(vec3(dot(im[0], im[0]), dot(im[1], im[1]), dot(im[2], im[2])), vec3(1e-5));
	}
	v_wp = p;
	v_wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
#ifdef VLIT
	{
		float w = clamp(dot(v_wn, sun_dir) * 0.60 + 0.40, 0.0, 1.0);
		v_sun = pow(sun_col * mix(vec3(0.38, 0.28, 0.62), vec3(1.06, 0.98, 0.90), smoothstep(0.10, 0.74, w)) + amb_v, vec3(0.4545));
	}
#endif
}
void fragment() {
	float fd = clamp((length(VERTEX) - fade0) / fade_w, 0.0, 1.0);
	// الأرض تحت الكاميرا لا تشف: كانت خشبات الطريق تتنقّط شفافة أمام اللاعب في المرتفعات
	if (!(fade0 < 3.0 && v_wn.y > 0.6 && v_wp.y < CAMERA_POSITION_WORLD.y - 0.8) && fd < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	vec3 n = abs(v_wn);
	vec2 uv = n.y > max(n.x, n.z) ? v_wp.xz : (n.x > n.z ? v_wp.zy : v_wp.xy);
#ifdef LITE
	float g = texture(noise_tex, uv * 0.17).r;
#else
	float g = texture(noise_tex, uv * 0.17).r * 0.65 + texture(noise_tex, uv * 0.66).r * 0.35;
#endif
	float hot = smoothstep(0.52, 0.72, COLOR.r) * step(0.26, COLOR.g / max(COLOR.r, 0.01)) * smoothstep(0.36, 0.52, COLOR.r - COLOR.b) * hot_k;
	vec3 c = COLOR.rgb * tint.rgb * (1.0 + (g - 0.5) * 2.0 * grain * (1.0 - hot));
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))) * vec3(1.06, 0.98, 0.98), c, mix(0.74, 1.0, hot));
	float up = normalize(v_wn).y;
	ALBEDO = mix(c * mix(0.75, 1.06, smoothstep(-0.8, 0.8, up)), vec3(0.0), hot * 0.6);
	ROUGHNESS = 1.0;
	float fl = 0.86 + 0.14 * sin(TIME * 6.0 + v_r * 20.0);
	EMISSION = COLOR.rgb * hot * 1.55 * fl + COLOR.rgb * emit + vec3(0.42, 0.13, 0.03) * under * smoothstep(0.35, -0.75, up) * (0.5 + g);
#ifdef VLIT
	ALBEDO = lit(ALBEDO, EMISSION);
#endif
}
void light() {
	float w = clamp(dot(NORMAL, LIGHT) * 0.60 + 0.40, 0.0, 1.0);
	float core = smoothstep(0.10, 0.74, w) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(vec3(0.38, 0.28, 0.62), vec3(1.06, 0.98, 0.90), core);
}
