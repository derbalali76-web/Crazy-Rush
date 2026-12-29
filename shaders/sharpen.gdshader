shader_type canvas_item;
render_mode unshaded, blend_disabled;
// يعرض مشهد السباق (مرسومًا بدقة أقل في نافذة فرعية) على كامل الشاشة ويعيد الحدّة في الخطوة نفسها: خمس قراءات بلا أي نسخ للشاشة.
uniform float amount = 0.17;      // حتى 0.2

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
	COLOR = vec4(clamp((c + (a + b + d + e) * w) / (1.0 + 4.0 * w), mn, mx), 1.0);
}
