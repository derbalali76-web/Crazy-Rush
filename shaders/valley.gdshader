// عناصر الوادي: لون رأسي مخبوز + ضربات فرشاة إجرائية من نسيج واحد + إضاءة ناعمة دافئة/باردة + تمايل (1-ألفا).
shader_type spatial;
render_mode cull_back, specular_disabled;
uniform float fade0 = 1.5;
uniform float fade_w = 2.2;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float grain = 0.30;
uniform float grain_scale = 0.22;
uniform float sway = 0.10;
uniform float emit = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float cloth = 0.0;      // 1 راية معلقة من أعلى، 2 علم مثبّت من جانبه
varying vec3 v_wp;
varying vec3 v_wn;
varying float v_r;
varying float v_leaf;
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
	float k = (1.0 - COLOR.a) * sway * step(cloth, 0.5);
	if (k > 0.001) {
		float w = sin(TIME * 1.5 + o.x * 0.35 + p.y * 0.55 + p.x * 0.4) + 0.45 * sin(TIME * 3.7 + p.z * 1.3 + p.x);
		vec3 d = vec3(w, w * 0.35, w * 0.7) * k * 2.4;
		mat3 im = mat3(MODEL_MATRIX);      // أعمدة متعامدة: قسمة على مربع الطول بدل معكوس المصفوفة لكل رأس (والنسخة المنقولة مقياسها صفر)
		VERTEX += (d * im) / max(vec3(dot(im[0], im[0]), dot(im[1], im[1]), dot(im[2], im[2])), vec3(1e-5));
	}
	v_leaf = clamp((1.0 - COLOR.a) * 5.0, 0.0, 1.0);
	v_wp = p;
	v_wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
#ifdef VLIT
	{
		float w = clamp(dot(v_wn, sun_dir) * 0.62 + 0.38, 0.0, 1.0);
		vec3 l = mix(vec3(0.30, 0.36, 0.52), vec3(1.0, 0.97, 0.88), smoothstep(0.08, 0.72, w)) + vec3(0.26, 0.21, 0.10) * smoothstep(0.70, 1.0, w);
		float tr = dot(normalize(CAMERA_POSITION_WORLD - p), -sun_dir) * 0.5 + 0.5;
		v_sun = pow(sun_col * (l + vec3(0.55, 0.62, 0.12) * tr * tr * v_leaf) + amb_v, vec3(0.4545));
	}
#endif
}
void fragment() {
	float fd = clamp((length(VERTEX) - fade0) / fade_w, 0.0, 1.0);
	// الأرض تحت الكاميرا لا تشف: كانت خشبات الطريق تتنقّط شفافة أمام اللاعب في المرتفعات
	if (!(fade0 < 3.0 && v_wn.y > 0.6 && v_wp.y < CAMERA_POSITION_WORLD.y - 0.8) && fd < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	vec3 n = abs(v_wn);
	vec2 uv = n.y > max(n.x, n.z) ? v_wp.xz : (n.x > n.z ? v_wp.zy * vec2(1.0, 0.62) : v_wp.xy * vec2(1.0, 0.62));
#ifdef LITE
	float g = texture(noise_tex, uv * grain_scale).r;
#else
	float g = texture(noise_tex, uv * grain_scale).r * 0.65 + texture(noise_tex, uv * grain_scale * 3.7).r * 0.35;
#endif
	vec3 c = COLOR.rgb * tint.rgb;
	c *= 1.0 + (g - 0.5) * 2.0 * grain;
	c *= vec3(1.0 + (v_r - 0.5) * 0.10, 1.0, 1.0 - (v_r - 0.5) * 0.12);
	float up = normalize(v_wn).y;
	ALBEDO = c * mix(0.80, 1.06, smoothstep(-0.8, 0.9, up));
	ROUGHNESS = 1.0;
	// التوهج للأجزاء المضيئة فقط (زجاج الفانوس أصفر ساطع)
	EMISSION = COLOR.rgb * emit * (emit > 0.9 ? smoothstep(0.42, 0.58, COLOR.g) * step(COLOR.b * 1.7, COLOR.r) : 1.0);
#ifdef VLIT
	ALBEDO = lit(ALBEDO, EMISSION);
#endif
}
void light() {
	float w = clamp(dot(NORMAL, LIGHT) * 0.62 + 0.38, 0.0, 1.0);
	float core = smoothstep(0.08, 0.72, w) * mix(0.0, 1.0, ATTENUATION);
	vec3 shade = vec3(0.30, 0.36, 0.52);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (mix(shade, vec3(1.0, 0.97, 0.88), core) + vec3(0.26, 0.21, 0.10) * smoothstep(0.70, 1.0, w) * ATTENUATION);
	// ورقة أمام الشمس تتوهج: ضوء يعبرها
	float tr = pow(clamp(dot(VIEW, -LIGHT) * 0.5 + 0.5, 0.0, 1.0), 2.0) * v_leaf;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * vec3(0.55, 0.62, 0.12) * tr * (0.35 + 0.65 * ATTENUATION);
}
