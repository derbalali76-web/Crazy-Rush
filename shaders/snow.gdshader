// عناصر قمة الثلج: لون رأسي + تفاوت ناعم + ضوء قمر بارد + حافة مضيئة من الشفق + بريق ثلج.
shader_type spatial;
render_mode cull_back, specular_disabled;
uniform float fade0 = 1.5;
uniform float fade_w = 2.2;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float grain = 0.16;
uniform float emit = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
varying vec3 v_wp;
varying vec3 v_wn;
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
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = (1.0 - COLOR.a) * 0.22;
	if (k > 0.001) {
		mat3 im = mat3(MODEL_MATRIX);      // أعمدة متعامدة: قسمة على مربع الطول بدل معكوس المصفوفة لكل رأس (والنسخة المنقولة مقياسها صفر)
		VERTEX += ((vec3(1.0, 0.2, 0.6) * sin(TIME * 1.3 + o.x * 0.35 + p.y * 0.5) * k) * im) / max(vec3(dot(im[0], im[0]), dot(im[1], im[1]), dot(im[2], im[2])), vec3(1e-5));
	}
	v_wp = p;
	v_wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
#ifdef VLIT
	{
		float w = clamp(dot(v_wn, sun_dir) * 0.60 + 0.40, 0.0, 1.0);
		v_sun = pow(sun_col * mix(vec3(0.24, 0.36, 0.72), vec3(1.0, 1.0, 1.02), smoothstep(0.10, 0.74, w)) + amb_v, vec3(0.4545));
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
	float g = texture(noise_tex, uv * 0.16).r;
#else
	float g = texture(noise_tex, uv * 0.16).r * 0.65 + texture(noise_tex, uv * 0.62).r * 0.35;
#endif
	vec3 c = COLOR.rgb * tint.rgb * (1.0 + (g - 0.5) * 2.0 * grain);
	float up = normalize(v_wn).y;
	c *= mix(0.78, 1.05, smoothstep(-0.8, 0.8, up));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float lamp = smoothstep(0.42, 0.58, COLOR.g) * step(COLOR.b * 1.7, COLOR.r);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = COLOR.rgb * lamp * 1.5 + COLOR.rgb * emit + vec3(0.06, 0.26, 0.42) * rim * 0.55 * (0.35 + 0.65 * max(up, 0.0));
#ifdef VLIT
	ALBEDO = lit(ALBEDO, EMISSION);
#endif
}
void light() {
	float w = clamp(dot(NORMAL, LIGHT) * 0.60 + 0.40, 0.0, 1.0);
	float core = smoothstep(0.10, 0.74, w) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(vec3(0.24, 0.36, 0.72), vec3(1.0, 1.0, 1.02), core);
}
