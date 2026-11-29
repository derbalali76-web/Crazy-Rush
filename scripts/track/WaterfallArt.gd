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
	"oak": [10.0, 9.0], "pine": [8.4, 11.0], "rock": [4.4, 3.0], "bush": [1.8, 1.8],
	"flower_pink": [0.93, 1.2], "flower_white": [0.97, 1.2], "lamp": [3.2, 5.2], "sign": [2.2, 2.6],
}
const FENCE_LEN := 6.0
const FENCE_H := 1.5

static var _tex: Dictionary = {}
static var _mat: Dictionary = {}
static var _mesh: Dictionary = {}


static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load(D + n + ".webp")
	return _tex[n]


static func sprite_mat(n: String, billboard: bool, flip := false) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [n, billboard, flip]
	if _mat.has(key):
		return _mat[key]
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
	if flip:
		m.uv1_scale = Vector3(-1, 1, 1)
		m.uv1_offset = Vector3(1, 0, 0)
	_mat[key] = m
	return m


static func quad(n: String, w: float, h: float) -> QuadMesh:
	var key := "%s|%s|%s" % [n, w, h]
	if _mesh.has(key):
		return _mesh[key]
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	q.center_offset = Vector3(0, h * 0.5, 0)
	_mesh[key] = q
	return q


static func _vc_mat() -> StandardMaterial3D:
	if _mat.has("vc"):
		return _mat["vc"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat["vc"] = m
	return m


static func _dirt_mat() -> StandardMaterial3D:
	if _mat.has("dirt"):
		return _mat["dirt"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex("dirt")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.texture_repeat = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat["dirt"] = m
	return m


# ------------------------------------------------------------------ أدوات
static func _p(data: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return data.center(s) + data.right(s) * x + Vector3(0, data.deck_h(s, x) + dy, 0)


static func _q(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(v)


static func _in_pit_full(data: TrackData, s: float) -> bool:
	for p in data.pits:
		if s >= p.s0 and s < p.s1 and int(p.mask) == 7:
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
	var canyon := tv._in_canyon(0.5 * (s0 + s1))
	if canyon:
		return
	_props(tv, node, s0, s1, ci)


static func _floor(data: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := s0
	while s < s1 - 0.01:
		var sn := minf(s + 2.0, s1)
		for col in range(3):
			var cx: float = TrackData.COLX[col]
			if not data.solid_at(0.5 * (s + sn), cx):
				continue
			var x0 := cx - 2.0
			var x1 := cx + 2.0
			var pa := _p(data, s, x0, 0.02)
			var pb := _p(data, s, x1, 0.02)
			var pc := _p(data, sn, x1, 0.02)
			var pd := _p(data, sn, x0, 0.02)
			var u0 := (x0 + 6.0) / 7.0
			var u1 := (x1 + 6.0) / 7.0
			var v0 := s / 7.0
			var v1 := sn / 7.0
			var uvs := [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uvs[idx])
				st.add_vertex([pa, pb, pc, pd][idx])
		s = sn
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _dirt_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


## حواف حجرية + أرض عشبية جانبية + جدران وماء داخل حفر القفز
static func _edges(data: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color("bdb1c4")
	var stone_d := Color("9a8ea6")
	var xs := [6.5, 7.6, 16.0, 34.0, 62.0]
	var dys := [0.0, 0.0, 0.25, 1.4, 5.0]
	var cols := [Color("7ddc4c"), Color("66cc42"), Color("54ba3c"), Color("4aa838"), Color("58b88e")]
	var rock := Color("8a6a52")
	var water := Color("3cb8ff")
	var s := s0
	var step := 2.0
	while s < s1 - 0.01:
		var sn := minf(s + step, s1)
		var pit := _in_pit_full(data, 0.5 * (s + sn))
		for sd in [-1.0, 1.0]:
			# حافة حجرية (مرتفعة قليلًا) بعرض 0.7 + جانبها
			var a := _p(data, s, sd * 5.95, 0.07)
			var b := _p(data, s, sd * 6.6, 0.07)
			var c := _p(data, sn, sd * 6.6, 0.07)
			var d := _p(data, sn, sd * 5.95, 0.07)
			var cc := stone if int(s / 2.0) % 2 == 0 else stone_d
			if sd > 0:
				_q(st, a, b, c, d, cc)
			else:
				_q(st, b, a, d, c, cc)
			# الأرض العشبية
			for k in range(xs.size() - 1):
				var g0 := _p(data, s, sd * xs[k], dys[k] - 0.04)
				var g1 := _p(data, s, sd * xs[k + 1], dys[k + 1] - 0.04)
				var g2 := _p(data, sn, sd * xs[k + 1], dys[k + 1] - 0.04)
				var g3 := _p(data, sn, sd * xs[k], dys[k] - 0.04)
				var gc: Color = (cols[k] as Color).lerp(cols[k + 1], 0.5)
				_q(st, g0, g1, g2, g3, gc)
			if pit:
				# جدار الحفرة نحو الماء
				var t0 := _p(data, s, sd * 6.5, -0.04)
				var t1 := _p(data, sn, sd * 6.5, -0.04)
				_q(st, t0, t1, t1 + Vector3(0, -3.2, 0), t0 + Vector3(0, -3.2, 0), rock)
		if pit:
			var w0 := _p(data, s, -6.5, -2.4)
			var w1 := _p(data, s, 6.5, -2.4)
			var w2 := _p(data, sn, 6.5, -2.4)
			var w3 := _p(data, sn, -6.5, -2.4)
			_q(st, w0, w1, w2, w3, water)
		s = sn
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _vc_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


# ------------------------------------------------------------------ الدعائم
static func _props(tv: TrackView, node: Node3D, s0: float, s1: float, ci: int) -> void:
	var data := tv.data
	var rng := RandomNumberGenerator.new()
	rng.seed = 60000 + ci * 31
	var d := tv.density
	var fences: Array = []
	var buckets := {}
	for k in ["oak", "pine", "rock", "bush", "flower_pink", "flower_white", "lamp", "sign", "sign_r"]:
		buckets[k] = []
	# أسوار خشبية على جانبي المسار حيث توجد أرضية
	var s := s0
	while s < s1 - 0.5:
		for sd in [-1.0, 1.0]:
			var sm := s + FENCE_LEN * 0.5
			if not data.solid_at(sm, sd * 4.0) or _in_tunnel(data, sm):
				continue
			var p0 := _p(data, s, sd * 6.5, -0.02)
			var p1 := _p(data, s + FENCE_LEN, sd * 6.5, -0.02)
			var xv := (p1 - p0).normalized()
			var zv := data.right(sm)
			var yv := zv.cross(xv).normalized()
			zv = xv.cross(yv).normalized()
			fences.append(Transform3D(Basis(xv, yv, zv), (p0 + p1) * 0.5 - xv * 0.0))
		s += FENCE_LEN
	# فوانيس: عمود كل ~42 م بالتناوب
	var ls := ceilf(s0 / 42.0) * 42.0 + 11.0
	while ls < s1:
		if not _in_tunnel(data, ls) and data.solid_at(ls, 4.0):
			var lsd := -1.0 if int(ls / 42.0) % 2 == 0 else 1.0
			buckets["lamp"].append(Transform3D(Basis.from_scale(Vector3.ONE * 1.0), _p(data, ls, lsd * 8.2, -0.05)))
		ls += 42.0
	# لافتات المنعطف: عند كل انحناء واضح على الجانب الخارجي
	var ss := ceilf(s0 / 9.0) * 9.0
	while ss < s1:
		var tn := _turn(data, ss)
		if absf(tn) > 0.05 and not _in_tunnel(data, ss) and int(ss / 9.0) % 2 == 0:
			var left := tn > 0.0
			var side := 1.0 if left else -1.0     # الجهة الخارجية
			var key := "sign" if left else "sign_r"
			buckets[key].append(Transform3D(Basis.from_scale(Vector3.ONE * 1.15), _p(data, ss, side * 8.0, -0.05)))
		ss += 9.0
	# أشجار وصخور وشجيرات وزهور
	s = s0
	while s < s1:
		for sd in [-1.0, 1.0]:
			var sp := s + rng.randf() * 6.0
			if _in_tunnel(data, sp):
				continue
			if rng.randf() < 0.34 * d:
				var kind := "oak" if rng.randf() < 0.5 else "pine"
				var xx: float = sd * rng.randf_range(11.0, 34.0)
				buckets[kind].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.5)), _p(data, sp, xx, -0.05)))
			if rng.randf() < 0.22 * d:
				var xr: float = sd * rng.randf_range(9.0, 22.0)
				buckets["rock"].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.6)), _p(data, sp + 1.0, xr, -0.05)))
			if rng.randf() < 0.6 * d:
				buckets["bush"].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.5)), _p(data, sp + 2.0, sd * rng.randf_range(7.3, 14.0), -0.05)))
			for k in range(int(3.0 * d) + 1):
				var fk := "flower_pink" if rng.randf() < 0.55 else "flower_white"
				buckets[fk].append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.4)), _p(data, s + rng.randf() * 6.0, sd * rng.randf_range(7.2, 12.0), -0.05)))
		s += 6.0
	if not fences.is_empty():
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		fm.mesh = quad("fence", FENCE_LEN * 1.02, FENCE_H)
		fm.instance_count = fences.size()
		for i in range(fences.size()):
			fm.set_instance_transform(i, fences[i])
		var fi := MultiMeshInstance3D.new()
		fi.multimesh = fm
		fi.material_override = sprite_mat("fence", false)
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(fi)
	for k in buckets.keys():
		var xfs: Array = buckets[k]
		if xfs.is_empty():
			continue
		var base: String = "sign" if k == "sign_r" else k
		var sz: Array = SIZE[base]
		tv._mmi(quad(base, sz[0], sz[1]), xfs, [], sprite_mat(base, true, k == "sign_r"), node, false)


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
	gm.albedo_color = Color("58b83c")
	plane.material_override = gm
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plane.extra_cull_margin = 4096.0
	far.add_child(plane)
	tv.art_plane = plane
	# شلالات كبيرة بجانب المسار (لوحات تواجه المسار)
	var falls := [[150.0, -1.0], [300.0, 1.0], [412.0, -1.0], [424.0, 1.0], [570.0, -1.0], [705.0, 1.0], [830.0, -1.0], [908.0, 1.0], [922.0, -1.0], [985.0, 1.0]]
	for f in falls:
		var s: float = f[0]
		var sd: float = f[1]
		var pos := data.center(s) + data.right(s) * (sd * 34.0)
		pos.y = data.center(s).y + data.deck_h(s, 0.0) - 3.5
		var dir := data.center(s) - pos
		dir.y = 0.0
		var mi := MeshInstance3D.new()
		mi.mesh = quad("waterfall", 58.0, 58.0 / 1.58)
		mi.material_override = sprite_mat("waterfall", false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(Basis.looking_at(-dir.normalized(), Vector3.UP), pos)
		far.add_child(mi)


## تتبّع الخلفية والأرض للكاميرا/اللاعب
static func follow(tv: TrackView, s: float) -> void:
	if tv.art_ring == null:
		return
	var c := tv.data.center(s)
	var gy := c.y + tv.data.deck_h(s, 0.0) - 0.3
	tv.art_plane.position = Vector3(c.x, gy - 0.9, c.z)
	tv.art_ring.position = Vector3(c.x, gy - 0.9 - BACK_H * 0.075, c.z)
