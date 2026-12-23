// أشرطة مرور جوي بين الأبراج: نقاط ضوء تجري.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
varying vec4 vc;
void vertex() { vc = COLOR; }
void fragment() {
	float t = UV.x * UV2.x / 7.0 - TIME * (1.2 + vc.a);
	float id = floor(t);
	float r = fract(sin(id * 12.98 + vc.a * 40.0) * 43758.5);
	float f = fract(t);
	float a = smoothstep(0.35, 0.95, f) * smoothstep(1.0, 0.97, f) * step(0.35, r);
	ALBEDO = vc.rgb * a * smoothstep(0.5, 0.1, abs(UV.y - 0.5)) * smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x) * 1.3;
}
