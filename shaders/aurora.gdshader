// ستارة شفق متموجة: خيوط ضوء خضراء إلى بنفسجي تتحرك ببطء.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float seed = 0.0;
void vertex() { VERTEX.xz += normalize(VERTEX.xz) * sin(UV.x * 26.0 + TIME * 0.35 + seed) * 9.0; VERTEX.y += sin(UV.x * 17.0 + TIME * 0.22 + seed * 2.0) * 7.0; }
void fragment() {
	float r = texture(noise_tex, vec2(UV.x * 2.6 + TIME * 0.006 + seed, 0.3)).r * 0.6 + texture(noise_tex, vec2(UV.x * 8.0 - TIME * 0.012, 0.7 + seed)).r * 0.4;
	float ray = smoothstep(0.40, 0.66, r);
	float env = smoothstep(0.42, 0.60, texture(noise_tex, vec2(UV.x * 0.7 + seed * 0.7, TIME * 0.004)).r);
	float h = 1.0 - UV.y;
	float v = smoothstep(0.0, 0.10, h) * pow(1.0 - h, 1.6);
	ALBEDO = mix(vec3(0.10, 0.95, 0.55), vec3(0.45, 0.25, 0.95), smoothstep(0.1, 0.85, h));
	ALPHA = v * env * (0.25 + 0.75 * ray) * 0.85 * smoothstep(0.0, 0.04, UV.x) * smoothstep(1.0, 0.96, UV.x);
}
