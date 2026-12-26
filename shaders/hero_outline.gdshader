// حدّ رفيع بلون القطعة نفسها لكن أغمق (لا أسود).
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float thickness = 0.0034;
void vertex() {
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * thickness * clamp(d * 0.2, 0.7, 2.4);
}
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(vec3(l), c, 1.3) * 0.34 + vec3(0.010, 0.006, 0.022);
}
