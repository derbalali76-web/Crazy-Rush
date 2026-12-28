shader_type canvas_item;
render_mode unshaded, blend_disabled;
// يعيد الحدّة بعد تكبير المشهد من دقة أقل: يقوّي الحواف حيث يوجد متّسع فقط، فلا هالات ولا حبيبات. خمس قراءات لكل بكسل.
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount = 0.17;      // حتى 0.2
uniform float reach = 1.0;        // خطوة الجوار ببكسل الشاشة (أبعد كلما كان التكبير أكبر)

void fragment() {
	vec2 p = SCREEN_PIXEL_SIZE * reach;
	vec3 c = textureLod(scr, SCREEN_UV, 0.0).rgb;
	vec3 a = textureLod(scr, SCREEN_UV + vec2(0.0, -p.y), 0.0).rgb;
	vec3 b = textureLod(scr, SCREEN_UV + vec2(0.0, p.y), 0.0).rgb;
	vec3 d = textureLod(scr, SCREEN_UV + vec2(-p.x, 0.0), 0.0).rgb;
	vec3 e = textureLod(scr, SCREEN_UV + vec2(p.x, 0.0), 0.0).rgb;
	vec3 mn = min(c, min(min(a, b), min(d, e)));
	vec3 mx = max(c, max(max(a, b), max(d, e)));
	vec3 r = min(mn, 1.0 - mx) / max(mx, vec3(0.004));
	float w = -amount * sqrt(clamp(min(r.r, min(r.g, r.b)), 0.0, 1.0));
	COLOR = vec4(clamp((c + (a + b + d + e) * w) / (1.0 + 4.0 * w), mn, mx), 1.0);
}
