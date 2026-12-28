shader_type canvas_item;
render_mode unshaded;
// خطوط السرعة على حواف الشاشة: شبكة من أوتاد رفيعة (Race._speed_mesh)، فلا يُحسب شيء في وسط الشاشة. UV = (البعد عن الوسط، رقم عشوائي للوتد).
uniform float intensity = 0.0;

void fragment() {
	float r = UV.x;
	float h = UV.y;
	float fl = fract(r * 2.6 - TIME * (3.0 + h * 3.0) + h * 7.0);
	COLOR = vec4(1.0, 1.0, 1.0, smoothstep(0.30, 0.78, r) * (0.25 + 0.75 * fl) * intensity * 0.5);
}
