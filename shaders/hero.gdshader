// أبطال السباق: نسيج مرسوم (لون + ظل تلامس) + إضاءة كرتونية ناعمة + لمعة ناعمة على كل السطح كالصور المرسومة + حافة سماوية. ألفا: 1 مطفأ، 0.5 لامع، أقل من 0.44 يشع.
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float hue_shift = 0.0;
uniform vec4 sky : source_color = vec4(0.55, 0.82, 1.0, 1.0);
varying vec3 v_n;
varying float v_g;
void vertex() { v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec4 t = texture(tex, UV);
	float em = 1.0 - smoothstep(0.30, 0.46, t.a);
	v_g = clamp((1.0 - t.a) * 2.0, 0.0, 1.0) * (1.0 - em);
	vec3 b = t.rgb * tint.rgb;
	b = max(mix(vec3(dot(b, vec3(0.3, 0.59, 0.11))), b, 1.24), 0.0);      // ألوان مشبعة كالصور
	float up = normalize(v_n).y;
	ALBEDO = b * mix(0.80, 1.10, smoothstep(-0.7, 0.8, up));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.3);
	vec3 rim = sky.rgb * f * smoothstep(-0.35, 0.6, up);
	EMISSION = b * (0.10 + em * 1.25) + rim * (0.26 + 0.55 * b);
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	float w = clamp(nl * 0.55 + 0.45, 0.0, 1.0);
	float core = smoothstep(0.16, 0.66, w) * mix(0.45, 1.0, ATTENUATION);
	vec3 sh = vec3(0.66, 0.50, 0.64);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (mix(sh, vec3(1.05, 1.015, 0.95), core) + vec3(0.18, 0.15, 0.10) * smoothstep(0.7, 1.0, w) * ATTENUATION);
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * ATTENUATION * (pow(nh, 90.0) * v_g * v_g * 1.5 + pow(nh, 14.0) * v_g * 0.30 + pow(nh, 20.0) * 0.17 + pow(nh, 64.0) * 0.15);
}
