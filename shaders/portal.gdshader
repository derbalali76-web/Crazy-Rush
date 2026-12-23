// قرص البوابة: دوامة طاقة خضراء تتجه إلى المركز.
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 col : source_color = vec4(0.10, 0.95, 0.38, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 0.985) discard;
	float a = atan(p.y, p.x);
	float sw = a / 6.2832 * 3.0 + log(r + 0.08) * 1.5 - TIME * 0.55;
	float n = texture(noise_tex, vec2(sw * 0.34, r * 0.6 - TIME * 0.10)).r;
	float n2 = texture(noise_tex, vec2(a / 6.2832 * 2.0 + TIME * 0.05, r * 0.9 + TIME * 0.22)).r;
	float arm = 0.5 + 0.5 * sin(sw * 6.2832);
	float g = smoothstep(0.25, 0.85, arm * 0.55 + n * 0.55);
	vec3 c = mix(col.rgb * 0.22, col.rgb, g);
	c = mix(c, vec3(0.92, 1.0, 0.80), smoothstep(0.62, 0.86, n2 * 0.6 + arm * 0.35) * 0.75 + smoothstep(0.34, 0.0, r) * 0.85);
	c += col.rgb * smoothstep(0.80, 0.98, r) * 0.9;
	ALBEDO = c * 1.05;
}
