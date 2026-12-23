// سحابة ثلج متدحرجة: كرة منتفخة بضجيج متحرك، حافتها شفافة وقمتها مضيئة. INSTANCE_CUSTOM.x = الشفافية، .y = طور.
shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying float a0;
varying vec3 wn;
varying vec2 nuv;
varying float bump;
void vertex() {
	float ph = INSTANCE_CUSTOM.y;
	vec3 n = normalize(VERTEX);
	nuv = vec2(atan(n.x, n.z) * 0.32 + ph, n.y * 0.45 - TIME * 0.22);
	bump = textureLod(noise_tex, nuv, 1.0).r * 0.65 + textureLod(noise_tex, nuv * 2.7 + 0.3, 0.0).r * 0.35;
	VERTEX *= 0.72 + 0.62 * bump;
	a0 = INSTANCE_CUSTOM.x;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	float g = texture(noise_tex, nuv * 3.1).r;
	float up = wn.y * 0.5 + 0.5;
	float l = smoothstep(0.15, 0.95, up * 0.72 + (bump - 0.5) * 0.9 + (g - 0.5) * 0.35);
	ALBEDO = mix(vec3(0.34, 0.50, 0.84), vec3(0.97, 0.99, 1.0), l);
	float rim = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float near = smoothstep(1.2, 6.0, length(VERTEX));
	ALPHA = a0 * smoothstep(0.05, 0.62, rim + (g - 0.5) * 0.35) * near;
}
