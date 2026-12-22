// عملة ذهبية تدور (تُستخدم مع MultiMesh).
shader_type spatial;
render_mode cull_back;
varying vec3 v_col;
void vertex() {
	v_col = COLOR.rgb;
	float a = TIME * 3.2 + float(INSTANCE_ID) * 0.61;
	float c = cos(a);
	float s = sin(a);
	VERTEX = vec3(VERTEX.x * c + VERTEX.z * s, VERTEX.y, -VERTEX.x * s + VERTEX.z * c);
	NORMAL = vec3(NORMAL.x * c + NORMAL.z * s, NORMAL.y, -NORMAL.x * s + NORMAL.z * c);
	VERTEX.y += sin(TIME * 2.4 + float(INSTANCE_ID)) * 0.07;
}
void fragment() {
	// تلاشٍ قرب الكاميرا (لا تملأ عملةٌ عابرة الشاشة)
	float fd = clamp((length(VERTEX) - 1.6) / 1.8, 0.0, 1.0);
	if (fd < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	vec3 g = v_col * vec3(1.0, 0.80, 0.42);
	float fr = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(g, g * vec3(0.85, 0.55, 0.25), smoothstep(0.35, 0.95, fr));   // حافة ذهبية أغمق
	METALLIC = 0.0;
	ROUGHNESS = 0.6;
	// بريق يمر على الوجه
	float sw = fract(UV.x * 0.0 + TIME * 0.45 + dot(FRAGCOORD.xy, vec2(0.0016, 0.0011)));
	EMISSION = g * 0.22 + vec3(1.0, 0.92, 0.6) * smoothstep(0.93, 1.0, sw) * 0.35;
}
void light() {
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(0.55, 1.0, step(0.25, nl) * ATTENUATION);
}
