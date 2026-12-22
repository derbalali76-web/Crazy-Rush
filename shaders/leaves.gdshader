// أوراق وشجيرات وعشب: قاعدة داكنة وقمة مضيئة، تنويع لوني لكل نبتة، واهتزاز خفيف بالريح.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 low : source_color = vec4(0.3, 0.45, 0.25, 1.0);
uniform vec4 high : source_color = vec4(0.8, 0.95, 0.5, 1.0);
uniform float height = 1.0;
uniform float sway = 0.03;
uniform float vary = 0.16;
varying float v_h;
varying float v_r;
varying vec3 v_p;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	v_h = clamp(VERTEX.y * length(MODEL_MATRIX[1].xyz) / height, 0.0, 1.0);
	v_r = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_p = p;
	float w = sin(TIME * 1.8 + o.x * 0.5 + o.z * 0.3 + p.y * 0.8) * sway * v_h;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(w, 0.0, w * 0.6, 0.0)).xyz;
	// نواظم مائلة للأعلى: كتلة ناعمة بدل ورق متكسر
	NORMAL = normalize(NORMAL * 0.55 + normalize(vec3(VERTEX.x, VERTEX.y * 0.6, VERTEX.z) + 0.0001) * 0.7 + vec3(0.0, 0.25, 0.0));
}
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) discard;
	float fd = clamp((length(VERTEX) - 1.8) / 2.6, 0.0, 1.0);
	if (fd < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	vec3 t = mix(low.rgb, high.rgb, smoothstep(0.0, 0.95, v_h));
	t *= vec3(1.0 + (v_r - 0.5) * vary * 1.6, 1.0 + (v_r - 0.5) * vary * 0.4, 1.0 - (v_r - 0.5) * vary);
	// كتل ظل وضوء داخل الشجيرة: عمق بدل سطح واحد
	float n = sin(v_p.x * 3.7 + v_p.y * 2.1) * sin(v_p.y * 4.3 - v_p.z * 1.7) + 0.6 * sin(v_p.z * 5.9 + v_p.x * 2.3) * sin(v_p.y * 7.1);
	ALBEDO = c.rgb * t * (0.92 + 0.20 * n);
	ROUGHNESS = 1.0;
	// الوجه الخلفي للورقة لا ينقلب: إضاءة موحدة للكتلة
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
