// أرض المدينة البعيدة تحت الطريق: كتل مظلمة بأضواء صغيرة وشوارع تجري فيها سيارات كخطوط ضوء.
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 q = wp.xz / 34.0;
	vec2 id = floor(q);
	vec2 f = fract(q);
	vec2 fw = fwidth(q);
	vec2 rd = vec2(1.0) - smoothstep(vec2(0.10), vec2(0.10) + fw + 0.006, min(f, 1.0 - f));
	float road = max(rd.x, rd.y);
	float far = smoothstep(0.02, 0.20, max(fw.x, fw.y));
	vec3 c = mix(vec3(0.030, 0.028, 0.085), vec3(0.060, 0.045, 0.14), h1(id));
	vec2 g = fract(wp.xz / 2.1);
	float r = h1(floor(wp.xz / 2.1));
	vec2 g2 = smoothstep(vec2(0.25), vec2(0.35), g) * smoothstep(vec2(0.75), vec2(0.65), g);
	vec3 lc = r > 0.95 ? vec3(1.0, 0.3, 0.8) : r > 0.90 ? vec3(0.3, 0.85, 1.0) : vec3(1.0, 0.70, 0.35);
	c += lc * g2.x * g2.y * step(0.78, r) * (1.0 - road) * (1.0 - far) * 0.55 + vec3(0.13, 0.08, 0.17) * far;
	c = mix(c, vec3(0.05, 0.05, 0.12), road * (1.0 - far));
	// سيارات
	float a = f.y < 0.5 ? f.y : f.y - 1.0;
	float b = f.x < 0.5 ? f.x : f.x - 1.0;
	float la = smoothstep(0.02, 0.0, abs(abs(a) - 0.045)) * rd.y;
	float lb = smoothstep(0.02, 0.0, abs(abs(b) - 0.045)) * rd.x;
	float ta = fract(wp.x / 9.0 + sign(a) * TIME * 1.4 + h1(vec2(id.y, 1.0)));
	float tb = fract(wp.z / 9.0 + sign(b) * TIME * 1.4 + h1(vec2(id.x, 2.0)));
	c += (la * smoothstep(0.5, 0.95, ta) * (a > 0.0 ? vec3(1.0, 0.25, 0.25) : vec3(1.0, 0.92, 0.70)) + lb * smoothstep(0.5, 0.95, tb) * (b > 0.0 ? vec3(1.0, 0.25, 0.25) : vec3(1.0, 0.92, 0.70))) * (1.0 - far);
	c += vec3(0.30, 0.12, 0.34) * road * 0.35;
	float d = length(VERTEX);
	ALBEDO = mix(c, vec3(0.165, 0.085, 0.27), smoothstep(40.0, 260.0, d));
}
