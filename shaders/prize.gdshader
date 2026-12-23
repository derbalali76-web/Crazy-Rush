// صندوق المكافأة: لؤلؤ بتلألؤ قوس قزح، شريط ذهبي لامع، وجوهرة تنبض.
shader_type spatial;
render_mode cull_back, specular_disabled;
varying vec3 wn;
varying vec3 wp;
varying flat float rid;
void vertex() {
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rid = fract(MODEL_MATRIX[3].x * 0.137 + MODEL_MATRIX[3].z * 0.071);
}
void fragment() {
	float fd = clamp((length(VERTEX) - 1.8) / 1.6, 0.0, 1.0);
	if (fd < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float fr = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.5);
	vec3 h = normalize(v + normalize(vec3(0.35, 0.85, 0.30)));
	float sp = pow(max(dot(n, h), 0.0), 46.0);
	float sweep = pow(max(0.0, sin((wp.x + wp.y * 1.4 + wp.z) * 2.2 - TIME * 3.0 + rid * 20.0)), 22.0);
	vec3 rb = 0.5 + 0.5 * cos(6.283 * (vec3(0.0, 0.33, 0.67) + fr * 0.9 + n.y * 0.25 + TIME * 0.12));
	if (COLOR.a < 0.25) {
		ALBEDO = COLOR.rgb * 0.4;
		EMISSION = COLOR.rgb * (0.85 + 0.45 * sin(TIME * 5.0 + rid * 30.0));
	} else if (COLOR.a < 0.75) {
		ALBEDO = COLOR.rgb;
		EMISSION = COLOR.rgb * (0.30 + 0.35 * fr) + vec3(1.0, 0.92, 0.65) * (sp * 0.9 + sweep * 0.45);
	} else {
		ALBEDO = mix(COLOR.rgb, rb, 0.10 + 0.55 * fr);
		EMISSION = COLOR.rgb * 0.16 + rb * fr * 0.40 + vec3(sp * 0.7 + sweep * 0.30);
	}
	ROUGHNESS = 1.0;
}
void light() {
	float w = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(vec3(0.55, 0.50, 0.72), vec3(1.0), w * mix(0.5, 1.0, ATTENUATION)) * 0.75;
}
