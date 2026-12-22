class_name WaterfallArt
extends RefCounted
## المظهر الفني لحلبة الشلالات (التخطيط 3): أرضية ترابية منسوجة، أسوار وفوانيس ولافتات وأشجار وزهور كلوحات مرسومة،
## شلالات كبيرة وخلفية بانورامية. كل العناصر لوحات (Quads) بمادة غير مضاءة لتطابق الرسم المرجعي وتبقى خفيفة على الهاتف.

const D := "res://assets/track/wf/"
const BACK_R := 330.0
const BACK_REPS := 4.0
const BACK_H := 222.0

## الحجم في العالم [عرض, ارتفاع] لكل لوحة
const SIZE := {
	"oak": [13.0, 8.9], "boulder1": [4.8, 3.7], "boulder2": [4.8, 3.9], "boulder3": [4.8, 3.6], "grass_tall": [2.6, 1.5], "grass_short": [1.5, 0.95], "plant": [2.1, 1.7], "fern": [2.5, 2.2], "pine": [8.4, 11.0], "rock": [4.4, 3.0], "bush": [1.8, 1.8],
	"flower_pink": [0.93, 1.2], "flower_white": [0.97, 1.2], "lamp": [3.2, 5.2], "sign": [2.2, 2.6],
	"sign_right": [3.0, 2.4], "tent": [5.5, 4.3], "log": [3.2, 2.0], "arrows": [2.4, 3.2], "pink_tree": [9.0, 8.4],
	"lantern_glow": [1.05, 1.73], "crystal1": [2.8, 2.7], "crystal2": [2.7, 2.6], "mushroom1": [2.6, 2.5], "mushroom2": [2.4, 2.3],
}
const ROPE_LEN := 3.4
const ROPE_H := 1.65
## بحيرات الشلالات: [منتصف s, الجهة, نصف الطول]
const POOLS := [[150.0, -1.0, 26.0], [300.0, 1.0, 26.0], [570.0, -1.0, 26.0], [705.0, 1.0, 26.0], [830.0, -1.0, 24.0], [985.0, 1.0, 20.0]]
const FALL_X := 27.0
const FENCE_LEN := 6.0
const FENCE_H := 1.5

static var _tex: Dictionary = {}
static var _mat: Dictionary = {}
static var _mesh: Dictionary = {}


static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load(D + n + ".webp")
	return _tex[n]


const SWAY := {"oak": 0.30, "pink_tree": 0.30, "pine": 0.16, "bush": 0.10, "grass_tall": 0.22, "grass_short": 0.16, "plant": 0.12, "fern": 0.14, "flower_pink": 0.14, "flower_white": 0.14}
const SWAY_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float amp = 0.15;
void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 org = MODEL_MATRIX[3].xyz;
	vec3 cr = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	float f = 1.0 - UV.y;
	float w = sin(TIME * 1.7 + org.x * 0.45 + org.z * 0.31) + 0.5 * sin(TIME * 3.1 + org.z * 0.9);
	vec3 p = org + cr * (VERTEX.x * sc.x) + vec3(0.0, VERTEX.y * sc.y, 0.0);
	p += cr * (w * amp * sc.y * f * f);
	VERTEX = p;
}
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) discard;
	// تلاشٍ متدرّج قرب الكاميرا: لا تدخل الكاميرا في نبتة أبدًا
	float fd = clamp((length(VERTEX) - 1.8) / 2.6, 0.0, 1.0);
	if (fd < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	ALBEDO = c.rgb;
}
"


static func sprite_mat(n: String, billboard: bool, flip := false) -> Material:
	var key := "%s|%s|%s" % [n, billboard, flip]
	if _mat.has(key):
		return _mat[key]
	if billboard and not flip and SWAY.has(n):
		var sh := Shader.new()
		sh.code = SWAY_SHADER
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("tex", tex(n))
		sm.set_shader_parameter("amp", float(SWAY[n]))
		_mat[key] = sm
		return sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex(n)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		m.billboard_keep_scale = true
	_near_fade(m)
	if flip:
		m.uv1_scale = Vector3(-1, 1, 1)
		m.uv1_offset = Vector3(1, 0, 0)
	_mat[key] = m
	return m


static func _near_fade(m: BaseMaterial3D) -> void:
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 1.8
	m.distance_fade_max_distance = 4.4


static func quad(n: String, w: float, h: float) -> QuadMesh:
	var key := "%s|%s|%s" % [n, w, h]
	if _mesh.has(key):
		return _mesh[key]
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	q.center_offset = Vector3(0, h * 0.5, 0)
	_mesh[key] = q
	return q


static func _gv_mat(n: String) -> StandardMaterial3D:
	var key := "gv|" + n
	if _mat.has(key):
		return _mat[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if NatureKit.enabled else BaseMaterial3D.SHADING_MODE_UNSHADED
	if NatureKit.enabled:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		m.roughness = 1.0
		m.metallic_specular = 0.15
	m.albedo_texture = tex(n)
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.texture_repeat = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat[key] = m
	return m


## رباعي مُنسَّج بإسقاط عالمي (x,z) ولون رأسي
static func _wq(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, tile: float) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_uv(Vector2(v.x / tile, v.z / tile))
		st.add_vertex(v)


const WATER_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sparkle = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 uv = UV;
	vec2 w = vec2(sin(uv.y * 9.0 + TIME * 0.9), cos(uv.x * 8.0 + TIME * 0.7)) * 0.012;
	vec3 a = texture(tex, uv + w + vec2(TIME * 0.02, TIME * 0.012)).rgb;
	vec3 b = texture(tex, uv * 1.7 - w + vec2(-TIME * 0.015, TIME * 0.02)).rgb;
	vec3 c = mix(a, b, 0.4) * COLOR.rgb;
	// لمعان متحرك (بقع ضوء تتلألأ على الموجات)
	float n = vn(uv * 26.0 + vec2(TIME * 0.8, -TIME * 0.5));
	float sp = smoothstep(0.80, 0.97, n) * sparkle;
	c += vec3(0.55, 0.75, 0.85) * sp;
	ALBEDO = c;
}
"

static func _water_mat() -> Material:
	if _mat.has("water"):
		return _mat["water"]
	var sh := Shader.new()
	sh.code = WATER_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", tex("water"))
	m.set_shader_parameter("sparkle", 1.0)
	_mat["water"] = m
	return m


static func _halo_mat() -> StandardMaterial3D:
	if _mat.has("halo"):
		return _mat["halo"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _radial(Color(1.0, 0.62, 0.18, 0.55))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = false
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat["halo"] = m
	return m


static func _vc_mat() -> StandardMaterial3D:
	if _mat.has("vc"):
		return _mat["vc"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if NatureKit.enabled else BaseMaterial3D.SHADING_MODE_UNSHADED
	if NatureKit.enabled:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		m.roughness = 1.0
		m.metallic_specular = 0.15
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat["vc"] = m
	return m


const DIRT_SHADER := "shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	// تكرار معكوس: لا يظهر خط عند التقاء حافتي النسيج
	vec3 c = texture(tex, 1.0 - abs(mod(UV, 2.0) - 1.0)).rgb;
	// بقع تدرج منخفضة التردد تكسر تكرار النسيج
	float n = vn(wp.xz * 0.11) * 0.6 + vn(wp.xz * 0.45) * 0.4;
	c *= 0.86 + 0.28 * n;
	// تهدئة البرتقالي الفاقع نحو تراب بني دافئ
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.5) * vec3(1.06, 0.96, 0.84) + vec3(0.05, 0.04, 0.02);
	// تظليل خفيف نحو حواف الطريق (عمق) وإضاءة أدفأ في المنتصف
	float edge = clamp((abs(UV.x * 7.0 - 6.0) - 4.2) / 1.8, 0.0, 1.0);
	c *= 1.0 - 0.14 * edge;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"

static func _dirt_mat() -> Material:
	if _mat.has("dirt"):
		return _mat["dirt"]
	var sh := Shader.new()
	sh.code = DIRT_SHADER.replace("render_mode unshaded, cull_disabled;", "render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;") if NatureKit.enabled else DIRT_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", tex("dirt_ground"))
	_mat["dirt"] = m
	return m


# ------------------------------------------------------------------ أدوات
static func _p(data: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return data.center(s) + data.right(s) * x + Vector3(0, data.deck_h(s, x) + dy, 0)


## نقطة على سطح عمود محدد (ارتفاع العمود ثابت عرضيًا كي لا تنحدر الألواح بين الأعمدة)
static func _pl(data: TrackData, s: float, x: float, cx: float) -> Vector3:
	return data.center(s) + data.right(s) * x + Vector3(0, data.deck_h(s, cx) + 0.02, 0)


static func _q(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(v)


static func _in_pit_full(data: TrackData, s: float) -> bool:
	for p in data.pits:
		if s >= p.s0 and s < p.s1 and int(p.mask) == 7:
			return true
	return false


static func _in_canyon(data: TrackData, s: float) -> bool:
	for c in data.canyon:
		if s >= c[0] and s <= c[1]:
			return true
	return false


static func _tile_mat(n: String) -> StandardMaterial3D:
	var key := "tile|" + n
	if _mat.has(key):
		return _mat[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if NatureKit.enabled else BaseMaterial3D.SHADING_MODE_UNSHADED
	if NatureKit.enabled:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		m.roughness = 1.0
		m.metallic_specular = 0.15
	m.albedo_texture = tex(n)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.texture_repeat = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat[key] = m
	return m


static func _tq(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	var vs := [a, b, c, a, c, d]
	var us := [ua, ub, uc, ua, uc, ud]
	for i in range(6):
		st.set_uv(us[i])
		st.add_vertex(vs[i])


static func _commit(node: Node3D, st: SurfaceTool, mat: Material) -> void:
	if NatureKit.enabled:
		st.generate_normals()
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


static func _in_tunnel_side(data: TrackData, s: float, sd: float) -> bool:
	for t in data.tunnels:
		var tsd := 1.0 if int(t.col) == 2 else -1.0
		if tsd == sd and s >= t.s0 - 6.0 and s <= t.s1 + 6.0:
			return true
	return false


static func _in_tunnel(data: TrackData, s: float) -> bool:
	for t in data.tunnels:
		if s >= t.s0 - 6.0 and s <= t.s1 + 6.0:
			return true
	return false


## انعطاف المسار حول s: موجب = يسار
static func _turn(data: TrackData, s: float) -> float:
	var a := data.forward(s - 6.0)
	var b := data.forward(s + 6.0)
	return a.z * b.x - a.x * b.z


# ------------------------------------------------------------------ شريحة المسار
static func build_chunk(tv: TrackView, node: Node3D, s0: float, s1: float, ci: int) -> void:
	var data := tv.data
	_floor(data, node, s0, s1)
	_edges(data, node, s0, s1)
	_props(tv, node, s0, s1, ci)


static func _floor(data: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var dirt := SurfaceTool.new()
	dirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank := SurfaceTool.new()
	plank.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := s0
	while s < s1 - 0.01:
		var sn := minf(s + 2.0, s1)
		var bridge := _in_canyon(data, 0.5 * (s + sn))
		var st := plank if bridge else dirt
		var tile := 4.5 if bridge else 7.0
		for col in range(3):
			var cx: float = TrackData.COLX[col]
			if not data.solid_at(0.5 * (s + sn), cx):
				continue
			var x0 := cx - 2.0
			var x1 := cx + 2.0
			_tq(st, _pl(data, s, x0, cx), _pl(data, s, x1, cx), _pl(data, sn, x1, cx), _pl(data, sn, x0, cx),
				Vector2((x0 + 6.0) / tile, s / tile), Vector2((x1 + 6.0) / tile, s / tile), Vector2((x1 + 6.0) / tile, sn / tile), Vector2((x0 + 6.0) / tile, sn / tile))
		s = sn
	_commit(node, dirt, _dirt_mat())
	_commit(node, plank, _tile_mat("planks"))


## حواف حجرية + أرض عشبية جانبية + وادٍ تحت الجسور + جدران وماء داخل حفر القفز
static func _edges(data: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var vc := SurfaceTool.new()
	vc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb := SurfaceTool.new()
	curb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cliff := SurfaceTool.new()
	cliff.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wat := SurfaceTool.new()
	wat.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs := [6.5, 7.6, 16.0, 34.0, 62.0]
	var dys := [0.0, 0.0, 0.25, 1.4, 5.0]
	var cols := [Color("7ddc4c"), Color("66cc42"), Color("54ba3c"), Color("4aa838"), Color("58b88e")]
	var water := Color("3cb8ff")
	var beam := Color("8a5424")
	var s := s0
	var step := 2.0
	while s < s1 - 0.01:
		var sn := minf(s + step, s1)
		var sm := 0.5 * (s + sn)
		var pit := _in_pit_full(data, sm)
		var gorge := _in_canyon(data, sm)
		for sd in [-1.0, 1.0]:
			# حافة حجرية بنسيج الحجارة والعشب
			var a := _p(data, s, sd * 6.5, 0.09)
			var b := _p(data, s, sd * 7.15, 0.09)
			var c := _p(data, sn, sd * 7.15, 0.09)
			var d := _p(data, sn, sd * 6.5, 0.09)
			var u0 := 0.0
			var u1 := 0.65 / 2.2
			_tq(curb, a, b, c, d, Vector2(u0, s / 2.2), Vector2(u1, s / 2.2), Vector2(u1, sn / 2.2), Vector2(u0, sn / 2.2))
			if not gorge and not pit and data.solid_at(sm, sd * 4.0) and not _in_tunnel_side(data, sm, sd):
				# شريط انتقال التراب إلى العشب (يغطي حافة الطريق)
				var e0 := _p(data, s, sd * 5.2, 0.05)
				var e1 := _p(data, s, sd * 8.6, 0.05)
				var e2 := _p(data, sn, sd * 8.6, 0.05)
				var e3 := _p(data, sn, sd * 5.2, 0.05)
				var tl := 10.2
				_tq(edge, e0, e1, e2, e3, Vector2(s / tl, 1.0), Vector2(s / tl, 0.0), Vector2(sn / tl, 0.0), Vector2(sn / tl, 1.0))
			if gorge:
				# عارضة خشبية تحت حافة الجسر
				var t0 := _p(data, s, sd * 6.0, 0.0)
				var t1 := _p(data, sn, sd * 6.0, 0.0)
				_q(vc, t0, t1, t1 + Vector3(0, -0.6, 0), t0 + Vector3(0, -0.6, 0), beam)
				# ضفاف عشبية بعيدة + جدار صخري نحو النهر
				var gx := [15.0, 24.0, 38.0, 62.0]
				var gdy := [0.0, 0.2, 1.4, 5.0]
				for k in range(gx.size() - 1):
					var g0 := _p(data, s, sd * gx[k], gdy[k] - 0.04)
					var g1 := _p(data, s, sd * gx[k + 1], gdy[k + 1] - 0.04)
					var g2 := _p(data, sn, sd * gx[k + 1], gdy[k + 1] - 0.04)
					var g3 := _p(data, sn, sd * gx[k], gdy[k] - 0.04)
					_wq(grass, g0, g1, g2, g3, Color.WHITE.darkened(0.04 * float(k)), 5.0)
				var w0 := _p(data, s, sd * 15.0, -0.04)
				var w1 := _p(data, sn, sd * 15.0, -0.04)
				var w2 := _p(data, sn, sd * 13.0, -9.0)
				var w3 := _p(data, s, sd * 13.0, -9.0)
				_tq(cliff, w0, w1, w2, w3, Vector2(s / 7.0, 0), Vector2(sn / 7.0, 0), Vector2(sn / 7.0, 1.3), Vector2(s / 7.0, 1.3))
				# ضفة بين الجسر والجدار
				var h0 := _p(data, s, sd * 6.7, -0.04)
				var h1 := _p(data, sn, sd * 6.7, -0.04)
				var h2 := _p(data, sn, sd * 15.0, -0.04)
				var h3 := _p(data, s, sd * 15.0, -0.04)
				# (فراغ الوادي: لا نرسم أرضًا بين الجسر والضفة)
			else:
				for k in range(xs.size() - 1):
					var g0 := _p(data, s, sd * xs[k], dys[k] - 0.04)
					var g1 := _p(data, s, sd * xs[k + 1], dys[k + 1] - 0.04)
					var g2 := _p(data, sn, sd * xs[k + 1], dys[k + 1] - 0.04)
					var g3 := _p(data, sn, sd * xs[k], dys[k] - 0.04)
					var gcol: Color = (cols[k] as Color).lerp(cols[k + 1], 0.5)
					var hsh := fmod(absf(sin(s * 12.9898 + sd * 78.233 + float(k) * 37.7)) * 43758.5453, 1.0)
					gcol = Color.WHITE.darkened(0.10 * (1.0 - hsh) + 0.05 * float(k))
					if k == 0:
						gcol = gcol.darkened(0.10)
					_wq(grass, g0, g1, g2, g3, gcol, 5.0)
				# بحيرة الشلال: ماء فوق الأرض مع حواف متموجة
				for pl in POOLS:
					if float(pl[1]) != sd:
						continue
					var wl: float = _pool_w(s, pl)
					var wl2: float = _pool_w(sn, pl)
					if wl > 0.05 or wl2 > 0.05:
						var xin := 11.5
						var a0 := _p(data, s, sd * xin, 0.03)
						var a1 := _p(data, s, sd * (xin + wl), 0.03)
						var a2 := _p(data, sn, sd * (xin + wl2), 0.03)
						var a3 := _p(data, sn, sd * xin, 0.03)
						_wq(wat, a0, a1, a2, a3, Color.WHITE, 6.0)
						# رغوة على الحافة الخارجية
						var f1 := _p(data, s, sd * (xin + wl + 0.7), 0.035)
						var f2 := _p(data, sn, sd * (xin + wl2 + 0.7), 0.035)
						_q(vc, a1, f1, f2, a2, Color("d8f4ff"))
			if pit:
				var t2 := _p(data, s, sd * 6.5, -0.04)
				var t3 := _p(data, sn, sd * 6.5, -0.04)
				_tq(cliff, t2, t3, t3 + Vector3(0, -3.2, 0), t2 + Vector3(0, -3.2, 0), Vector2(s / 7.0, 0), Vector2(sn / 7.0, 0), Vector2(sn / 7.0, 0.5), Vector2(s / 7.0, 0.5))
		if pit:
			_wq(wat, _p(data, s, -6.5, -2.4), _p(data, s, 6.5, -2.4), _p(data, sn, 6.5, -2.4), _p(data, sn, -6.5, -2.4), Color.WHITE, 6.0)
		if gorge:
			_wq(wat, _p(data, s, -13.0, -9.0), _p(data, s, 13.0, -9.0), _p(data, sn, 13.0, -9.0), _p(data, sn, -13.0, -9.0), Color.WHITE, 6.0)
		s = sn
	_commit(node, vc, _vc_mat())
	_commit(node, grass, _gv_mat("grass"))
	_commit(node, wat, _water_mat())
	_commit(node, edge, _tile_mat("edge"))
	_commit(node, curb, _tile_mat("curb"))
	_commit(node, cliff, _tile_mat("rock_wall"))


# ------------------------------------------------------------------ تضاريس (أنفاق وتلال) بنسيج الصخر
static func _box(cliff: SurfaceTool, vc: SurfaceTool, c: Vector3, yaw: float, size: Vector3, top_col: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	var ex := b.x * size.x * 0.5
	var ey := Vector3.UP * size.y * 0.5
	var ez := b.z * size.z * 0.5
	var hv := fposmod(sin(c.x * 12.9898 + c.z * 78.233) * 43758.5453, 1.0)
	var T := 3.4 + hv * 2.2   # تباين مقياس نسيج الصخر لكسر التكرار
	var off := fposmod(c.x * 0.37 + c.z * 0.61 + hv * 3.0, T) / T
	# ±x
	for sx in [-1.0, 1.0]:
		var o: Vector3 = c + ex * sx
		_tq(cliff, o - ez - ey, o + ez - ey, o + ez + ey, o - ez + ey,
			Vector2(off, size.y / T), Vector2(off + size.z / T, size.y / T), Vector2(off + size.z / T, 0), Vector2(off, 0))
	# ±z
	for sz in [-1.0, 1.0]:
		var o2: Vector3 = c + ez * sz
		_tq(cliff, o2 - ex - ey, o2 + ex - ey, o2 + ex + ey, o2 - ex + ey,
			Vector2(off, size.y / T), Vector2(off + size.x / T, size.y / T), Vector2(off + size.x / T, 0), Vector2(off, 0))
	# القمة (عشب / حجر)
	var ot: Vector3 = c + ey
	_q(vc, ot - ex - ez, ot + ex - ez, ot + ex + ez, ot - ex + ez, top_col)


static func relief(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var data := tv.data
	var cliff := SurfaceTool.new()
	cliff.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vc := SurfaceTool.new()
	vc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rock_top := Color("8e8aa0")
	var grass_top := Color("6fd04a")
	var s := floorf(s0 / 4.0) * 4.0 + 2.0
	while s < s1:
		var yaw := atan2(-data.forward(s).x, -data.forward(s).z)
		for col in range(3):
			var cx: float = TrackData.COLX[col]
			if not data.solid_at(s, cx):
				continue
			var h := data.deck_h(s, cx)
			if h > 0.8 or h < -0.8:
				var top := minf(h, minf(data.deck_h(s - 2.1, cx), data.deck_h(s + 2.1, cx))) - 0.45
				var bot := -10.0
				var base := data.center(s) + data.right(s) * cx
				_box(cliff, vc, base + Vector3(0, (top + bot) * 0.5, 0), yaw, Vector3(4.2, top - bot, 4.1), grass_top)
		s += 4.0
	for t in data.tunnels:
		if t.s1 < s0 or t.s0 > s1:
			continue
		var sgn := 1.0 if int(t.col) == 2 else -1.0
		var ss := maxf(floorf(maxf(t.s0 - 5.0, s0) / 4.0) * 4.0 + 2.0, t.s0 - 5.0)
		while ss < minf(t.s1, s1):
			var yaw2 := atan2(-data.forward(ss).x, -data.forward(ss).z)
			var dh2 := data.deck_h(ss, sgn * 4.0)
			var c0 := data.center(ss)
			var r0 := data.right(ss)
			var ch: float = t.height
			_box(cliff, vc, c0 + r0 * (sgn * 4.6) + Vector3(0, dh2 + ch + 0.6, 0), yaw2, Vector3(5.6, 1.2, 4.1), grass_top)
			if false:
				_box(cliff, vc, c0 + r0 * (sgn * 1.9) + Vector3(0, dh2 + ch * 0.5 - 0.2, 0), yaw2, Vector3(1.1, ch + 1.6, 4.1), rock_top)
			_box(cliff, vc, c0 + r0 * (sgn * 6.9) + Vector3(0, dh2 + ch * 0.5 - 0.2, 0), yaw2, Vector3(1.4, ch + 1.6, 4.1), rock_top)
			ss += 4.0
	# الفراغ بين الجسر والنفق: كان يبدو عشبًا صالحًا للجري وهو سقوط. نملؤه بنباتات وصخور ونلين حافتيه
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fill := {"bush": [], "boulder1": [], "flower_pink": [], "fern": []}
	for p in data.pits:
		var bits := int(p.mask)
		if float(p.s1) - float(p.s0) <= 16.0 or not (bits in [1, 2, 4]) or _in_canyon(data, float(p.s0) + 4.0):
			continue
		var px: float = TrackData.COLX[{1: 0, 2: 1, 4: 2}[bits]]
		for e in [[float(p.s0), 1.0], [float(p.s1), -1.0]]:
			if e[0] < s0 or e[0] >= s1:
				continue
			var ea: float = e[0] - 1.6 * e[1]
			var eb: float = e[0] + 1.2 * e[1]
			var hy := data.deck_h(ea, px) + 0.05
			var w0 := data.center(ea) + data.right(ea) * (px - 2.0) + Vector3(0, hy, 0)
			var w1 := data.center(ea) + data.right(ea) * (px + 2.0) + Vector3(0, hy, 0)
			var w2 := data.center(eb) + data.right(eb) * (px + 2.0) + Vector3(0, hy, 0)
			var w3 := data.center(eb) + data.right(eb) * (px - 2.0) + Vector3(0, hy, 0)
			_tq(edge, w0, w1, w2, w3, Vector2(0, 1), Vector2(0.4, 1), Vector2(0.4, 0), Vector2(0, 0))
		var q := 0
		var gs2 := float(p.s0) + 1.4
		while gs2 < float(p.s1) - 1.0:
			if gs2 >= s0 and gs2 < s1:
				var kd: String = "boulder1" if q == 0 else ["bush", "fern", "bush", "flower_pink"][q % 4]
				var jx2 := (1.0 if q % 2 == 0 else -1.0) * (0.0 if q == 0 else 0.75)
				var sc4 := 0.62 if kd == "boulder1" else 0.85
				var pp := data.center(gs2) + data.right(gs2) * (px + jx2) + Vector3(0, -0.12, 0)
				fill[kd].append(Transform3D(Basis.from_scale(Vector3.ONE * sc4), pp))
			gs2 += 2.6
			q += 1
	_commit(node, edge, _tile_mat("edge"))
	for kd2 in fill.keys():
		if not fill[kd2].is_empty() and NatureKit.handles(kd2):
			NatureKit.emit(kd2, fill[kd2], node, false)
	# فوانيس معلّقة داخل النفق مع هالة دافئة
	for t in data.tunnels:
		var lx: float = TrackData.COLX[int(t.col)]
		var kk := 0
		var sl := float(t.s0) + 12.0
		while sl < float(t.s1) - 6.0:
			if sl >= s0 and sl < s1:
				var side := 2.3 if kk % 2 == 0 else -2.3
				var lp := data.center(sl) + data.right(sl) * (lx + side) + Vector3(0, data.deck_h(sl, lx) + float(t.height) - 2.05, 0)
				_bb(node, "lantern_glow", lp, 1.0)
				var halo := MeshInstance3D.new()
				halo.mesh = quad("lantern_glow", 3.6, 3.6)
				halo.material_override = _halo_mat()
				halo.position = lp + Vector3(0, 0.75, 0)
				halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.add_child(halo)
			sl += 14.0
			kk += 1
	for t in data.tunnels:
		if t.s0 >= s0 and t.s0 < s1:
			var tlx: float = TrackData.COLX[int(t.col)]
			sprite_node("tunnel_mouth", 9.8, 11.0, tv._frame_xf(float(t.s0) - 5.3, tlx, -0.1), node)
	var glows: Array = []
	for t in data.tunnels:
		var tsg := 1.0 if int(t.col) == 2 else -1.0
		var gs := ceilf(maxf(t.s0, s0) / 9.0) * 9.0
		while gs < minf(t.s1, s1):
			var gp := data.center(gs) + data.right(gs) * (tsg * 4.0)
			gp.y += data.deck_h(gs, tsg * 4.0) + float(t.height) - 0.6
			glows.append(Transform3D(Basis.from_scale(Vector3.ONE * 3.2), gp))
			gs += 9.0
	if not glows.is_empty():
		var gq := QuadMesh.new()
		gq.size = Vector2(1, 1)
		tv._mmi(gq, glows, [], glow_mat(), node, false)
	for m in data.mounds:
		var sc := 0.5 * (float(m.s0) + float(m.s1))
		if sc < s0 or sc >= s1:
			continue
		var cc := data.center(sc)
		var rr := data.right(sc)
		var xc := 0.5 * (float(m.x0) + float(m.x1))
		var yawm := atan2(-data.forward(sc).x, -data.forward(sc).z)
		var dh3 := data.deck_h(sc, 4.0 if xc > 0.0 else -4.0)
		var ch3 := 6.5
		for t3 in data.tunnels:
			if t3.s0 >= float(m.s0) - 1.0 and t3.s0 <= float(m.s1):
				ch3 = float(t3.height)
		# التل: يُبنى كقطع قصيرة متفاوتة الارتفاع كي لا يبدو صندوقًا واحدًا
		var len := float(m.s1) - float(m.s0)
		var w := float(m.x1) - float(m.x0)
		var seg := 12.0
		var k := 0
		var sm := float(m.s0)
		while sm < float(m.s1):
			var sl := minf(seg, float(m.s1) - sm)
			var sc2 := sm + sl * 0.5
			var hh := 7.2 + 2.2 * sin(float(k) * 1.7) + 1.4 * sin(float(k) * 0.6)
			var cc2 := data.center(sc2)
			var rr2 := data.right(sc2)
			var yaw3 := atan2(-data.forward(sc2).x, -data.forward(sc2).z)
			var jx := 0.0 if (k == 0 or sm + sl >= float(m.s1) - 0.1) else 0.55 * sin(float(k) * 2.9)
			_box(cliff, vc, cc2 + rr2 * (xc + jx) + Vector3(0, dh3 + ch3 + 1.2 + hh * 0.5, 0), yaw3, Vector3(w, hh, sl + 0.2), grass_top)
			var topy := dh3 + ch3 + 1.2 + hh
			var kinds := ["pine", "bush", "oak", "bush", "pine"]
			var kn: String = kinds[k % 5]
			var sc_k := 0.8 if kn != "bush" else 2.2
			_bb(node, kn, cc2 + rr2 * (xc + sin(float(k) * 2.3) * w * 0.25) + Vector3(0, topy - 0.2, 0), sc_k)
			var sdm := 1.0 if xc > 0.0 else -1.0
			if k % 2 == 1:
				var bn: String = ["boulder1", "boulder2", "boulder3"][k % 3]
				var gp2 := cc2 + rr2 * (xc + sdm * (w * 0.5 + 1.0)) + Vector3(0, data.deck_h(sc2, xc) - 0.1, 0)
				_bb(node, bn, gp2, 1.5)
			if k % 2 == 0:
				_bb(node, "bush", cc2 + rr2 * (xc - sin(float(k) * 1.1) * w * 0.3) + Vector3(0, topy - 0.2, 0), 2.6)
			sm += sl
			k += 1
	_commit(node, vc, _vc_mat())
	_commit(node, cliff, _tile_mat("cliffwall"))


## أقرب مسافة جانبية مسموحة لعنصر زينة: حافة الطريق 6 + السياج، ثم نصف عرض اللوحة (الأشجار: 0.42 من العرض لأن زوايا التاج السفلية شفافة).
static func _xmin(kind: String, scl: float) -> float:
	var w: float = float(SIZE[kind][0]) * scl
	if kind == "oak" or kind == "pine" or kind == "pink_tree":
		return maxf(11.0, 7.4 + w * 0.42)
	return 7.4 + w * 0.5


## لوحة تواجه الكاميرا (تتأرجح للنباتات) عند موضع عالمي.
static func _bb(node: Node3D, n: String, pos: Vector3, scl: float) -> void:
	var sz: Array = SIZE[n]
	var mi := MeshInstance3D.new()
	mi.mesh = quad(n, float(sz[0]) * scl, float(sz[1]) * scl)
	mi.material_override = sprite_mat(n, true)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


# ------------------------------------------------------------------ الدعائم
static func _props(tv: TrackView, node: Node3D, s0: float, s1: float, ci: int) -> void:
	var data := tv.data
	var rng := RandomNumberGenerator.new()
	rng.seed = 60000 + ci * 31
	var d := tv.density
	var fences: Array = []
	var chk_fences: Array = []
	var ropes: Array = []
	var buckets := {}
	for k in ["oak", "boulder1", "boulder2", "boulder3", "grass_tall", "grass_short", "plant", "fern", "pine", "pink_tree", "rock", "bush", "flower_pink", "flower_white", "lamp", "sign", "sign_right", "tent", "log", "arrows", "crystal1", "crystal2", "mushroom1", "mushroom2", "oak_far", "pine_far"]:
		buckets[k] = []
	# أسوار: خشب على الأرض وحبال على الجسور
	var s := s0
	while s < s1 - 0.5:
		for sd in [-1.0, 1.0]:
			var sm := s + FENCE_LEN * 0.5
			if not data.solid_at(sm, sd * 4.0) or _in_tunnel_side(data, sm, sd):
				continue
			if NatureKit.enabled and sm < SLICE_END:
				continue
			if _in_canyon(data, sm):
				continue
			var p0 := _p(data, s, sd * 6.5, -0.02)
			var p1 := _p(data, s + FENCE_LEN, sd * 6.5, -0.02)
			var xv := (p1 - p0).normalized()
			var zv := data.right(sm)
			var yv := zv.cross(xv).normalized()
			zv = xv.cross(yv).normalized()
			var fxf := Transform3D(Basis(xv, yv, zv), (p0 + p1) * 0.5)
			if sm > TrackData.FINISH_S - 48.0 and sm < TrackData.FINISH_S + 18.0:
				chk_fences.append(fxf)
			else:
				fences.append(fxf)
		s += FENCE_LEN
	s = ceilf(s0 / ROPE_LEN) * ROPE_LEN
	while s < s1 - 0.5:
		var sr := s + ROPE_LEN * 0.5
		if _in_canyon(data, sr):
			for sd in [-1.0, 1.0]:
				var p0 := _p(data, s, sd * 6.3, 0.0)
				var p1 := _p(data, s + ROPE_LEN, sd * 6.3, 0.0)
				var xv := (p1 - p0).normalized()
				var zv := data.right(sr)
				var yv := zv.cross(xv).normalized()
				zv = xv.cross(yv).normalized()
				ropes.append(Transform3D(Basis(xv, yv, zv), (p0 + p1) * 0.5))
		s += ROPE_LEN
	# فوانيس: عمود كل ~42 م بالتناوب
	var ls := ceilf(s0 / 42.0) * 42.0 + 11.0
	while ls < s1:
		var lsd := -1.0 if int(ls / 42.0) % 2 == 0 else 1.0
		if not _in_tunnel_side(data, ls, lsd) and not _in_canyon(data, ls) and data.solid_at(ls, 4.0):
			buckets["lamp"].append(Transform3D(Basis.IDENTITY, _p(data, ls, lsd * 8.6, -0.05)))
		ls += 42.0
	# لافتات المنعطف: عند كل انحناء واضح على الجانب الخارجي
	var ss := ceilf(s0 / 9.0) * 9.0
	while ss < s1:
		var tn := _turn(data, ss)
		if absf(tn) > 0.05 and not _in_tunnel(data, ss) and not _in_canyon(data, ss) and int(ss / 9.0) % 2 == 0:
			var left := tn > 0.0
			var side := 1.0 if left else -1.0     # الجهة الخارجية
			buckets["sign" if left else "sign_right"].append(Transform3D(Basis.from_scale(Vector3.ONE * 1.15), _p(data, ss, side * 9.4, -0.05)))
		ss += 9.0
	# مفرق الطريق: سهمان أخضر/أحمر قبل التفرع
	for f in data.forks:
		for ds in [-26.0, -12.0]:
			var sf: float = float(f.s0) + ds
			if sf >= s0 and sf < s1:
				for sd in [-1.0, 1.0]:
					buckets["arrows"].append(Transform3D(Basis.from_scale(Vector3.ONE * 1.1), _p(data, sf, sd * 9.2, -0.05)))
	# خيمة عند البداية وعند النهاية، وجذوع مجوّفة متناثرة
	for ts in [[22.0, -1.0], [988.0, 1.0]]:
		if ts[0] >= s0 and ts[0] < s1:
			buckets["tent"].append(Transform3D(Basis.from_scale(Vector3.ONE * 1.15), _p(data, ts[0], ts[1] * 12.5, -0.05)))
	for ls2 in [70.0, 360.0, 625.0, 780.0]:
		if ls2 >= s0 and ls2 < s1:
			buckets["log"].append(Transform3D(Basis.from_scale(Vector3.ONE * 1.2), _p(data, ls2, (-1.0 if int(ls2) % 3 == 0 else 1.0) * 10.5, -0.05)))
	# أشجار وصخور وشجيرات وزهور: مساحة القيادة (|x| < 7.4) خالية دائمًا؛ الصغير قرب الحافة والكبير في الخلفية
	s = s0
	while s < s1:
		for sd in [-1.0, 1.0]:
			var sp := s + rng.randf() * 6.0
			if _in_tunnel_side(data, sp, sd) or _in_canyon(data, sp):
				continue
			if NatureKit.enabled and sp < SLICE_END:
				continue
			if rng.randf() < 0.34 * d:
				var rr := rng.randf()
				var kind := "oak" if rr < 0.4 else ("pine" if rr < 0.78 else "pink_tree")
				var sc1 := rng.randf_range(0.8, 1.5)
				var xx: float = sd * maxf(rng.randf_range(11.0, 34.0), _xmin(kind, sc1))
				buckets[kind].append(Transform3D(Basis.from_scale(Vector3.ONE * sc1), _p(data, sp, xx, -0.05)))
			if rng.randf() < 0.22 * d:
				var rk: String = ["rock", "boulder1", "boulder2", "boulder3"][rng.randi() % 4]
				var sc2 := rng.randf_range(0.7, 1.6)
				var xr: float = sd * maxf(rng.randf_range(9.0, 22.0), _xmin(rk, sc2))
				buckets[rk].append(Transform3D(Basis.from_scale(Vector3.ONE * sc2), _p(data, sp + 1.0, xr, -0.05)))
			# بلورات وفطر: تلميع بصري على جانبي الطريق (دون الاقتراب من مساحة القيادة)
			if rng.randf() < 0.16 * d:
				var ck: String = "crystal1" if rng.randf() < 0.5 else "crystal2"
				var scc := rng.randf_range(0.8, 1.4)
				buckets[ck].append(Transform3D(Basis.from_scale(Vector3.ONE * scc), _p(data, sp + 3.0, sd * maxf(rng.randf_range(9.0, 18.0), _xmin(ck, scc)), -0.05)))
			if rng.randf() < 0.2 * d:
				var mk: String = "mushroom1" if rng.randf() < 0.55 else "mushroom2"
				var scm := rng.randf_range(0.75, 1.35)
				buckets[mk].append(Transform3D(Basis.from_scale(Vector3.ONE * scm), _p(data, sp + 4.0, sd * maxf(rng.randf_range(8.6, 16.0), _xmin(mk, scm)), -0.05)))
			var near_fork := false
			for f2 in data.forks:
				if sp > float(f2.s0) - 22.0 and sp < float(f2.s0) + 32.0:
					near_fork = true
			if near_fork:
				continue
			if rng.randf() < 0.6 * d:
				var sc3 := rng.randf_range(0.7, 1.5)
				buckets["bush"].append(Transform3D(Basis.from_scale(Vector3.ONE * sc3), _p(data, sp + 2.0, sd * maxf(rng.randf_range(8.6, 15.0), _xmin("bush", sc3)), -0.05)))
			for k in range(int(3.0 * d) + 1):
				var tk: String = ["grass_tall", "grass_short", "grass_short", "grass_tall"][rng.randi() % 4]
				var sc4 := rng.randf_range(0.6, 1.1)
				buckets[tk].append(Transform3D(Basis.from_scale(Vector3.ONE * sc4), _p(data, s + rng.randf() * 6.0, sd * maxf(rng.randf_range(8.0, 15.0), _xmin(tk, sc4)), -0.05)))
			if rng.randf() < 0.35 * d:
				var pk := "plant" if rng.randf() < 0.5 else "fern"
				var sc5 := rng.randf_range(0.6, 1.0)
				buckets[pk].append(Transform3D(Basis.from_scale(Vector3.ONE * sc5), _p(data, s + rng.randf() * 6.0, sd * maxf(rng.randf_range(8.2, 13.0), _xmin(pk, sc5)), -0.05)))
			for k in range(int(3.0 * d) + 1):
				var fk := "flower_pink" if rng.randf() < 0.55 else "flower_white"
				var sc6 := rng.randf_range(0.45, 0.85)
				buckets[fk].append(Transform3D(Basis.from_scale(Vector3.ONE * sc6), _p(data, s + rng.randf() * 6.0, sd * maxf(rng.randf_range(8.0, 12.0), _xmin(fk, sc6)), -0.05)))
		s += 6.0
	# شريط غابة قريب من الطريق (نسخة 3D فقط): أشجار وشجيرات وصخور خلف السياج مباشرة كما في المرجع
	if NatureKit.enabled:
		var sr := ceilf(s0 / 9.0) * 9.0
		while sr < s1:
			for sd in [-1.0, 1.0]:
				var sp2 := sr + rng.randf() * 5.0
				if _in_tunnel_side(data, sp2, sd) or _in_canyon(data, sp2) or not data.solid_at(sp2, sd * 4.0):
					continue
				var nf := false
				for f3 in data.forks:
					if sp2 > float(f3.s0) - 22.0 and sp2 < float(f3.s0) + 150.0:
						nf = true
				if nf or sp2 < SLICE_END:
					continue
				var r3 := rng.randf()
				if r3 < 0.55:
					var tk2 := "oak" if rng.randf() < 0.6 else "pine"
					buckets[tk2].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.85, 1.15)), _p(data, sp2, sd * rng.randf_range(10.5, 13.5), -0.05)))
				elif r3 < 0.8:
					buckets["boulder1"].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.6, 1.0)), _p(data, sp2, sd * rng.randf_range(8.4, 10.0), -0.1)))
				buckets["bush"].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.6, 0.9)), _p(data, sp2 + 2.5, sd * rng.randf_range(7.8, 9.0), -0.05)))
			sr += 9.0
	if NatureKit.enabled and s0 < SLICE_END:   # يشمل ما خلف الانطلاق
		_slice_forest(data, buckets, s0, minf(s1, SLICE_END), rng)
	# لا شجيرة داخل فطر أو خيمة أو جذع أو فانوس (كانت تقطع اللوحات)
	for bk in ["bush", "boulder1", "boulder2", "flower_pink", "flower_white", "grass_tall"]:
		var big: bool = bk in ["bush", "boulder1", "boulder2"]
		buckets[bk] = buckets[bk].filter(func(xf: Transform3D) -> bool:
			for ok in ["mushroom1", "mushroom2", "tent", "log", "lamp"]:
				var rad: float = {"tent": 4.2, "log": 4.0, "lamp": 1.5}.get(ok, 2.7) * (1.0 if big else 0.6)
				for ox in buckets[ok]:
					if xf.origin.distance_squared_to((ox as Transform3D).origin) < rad * rad:
						return false
			return true)
	# ظلال ناعمة تحت الأشجار والصخور والشجيرات
	var shadows: Array = []
	var shadow_w := {"oak": 0.62, "pink_tree": 0.62, "pine": 0.5, "boulder1": 0.75, "boulder2": 0.75, "boulder3": 0.75, "rock": 0.75, "bush": 0.8, "crystal1": 0.8, "crystal2": 0.8, "mushroom1": 0.75, "mushroom2": 0.75, "plant": 0.7, "fern": 0.7, "tent": 0.7, "lamp": 0.3}
	for k in shadow_w.keys():
		if NatureKit.handles(k) and k != "bush":
			continue
		for xf in buckets[k]:
			var base: Transform3D = xf
			var w: float = SIZE[k][0] * base.basis.get_scale().x * float(shadow_w[k])
			var pos := base.origin + Vector3(0, 0.06, 0.0)
			shadows.append(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(w, w * 0.62, 1.0)), pos))
	if not shadows.is_empty():
		var sq := QuadMesh.new()
		sq.size = Vector2(1, 1)
		tv._mmi(sq, shadows, [], shadow_mat(), node, false)
	_fence_mm(node, "fence", FENCE_LEN * 1.02, FENCE_H, fences)
	_fence_mm(node, "checker_fence", FENCE_LEN * 1.02, FENCE_LEN * 1.02 / 7.76, chk_fences)
	_fence_mm(node, "rope", ROPE_LEN * 1.02, ROPE_H, ropes)
	for k in buckets.keys():
		var xfs: Array = buckets[k]
		if xfs.is_empty():
			continue
		if NatureKit.handles(k):
			NatureKit.emit(k, xfs, node, true)
			continue
		var sz: Array = SIZE[k]
		tv._mmi(quad(k, sz[0], sz[1]), xfs, [], sprite_mat(k, true), node, false)


static func _fence_mm(node: Node3D, n: String, w: float, h: float, xfs: Array) -> void:
	if xfs.is_empty():
		return
	var fm := MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.mesh = quad(n, w, h)
	fm.instance_count = xfs.size()
	for i in range(xfs.size()):
		fm.set_instance_transform(i, xfs[i])
	var fi := MultiMeshInstance3D.new()
	fi.multimesh = fm
	fi.material_override = sprite_mat(n, false)
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(fi)


# ------------------------------------------------------------------ الخلفية والشلالات
static func build_far(tv: TrackView) -> void:
	var data := tv.data
	var far := Node3D.new()
	far.name = "Far"
	tv.add_child(far)
	tv.far_nodes = far
	# أسطوانة بانورامية تتبع الكاميرا (مرآة أفقية كي تتصل الحواف)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 72
	for i in range(seg):
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var p0 := Vector3(sin(a0) * BACK_R, 0, cos(a0) * BACK_R)
		var p1 := Vector3(sin(a1) * BACK_R, 0, cos(a1) * BACK_R)
		var u0 := float(i) / float(seg)
		var u1 := float(i + 1) / float(seg)
		var q := [[p0, Vector2(u0, 1)], [p1, Vector2(u1, 1)], [p1 + Vector3(0, BACK_H, 0), Vector2(u1, 0)], [p0, Vector2(u0, 1)], [p1 + Vector3(0, BACK_H, 0), Vector2(u1, 0)], [p0 + Vector3(0, BACK_H, 0), Vector2(u0, 0)]]
		for v in q:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var ring := MeshInstance3D.new()
	ring.mesh = st.commit()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\nuniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;\nuniform float reps = 4.0;\nvoid fragment(){ float m = abs(fract(UV.x * reps * 0.5) * 2.0 - 1.0); ALBEDO = texture(tex, vec2(m, UV.y)).rgb; }\n"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tex", tex("backdrop"))
	sm.set_shader_parameter("reps", BACK_REPS)
	ring.material_override = sm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.extra_cull_margin = 4096.0
	far.add_child(ring)
	tv.art_ring = ring
	# أرض عشبية واسعة تصل إلى قاعدة الخلفية
	var pm := PlaneMesh.new()
	pm.size = Vector2(760, 760)
	var plane := MeshInstance3D.new()
	plane.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_texture = tex("grass")
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	gm.texture_repeat = true
	gm.uv1_scale = Vector3(130, 130, 1)
	gm.albedo_color = Color(0.9, 0.95, 0.85)
	plane.material_override = gm
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plane.extra_cull_margin = 4096.0
	far.add_child(plane)
	tv.art_plane = plane
	# بتلات وأوراق متطايرة حول اللاعب
	var fx := GPUParticles3D.new()
	fx.amount = int(60.0 * clampf(tv.density, 0.3, 1.0)) + 10
	fx.lifetime = 9.0
	fx.preprocess = 9.0
	fx.local_coords = false
	fx.visibility_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 30, 120))
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(28, 6, 34)
	pmat.direction = Vector3(0.5, -0.25, 0.1)
	pmat.spread = 40.0
	pmat.initial_velocity_min = 0.8
	pmat.initial_velocity_max = 2.2
	pmat.gravity = Vector3(0.35, -0.25, 0.0)
	pmat.angular_velocity_min = -120.0
	pmat.angular_velocity_max = 120.0
	pmat.scale_min = 0.5
	pmat.scale_max = 1.2
	var cg := Gradient.new()
	cg.offsets = PackedFloat32Array([0.0, 0.34, 0.67, 1.0])
	cg.colors = PackedColorArray([Color("ff7ac8"), Color("ffe05a"), Color("8be84a"), Color("ffffff")])
	var cgt := GradientTexture1D.new()
	cgt.gradient = cg
	pmat.color_initial_ramp = cgt
	fx.process_material = pmat
	var pq := QuadMesh.new()
	pq.size = Vector2(0.22, 0.22)
	fx.draw_pass_1 = pq
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.vertex_color_use_as_albedo = true
	qm.albedo_texture = _radial(Color(1, 1, 1, 1))
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.cull_mode = BaseMaterial3D.CULL_DISABLED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.billboard_keep_scale = true
	pq.material = qm
	far.add_child(fx)
	tv.set_meta("art_fx", fx)
	# شلالات كبيرة بجانب المسار (لوحات تواجه المسار)
	var falls := [[150.0, -1.0], [300.0, 1.0], [412.0, -1.0], [424.0, 1.0], [570.0, -1.0], [705.0, 1.0], [830.0, -1.0], [908.0, 1.0], [922.0, -1.0], [985.0, 1.0]]
	for f in falls:
		var s: float = f[0]
		var sd: float = f[1]
		var fx_x := 26.5 if _is_pool(s) else 30.0
		var pos := data.center(s) + data.right(s) * (sd * fx_x)
		pos.y = data.center(s).y + data.deck_h(s, 0.0) - 1.0
		var dir := data.center(s) - pos
		dir.y = 0.0
		var mi := MeshInstance3D.new()
		var fw := 36.0
		mi.mesh = quad("cliff_fall", fw, fw * FALL_ASPECT)
		mi.material_override = _fall_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(Basis.looking_at(-dir.normalized(), Vector3.UP), pos)
		far.add_child(mi)
		# رذاذ عند قاعدة الشلال
		far.add_child(_mist(pos + data.right(s) * (-sd * 4.0) + Vector3(0, 1.0, 0), 26.0))
		if tv.density >= 0.5:
			far.add_child(_spray(pos + data.right(s) * (-sd * 5.0) + Vector3(0, 0.6, 0), tv.density))
	# رذاذ عند حفرتي القفز
	for pit in data.pits:
		if int(pit.mask) != 7:
			continue
		var sc: float = 0.5 * (float(pit.s0) + float(pit.s1))
		pass   # أزيل ضباب الحفر: كان يغسل الصورة بالأبيض فوق الطريق


const FALL_ASPECT := 0.66

## الشريحة التجريبية للأسلوب الجديد: أول SLICE_END متر بغابة ثلاثية الأبعاد كثيفة بلا لوحات ولا سياج
const SLICE_END := 100.0


static func _slice_forest(data: TrackData, buckets: Dictionary, s0: float, s1: float, rng: RandomNumberGenerator) -> void:
	for sd in [-1.0, 1.0]:
		# حافة العشب: خصلات عشب وزهور وشجيرات ملاصقة للطريق
		var s := s0
		while s < s1:
			var x: float = sd * rng.randf_range(6.6, 8.4)
			var r := rng.randf()
			var k := "grass_tall" if r < 0.55 else ("flower_pink" if r < 0.7 else ("flower_white" if r < 0.8 else "bush"))
			buckets[k].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.1)), _p(data, s, x, -0.05)))
			if rng.randf() < 0.12:
				var mk: String = "mushroom1" if rng.randf() < 0.5 else "mushroom2"
				buckets[mk].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.0)), _p(data, s + 0.7, sd * rng.randf_range(8.0, 9.5), -0.05)))
			s += rng.randf_range(1.2, 2.2)
		# صف أول من الأشجار والصخور خلف الحافة مباشرة
		s = s0 + rng.randf() * 3.0
		while s < s1:
			if rng.randf() < 0.75:
				buckets["oak"].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.95, 1.25)), _p(data, s, sd * rng.randf_range(10.0, 12.5), -0.05)))
			else:
				buckets["boulder2"].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.1)), _p(data, s, sd * rng.randf_range(9.2, 11.0), -0.1)))
			buckets["bush"].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.0)), _p(data, s + 3.0, sd * rng.randf_range(9.0, 10.0), -0.05)))
			s += rng.randf_range(5.0, 7.5)
		# عمق الغابة: أشجار كثيفة متداخلة تحجب اللوحة الخلفية
		s = s0
		while s < s1:
			var kk := "pine_far" if rng.randf() < 0.45 else "oak_far"
			buckets[kk].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(1.2, 1.7)), _p(data, s, sd * rng.randf_range(15.0, 30.0), -0.05)))
			s += rng.randf_range(4.0, 6.0)
		# جروف صخرية بعيدة
		s = s0 + rng.randf() * 10.0
		while s < s1:
			buckets["boulder1"].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(2.6, 3.8)), _p(data, s, sd * rng.randf_range(32.0, 40.0), -0.3)))
			s += rng.randf_range(14.0, 22.0)


## رذاذ متصاعد عند قاعدة الشلال (جسيمات خفيفة، تُعطَّل في الجودة المنخفضة)
static func _spray(pos: Vector3, dens: float) -> GPUParticles3D:
	var fx := GPUParticles3D.new()
	fx.position = pos
	fx.amount = int(16.0 * clampf(dens, 0.5, 1.0)) + 4
	fx.lifetime = 1.7
	fx.preprocess = 1.7
	fx.local_coords = true
	fx.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 12, 40))
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(11.0, 0.3, 4.0)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 28.0
	pm.initial_velocity_min = 1.6
	pm.initial_velocity_max = 3.6
	pm.gravity = Vector3(0, -1.2, 0)
	pm.scale_min = 1.6
	pm.scale_max = 3.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 1.3))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var cg := Gradient.new()
	cg.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	cg.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(0.92, 0.98, 1, 0.42), Color(0.9, 0.97, 1, 0.0)])
	var cgt := GradientTexture1D.new()
	cgt.gradient = cg
	pm.color_ramp = cgt
	fx.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	fx.draw_pass_1 = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_texture = _radial(Color.WHITE)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	fx.material_override = m
	return fx


static func _is_pool(s: float) -> bool:
	for pl in POOLS:
		if absf(float(pl[0]) - s) < 1.0:
			return true
	return false


static func _fall_mat(tn := "cliff_fall") -> ShaderMaterial:
	if _mat.has("fall" + tn):
		return _mat["fall" + tn]
	var sh := Shader.new()
	sh.code = "shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) discard;
	float water = smoothstep(0.10, 0.38, c.b - c.r) * smoothstep(0.95, 0.80, UV.y);
	float st = 0.5 + 0.5 * sin(UV.y * 70.0 - TIME * 7.0 + sin(UV.x * 42.0) * 2.6);
	float st2 = 0.5 + 0.5 * sin(UV.y * 31.0 - TIME * 4.2 + UV.x * 18.0);
	vec3 rgb = c.rgb + vec3(0.10, 0.14, 0.18) * water * (st * 0.7 + st2 * 0.3);
	ALBEDO = clamp(rgb, 0.0, 1.0);
}
"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", tex(tn))
	_mat["fall" + tn] = m
	return m


static func _radial(c: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([c, Color(c.r, c.g, c.b, c.a * 0.45), Color(c.r, c.g, c.b, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 96
	t.height = 96
	return t


static func shadow_mat() -> StandardMaterial3D:
	if _mat.has("shadow"):
		return _mat["shadow"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _radial(Color(0.05, 0.12, 0.05, 0.42))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat["shadow"] = m
	return m


static func glow_mat() -> StandardMaterial3D:
	if _mat.has("glow"):
		return _mat["glow"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _radial(Color(1.0, 0.82, 0.35, 0.95))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mat["glow"] = m
	return m


## لوحة عامة للعقبات والبوابات
static func sprite_node(n: String, w: float, h: float, xf: Transform3D, parent: Node3D, mode := "bottom") -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	match mode:
		"bottom": q.center_offset = Vector3(0, h * 0.5, 0)
		"top": q.center_offset = Vector3(0, -h * 0.5, 0)
		_: q.center_offset = Vector3.ZERO
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = sprite_mat(n, false)
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _mist(pos: Vector3, w: float) -> MeshInstance3D:
	var m := _mat.get("mist") as StandardMaterial3D
	if m == null:
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = tex("mist")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		m.albedo_color = Color(1, 1, 1, 0.32)
		_mat["mist"] = m
	var mi := MeshInstance3D.new()
	mi.mesh = quad("mist", w, w * 0.36)
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## عرض البحيرة عند s: أملس عند الأطراف ومتموّج
static func _pool_w(s: float, pl: Array) -> float:
	var d := absf(s - float(pl[0]))
	var half: float = float(pl[2])
	if d >= half:
		return 0.0
	var t := 1.0 - d / half
	return (FALL_X - 12.0) * smoothstep(0.0, 0.45, t) * (0.85 + 0.15 * sin(s * 0.45))


## تتبّع الخلفية والأرض للكاميرا/اللاعب
static func follow(tv: TrackView, s: float) -> void:
	if tv.art_ring == null:
		return
	var c := tv.data.center(s)
	var gy := c.y + tv.data.deck_h(s, 0.0) - 0.3
	# تحت الجسور تنخفض الأرض البعيدة ليظهر الوادي
	var dist := 1000.0
	for cn in tv.data.canyon:
		dist = minf(dist, maxf(0.0, maxf(float(cn[0]) - s, s - float(cn[1]))))
	if tv.has_meta("art_fx"):
		(tv.get_meta("art_fx") as GPUParticles3D).position = Vector3(c.x, c.y + 4.0, c.z)
	var k := clampf(1.0 - dist / 40.0, 0.0, 1.0)
	var py := gy - 0.9 - 9.6 * k
	tv.art_plane.position = Vector3(c.x, py, c.z)
	(tv.art_plane.material_override as StandardMaterial3D).uv1_offset = Vector3(c.x / 5.846, c.z / 5.846, 0)
	tv.art_ring.position = Vector3(c.x, py - BACK_H * 0.075, c.z)
