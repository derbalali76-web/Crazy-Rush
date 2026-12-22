// شخصيات السباق: لون رأسي + تدرج ناعم + ارتداد من الأرض + حافة سماوية + لمعة.
shader_type spatial;
uniform float gloss = 0.16;
uniform float gloss_pow = 14.0;
uniform float hue_shift = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 sky : source_color = vec4(0.62, 0.84, 1.0, 1.0);
uniform vec4 ground : source_color = vec4(1.0, 0.62, 0.36, 1.0);
varying vec3 v_col;
varying float v_emit;
varying vec3 v_n;
void vertex() {
	v_col = COLOR.rgb;
	v_emit = 1.0 - COLOR.a;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
vec3 hue_rot(vec3 c, float a) {
	float ca = cos(a); float sa = sin(a) * 0.57735; float k = (1.0 - ca) / 3.0;
	return clamp(mat3(vec3(ca + k, k + sa, k - sa), vec3(k - sa, ca + k, k + sa), vec3(k + sa, k - sa, ca + k)) * c, 0.0, 1.0);
}
void fragment() {
	vec3 b = hue_shift != 0.0 ? hue_rot(v_col, hue_shift) : v_col;
	float up = normalize(v_n).y;
	// أعلى الجسم أفتح وأسفله أغمق وأشبع: عمق حتى في الظل
	float lum = dot(b, vec3(0.3, 0.59, 0.11));
	vec3 deep = max(mix(vec3(lum), b, 1.22), 0.0) * 0.72;
	b = mix(deep, b * 0.95, smoothstep(-0.7, 0.75, up));
	ALBEDO = b * tint.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 rim = sky.rgb * f * smoothstep(-0.25, 0.7, up) * 0.34;
	vec3 bounce = ground.rgb * b * smoothstep(0.15, -0.9, up) * 0.22;
	EMISSION = rim * (0.35 + 0.65 * b) + bounce + v_col * v_emit * 1.6;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	float w = clamp(nl * 0.6 + 0.4, 0.0, 1.0);
	float core = smoothstep(0.10, 0.62, w) * mix(0.35, 1.0, ATTENUATION);   // انتقال ناعم
	float hi = smoothstep(0.62, 1.0, w) * ATTENUATION;
	vec3 sh = vec3(0.40, 0.36, 0.62);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (mix(sh, vec3(1.0, 0.98, 0.94), core) + vec3(0.26, 0.22, 0.14) * hi);
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * pow(max(dot(NORMAL, h), 0.0), gloss_pow) * gloss * ATTENUATION;
}
