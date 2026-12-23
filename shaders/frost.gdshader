// صقيع على حواف الشاشة وومضة بيضاء حين يحملك الانهيار.
shader_type canvas_item;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float amount = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, 0.92);
	float n = texture(noise_tex, UV * vec2(1.6, 0.8) * 0.7 + vec2(TIME * 0.15, 0.0)).r;
	float n2 = texture(noise_tex, UV * vec2(5.0, 2.6)).r;
	float d = length(p) * 1.55 + (n - 0.5) * 0.42 + (n2 - 0.5) * 0.18;
	float a = smoothstep(1.02 - amount * 0.42, 1.16 - amount * 0.30, d) * amount;
	COLOR = vec4(mix(vec3(0.72, 0.87, 1.0), vec3(1.0), n2), a * 0.9);
}
