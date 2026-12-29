shader_type canvas_item;
render_mode unshaded, blend_disabled;
// يعرض مشهد السباق (مرسومًا بدقة أقل في نافذة فرعية) على كامل الشاشة ويعيد الحدّة في الخطوة نفسها: خمس قراءات بلا أي نسخ للشاشة.
uniform float amount = 0.17;      // حتى 0.2
// تصحيح الألوان الذي كان المحرك يفعله في مرور منفصل على الشاشة (السطوع، التباين، التشبع، تلوين أوقات اليوم).
uniform vec3 bcs = vec3(1.0);
uniform float lift = 1.0;
uniform float has_lut = 0.0;
uniform sampler2D lut : filter_linear, repeat_disable;

void fragment() {
	vec2 p = TEXTURE_PIXEL_SIZE * 0.8;
	vec3 c = textureLod(TEXTURE, UV, 0.0).rgb;
	vec3 a = textureLod(TEXTURE, UV + vec2(0.0, -p.y), 0.0).rgb;
	vec3 b = textureLod(TEXTURE, UV + vec2(0.0, p.y), 0.0).rgb;
	vec3 d = textureLod(TEXTURE, UV + vec2(-p.x, 0.0), 0.0).rgb;
	vec3 e = textureLod(TEXTURE, UV + vec2(p.x, 0.0), 0.0).rgb;
	vec3 mn = min(c, min(min(a, b), min(d, e)));
	vec3 mx = max(c, max(max(a, b), max(d, e)));
	vec3 r = min(mn, 1.0 - mx) / max(mx, vec3(0.004));
	float w = -amount * sqrt(clamp(min(r.r, min(r.g, r.b)), 0.0, 1.0));
	c = clamp((c + (a + b + d + e) * w) / (1.0 + 4.0 * w), mn, mx) * lift * bcs.x;
	c = mix(vec3(0.5), c, bcs.y);
	c = max(mix(vec3(dot(c, vec3(0.33333))), c, bcs.z), 0.0);
	if (has_lut > 0.5) c = vec3(texture(lut, vec2(c.r, 0.5)).r, texture(lut, vec2(c.g, 0.5)).g, texture(lut, vec2(c.b, 0.5)).b);
	COLOR = vec4(c, 1.0);
}
