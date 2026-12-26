class_name CityArt
extends RefCounted
## رسم حلبة «المدينة» (layout 7) من صورتها في شاشة المسارات: طرق مرتفعة مبللة بأضواء النيون بين ناطحات سحاب ليلًا.
## لا تضاريس هنا: كل الطريق معلق فوق أرض المدينة (FLOOR_Y).

const FLOOR_Y := -30.0
const CAVE := [-900.0, -899.0]
const ROOFS := [[641.0, 760.0]]           # أسطح أبراج
const TOWERS := ["c_tower_a", "c_tower_b", "c_tower_c", "c_tower_d", "c_cyl", "c_tower_b", "c_tower_c"]

static var _m := {}
static var _pts := PackedVector2Array()
static var _for := ""


static func ground_mat() -> ShaderMaterial:
	return road_mat()


static func road_mat() -> ShaderMaterial:
	if not _m.has("r"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/city_road.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		_m["r"] = m
	return _m["r"]


static func _slab_mat() -> Material:
	if not _m.has("s"):
		var m: ShaderMaterial = ValleyKit.mat("city").duplicate()
		var sh := Shader.new()
		sh.code = (m.shader as Shader).code.replace("cull_back", "cull_disabled")
		m.shader = sh
		_m["s"] = m
	return _m["s"]


## لوح ضوئي: مادة مشتركة لكل من يضيء في اللحظة نفسها.
static func panel_mat(k: String, col: Color, arrows: bool) -> ShaderMaterial:
	if not _m.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/city_panel.gdshader")
		m.set_shader_parameter("col", col)
		m.set_shader_parameter("arrows", 1.0 if arrows else 0.0)
		_m[k] = m
	return _m[k]


static func is_sky(_s: float) -> bool:
	return true


static func gorge_at(_s: float) -> Array:
	return []


static func _in(r: Array, s: float, pad := 0.0) -> bool:
	return s >= float(r[0]) - pad and s <= float(r[1]) + pad


static func _p(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return d.center(s) + d.lateral(s, x) + Vector3(0, d.deck_h(s, x) + dy, 0)


static func _g(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return _p(d, s, clampf(x, -8.0, 8.0), dy)


static func hash1(a: float, b: float) -> float:
	return ValleyArt.hash1(a, b)


## البعد الأفقي عن أقرب طريق.
static func room(d: TrackData, p: Vector3) -> float:
	var key := "%d" % TrackData.layout
	if _for != key or _pts.is_empty():
		_for = key
		_pts.clear()
		var s := -56.0
		while s < TrackData.LENGTH + 20.0:
			var c := d.center(s)
			_pts.append(Vector2(c.x, c.z))
			s += 5.0
		for k in range(d.branches.size()):
			for i in range(0, int(d.branches[k].len), 5):
				var c2 := d.center(TrackData.br_s(k, i))
				_pts.append(Vector2(c2.x, c2.z))
	var q := Vector2(p.x, p.z)
	var best := 1e9
	for v in _pts:
		best = minf(best, v.distance_squared_to(q))
	return sqrt(best)


static func _air(s: float) -> bool:
	for w in CityTrack.WINGS:
		if s > float(w[0]) and s < float(w[1]) - 1.0:
			return true
	return false


## نصف عرض السطح المرسوم.
static func deck_w(d: TrackData, s: float) -> float:
	if s >= TrackData.BR or s < 0.0:
		return d.half_w(s)
	return lerpf(TrackData.HALF_W, CityTrack.TUBE_W + 0.4, d.curl(s) * CityTrack.TUBE_R)


# ------------------------------------------------------------------ الشريحة
static func build_chunk(tv: TrackView, node: Node3D, s0: float, s1: float, _ci: int) -> void:
	var d := tv.data
	_road(d, node, s0, s1)
	_edges(d, node, s0, s1)
	_panels(tv, node, s0, s1)
	_furniture(tv, node, s0, s1)
	_towers(tv, node, s0, s1)
	if s0 < TrackData.BR:
		_tube(tv, node, s0, s1)
	elif TrackData.br_of(s0) == 1:
		_metro(tv, node, s0, s1)


static func _road(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := ValleyArt._st()
	var sl := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var under := Color(0.075, 0.08, 0.17, 1.0)
	var side := Color(0.13, 0.14, 0.28, 1.0)
	var any := false
	var s := s0
	while s < s1 - 0.01:
		var sn := minf(s + (1.0 if absf(d.curve_at(maxf(s, 0.0))) > 0.02 or not d.common_off.is_empty() and s < TrackData.BR and (d.solid_at(s, 0.0) != d.solid_at(s + 2.0, 0.0)) else 2.0), s1)
		var sm := 0.5 * (s + sn)
		if _air(sm):
			s = sn
			continue
		var hw0 := deck_w(d, s)
		var hw1 := deck_w(d, sn)
		var tube := s >= 0.0 and s < TrackData.BR and d.curl(sm) > 0.004
		var roof := 0.0
		for r in ROOFS:
			if sm > float(r[0]) and sm < float(r[1]):
				roof = 1.0
		var kind := 2.0 if tube else roof
		var n := 14 if tube else 3
		for k in range(n):
			var a := float(k) / n
			var b := float(k + 1) / n
			if not tube and not _deck_solid(d, sm, TrackData.COLX[k] * hw0 / 6.0):
				continue
			any = true
			var v := []
			var uv := []
			var u2 := []
			var ec: Array = []      # خطا الحافة المضيئان يختفيان حيث يلتصق طريق آخر
			for q in [[s, a, hw0], [s, b, hw0], [sn, b, hw1], [sn, a, hw1]]:
				var x: float = lerpf(-q[2], q[2], q[1])
				v.append(d.center(q[0]) + d.lateral(q[0], x) + Vector3(0, d.deck_h(q[0], clampf(x, -5.9, 5.9)) + 0.02 + (0.0 if tube else d.sink(q[0], x)), 0))
				uv.append(Vector2(x, fposmod(q[0], TrackData.BR)))
				u2.append(Vector2(q[2], kind))
			for sd in [-1.0, 1.0]:
				ec.append(0.0 if d.side_room(sm, sd) < 0.35 else 1.0)
			ValleyArt._quad(st, v, uv, u2, Color(ec[0], ec[1], 1))
			var dn := Vector3(0, -0.9, 0)
			ValleyArt._quad(sl, [v[0] + dn, v[1] + dn, v[2] + dn, v[3] + dn], z, z, under)
			if k == 0 or (not tube and not _deck_solid(d, sm, TrackData.COLX[k - 1] * hw0 / 6.0)):
				ValleyArt._quad(sl, [v[0], v[3], v[3] + dn, v[0] + dn], z, z, side)
			if k == n - 1 or (not tube and not _deck_solid(d, sm, TrackData.COLX[k + 1] * hw0 / 6.0)):
				ValleyArt._quad(sl, [v[1], v[2], v[2] + dn, v[1] + dn], z, z, side)
			if not tube:      # واجهتا الفجوة
				if not _deck_solid(d, s - 0.4, TrackData.COLX[k] * hw0 / 6.0) or _air(s - 0.6):
					ValleyArt._quad(sl, [v[0], v[1], v[1] + dn, v[0] + dn], z, z, Color(1.0, 0.45, 0.16, 0.0))
				if not _deck_solid(d, sn + 0.4, TrackData.COLX[k] * hw0 / 6.0) or _air(sn + 0.6):
					ValleyArt._quad(sl, [v[3], v[2], v[2] + dn, v[3] + dn], z, z, Color(1.0, 0.45, 0.16, 0.0))
		s = sn
	if any:
		ValleyArt._commit(node, st, road_mat())
		ValleyArt._commit(node, sl, _slab_mat())


## الأسفلت الثابت (الجسور الضوئية ليست منه).
static func _deck_solid(d: TrackData, s: float, x: float) -> bool:
	if s < 0.0:
		return true
	var bit := 1 << TrackData.col_of(x)
	for p in d.pits:
		if s >= p.s0 and s < p.s1 and (int(p.mask) & bit) != 0:
			return false
	return true


static func _edges(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var c := []
	var m := []
	var s := ceilf(s0 / 4.0) * 4.0
	while s < s1 - 0.5:
		var sm := s + 2.0
		if not _air(sm) and not _air(s + 3.6) and not (s >= TrackData.BR and s + 4.0 > s1 + 0.2):
			for sd in [-1.0, 1.0]:
				var hw := deck_w(d, sm)
				if s >= 0.0 and d.side_room(sm, sd) < 0.6 or not _deck_solid(d, sm, sd * 4.0) or not _deck_solid(d, s + 0.3, sd * 4.0) or not _deck_solid(d, s + 3.7, sd * 4.0):
					continue
				var tb := s >= 0.0 and s < TrackData.BR and d.curl(sm) > 0.004
				var a := _p(d, s, sd * (deck_w(d, s) + 0.16)) if tb else d.center(s) + d.lateral(s, sd * (hw + 0.16)) + Vector3(0, d.deck_h(s, sd * 5.0), 0)
				var b := _p(d, s + 4.0, sd * (deck_w(d, s + 4.0) + 0.16)) if tb else d.center(s + 4.0) + d.lateral(s + 4.0, sd * (hw + 0.16)) + Vector3(0, d.deck_h(s + 4.0, sd * 5.0), 0)
				var ax: Vector3 = (b - a) * -float(sd)
				var up := d.frame_at(sm, sd * hw).basis.y if tb else Vector3.UP
				var zz: Vector3 = ax.normalized().cross(up).normalized()
				(c if sd < 0.0 else m).append(Transform3D(Basis(ax / 4.0, zz.cross(ax.normalized()).normalized(), zz), (a + b) * 0.5))
		s += 4.0
	ValleyKit.many("c_edge", c, node, "city", false, 130.0)
	ValleyKit.many("c_edge_m", m, node, "city", false, 130.0)


## الجسور الضوئية والمسرّعات الإيقاعية.
static func _panels(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	for p in d.pits:
		if not p.has("per") or p.s0 < s0 or p.s0 >= s1:
			continue
		var c := 0
		while (int(p.mask) >> c) != 1:
			c += 1
		var st := ValleyArt._st()
		var sz := Vector2(3.7, float(p.s1) - float(p.s0))
		var s: float = p.s0
		while s < float(p.s1) - 0.01:
			var sn := minf(s + 1.0, p.s1)
			var v := []
			var uv := []
			for q in [[s, -1.85], [s, 1.85], [sn, 1.85], [sn, -1.85]]:
				v.append(_p(d, q[0], TrackData.COLX[c] + q[1], 0.03))
				uv.append(Vector2(q[1] / 3.7 + 0.5, (float(q[0]) - float(p.s0)) / sz.y))
			ValleyArt._quad(st, v, uv, [sz, sz, sz, sz])
			s = sn
		var ph := int(round(float(p.ph) / CityTrack.BEAT)) % 3
		ValleyArt._commit(node, st, panel_mat("lb%d" % ph, Color(0.10, 0.80, 1.0), false), false, false)
	for p in d.pads:
		if not p.has("per") or p.s < s0 or p.s >= s1:
			continue
		var mi := MeshInstance3D.new()
		var qm := ArrayMesh.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1.6, 0, 1.7), Vector3(1.6, 0, 1.7), Vector3(1.6, 0, -1.7), Vector3(-1.6, 0, -1.7)])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		arr[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2(3.2, 3.4), Vector2(3.2, 3.4), Vector2(3.2, 3.4), Vector2(3.2, 3.4)])
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		qm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mi.mesh = qm
		mi.material_override = panel_mat("bp%d" % (int(round(float(p.ph) / (CityTrack.BEAT * 0.5))) % 3), Color(1.0, 0.72, 0.12), true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = tv._frame_xf(p.s, p.x, 0.07)
		node.add_child(mi)


# ------------------------------------------------------------------ أثاث الشارع
static func _furniture(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var lamps := []
	var glow := []
	var pool := []
	var pyl := []
	var palms := []
	var roofs := []
	var br := s0 >= TrackData.BR
	var s := ceilf(s0 / 16.0) * 16.0
	while s < s1:
		var sd := 1.0 if int(s / 16.0) % 2 == 0 else -1.0
		var tb := not br and s >= 0.0 and d.curl(s) > 0.0
		var mt := TrackData.br_of(s) == 1 and _in(CityTrack.METRO, fposmod(s, TrackData.BR), 3.0)
		if not _air(s) and not tb and not mt and d.side_room(maxf(s, 0.0), sd) > 3.0 and _deck_solid(d, s, sd * 4.0):
			var o := _p(d, s, sd * (deck_w(d, s) + 0.75), -0.3)
			var yaw := atan2(-d.forward(s).x, -d.forward(s).z) + (PI if sd > 0.0 else 0.0)
			lamps.append(Transform3D(Basis(Vector3.UP, yaw), o))
			var tip := o + Basis(Vector3.UP, yaw) * Vector3(1.4, 5.5, 0)
			glow.append(Transform3D(Basis.from_scale(Vector3.ONE * 3.6), tip))
			pool.append(Transform3D(d.frame(s).basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(8.0, 11.0, 1.0)), _p(d, s, sd * (deck_w(d, s) - 2.0), 0.09)))
		s += 16.0
	ValleyKit.many("c_lamp", lamps, node, "city", false, 130.0)
	s = ceilf(s0 / 28.0) * 28.0 + 6.0
	while s < s1:
		if not _air(s) and not _air(s + 4.0) and _deck_solid(d, s, 0.0) and not _over(d, s):
			var o2 := _p(d, s, 0.0, -0.9)
			var k := 0.74 if br else 1.0
			pyl.append(Transform3D(Basis(Vector3.UP, atan2(-d.forward(s).x, -d.forward(s).z)).scaled(Vector3(k, (o2.y - FLOOR_Y) / 30.0, k)), o2))
		s += 28.0
	ValleyKit.many("c_pylon", pyl, node, "city", false, 170.0)
	# لوحات أسهم المنعطفات وإعلانات
	s = ceilf(s0 / 10.0) * 10.0
	while s < s1:
		if s > 0.0 and not _air(s):
			var tn := d.curve_at(s)
			var tb2 := not br and d.curl(s) > 0.0
			var mt2 := TrackData.br_of(s) == 1 and _in(CityTrack.METRO, fposmod(s, TrackData.BR), 4.0)
			if mt2:
				pass
			elif absf(tn) > 0.017 and not tb2:
				var side := -signf(tn)
				if d.side_room(s, side) > 2.5:
					var bs := Basis(Vector3.UP, atan2(-d.forward(s).x, -d.forward(s).z) - side * 0.5).scaled(Vector3.ONE * 0.72)
					ValleyKit.node("c_board_a" if tn > 0.0 else "c_board_l", Transform3D(bs, _p(d, s, side * (deck_w(d, s) + 2.2), -1.5)), node, "city", false)
			elif int(s / 10.0) % 4 == 1 and not tb2 and absf(tn) < 0.004:
				var sd2 := -1.0 if int(s / 40.0) % 2 == 0 else 1.0
				if d.side_room(s, sd2) > 4.0:
					var bs2 := Basis(Vector3.UP, atan2(-d.forward(s).x, -d.forward(s).z) - sd2 * 0.7)
					ValleyKit.node(["c_board_b", "c_board_c"][int(s / 40.0) % 2], Transform3D(bs2, _p(d, s, sd2 * (deck_w(d, s) + 4.2), -0.8)), node, "city", false)
		s += 10.0
	# أسطح الأبراج: معدات وأشجار، والبرج نفسه تحت الطريق
	for r in ROOFS:
		if br:
			break
		s = ceilf(maxf(s0, float(r[0]) + 6.0) / 11.0) * 11.0
		while s < minf(s1, float(r[1]) - 6.0):
			var sd3 := 1.0 if int(s / 11.0) % 2 == 0 else -1.0
			if _deck_solid(d, s, sd3 * 4.0) and d.side_room(s, sd3) > 3.0:
				(roofs if int(s / 11.0) % 3 else palms).append(Transform3D(Basis(Vector3.UP, s), _p(d, s, sd3 * 8.6, 0.0)))
			s += 11.0
	ValleyKit.many("c_roof", roofs, node, "city", false, 120.0)
	s = ceilf(s0 / 22.0) * 22.0 + 9.0
	while s < s1:
		if s > 0.0 and not br and not _air(s) and d.curl(s) <= 0.0 and _deck_solid(d, s, 4.0):
			for sd4 in [-1.0, 1.0]:
				if d.side_room(s, sd4) > 3.0 and not _in(ROOFS[0], s, 4.0):
					palms.append(Transform3D(Basis(Vector3.UP, s * sd4).scaled(Vector3.ONE * 0.9), _p(d, s, sd4 * 7.7, -0.25)))
		s += 22.0
	ValleyKit.many("c_palm", palms, node, "city", false, 110.0)
	# رصيف ضيق يحمل الأشجار والمعدات
	var pads := []
	for l in [palms, roofs]:
		for xf in l:
			pads.append(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.0)), (xf as Transform3D).origin + Vector3(0, -0.35, 0)))
	var cy := CylinderMesh.new()
	cy.top_radius = 2.4
	cy.bottom_radius = 1.4
	cy.height = 0.7
	cy.radial_segments = 10
	cy.rings = 1
	tv._mmi(cy, pads, [], _plain(), node, false)
	var qd := QuadMesh.new()
	qd.size = Vector2.ONE
	tv._mmi(qd, glow, [], SnowArt._glow_mat("cg", Color(0.35, 0.85, 1.0, 0.55), true), node, false)
	tv._mmi(qd, pool, [], SnowArt._glow_mat("cp", Color(0.25, 0.60, 1.0, 0.32), false), node, false)


static func _plain() -> StandardMaterial3D:
	if not _m.has("pl"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.16, 0.17, 0.34)
		m.roughness = 1.0
		m.emission_enabled = true
		m.emission = Color(0.03, 0.04, 0.10)
		_m["pl"] = m
	return _m["pl"]


## هل يمر طريق آخر تحت هذه النقطة؟ (لا دعامة وسط طريق)
static func _over(d: TrackData, s: float) -> bool:
	var c := d.center(s)
	for k in range(d.branches.size()):
		for i in range(0, int(d.branches[k].len), 4):
			var q := TrackData.br_s(k, i)
			if absf(q - s) > 12.0:
				var p := d.center(q)
				if Vector2(p.x - c.x, p.z - c.z).length() < 11.0 and p.y < c.y + 1.0:
					return true
	return false


# ------------------------------------------------------------------ الأبراج
static func _towers(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var rng := RandomNumberGenerator.new()
	rng.seed = 5100 + int(s0) * 7
	var by := {}
	var near := []
	var rows := [[25.0, 33.0, 19.0], [48.0, 70.0, 30.0]] if tv.density > 0.5 else [[25.0, 33.0, 24.0]]
	for row in rows:
		for sd in [-1.0, 1.0]:
			var s: float = s0 + rng.randf() * float(row[2])
			while s < s1:
				var ax := rng.randf_range(row[0], row[1])
				var ss := clampf(s, 0.0, 99999.0)
				var c: Vector3 = d.center(s) + d.right_flat(ss) * (float(sd) * ax)
				var k: String = TOWERS[rng.randi() % TOWERS.size()]
				var scl := rng.randf_range(0.85, 1.25)
				var rm := room(d, c)
				var ok := rm > 11.0 + 9.0 * scl
				for q in near:
					if (q as Vector3).distance_to(Vector3(c.x, 0, c.z)) < 17.0 * scl:
						ok = false
				if ok:
					near.append(Vector3(c.x, 0, c.z))
					var top := d.center(s).y + rng.randf_range(4.0, 40.0) + (14.0 if row[0] > 40.0 else 0.0)
					var hh: float = {"c_tower_a": 53.0, "c_tower_b": 48.0, "c_tower_c": 58.0, "c_tower_d": 25.0, "c_cyl": 50.0}[k]
					if k == "c_tower_d":
						top = d.center(s).y + rng.randf_range(-14.0, 3.0)
					if not by.has(k):
						by[k] = []
					var yaw := snappedf(atan2(-d.forward(ss).x, -d.forward(ss).z), PI * 0.25)
					by[k].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(scl, (top - FLOOR_Y) / hh, scl)), Vector3(c.x, FLOOR_Y, c.z)))
				s += float(row[2]) * rng.randf_range(0.85, 1.3)
	for k in by:
		ValleyKit.many(k, by[k], node, "city_tower", false, 260.0)
	# برج الصحن: معلم في أماكن محددة
	for q in [[96.0, -46.0], [560.0, -52.0], [1090.0, -48.0], [1460.0, 50.0]]:
		if s0 < TrackData.BR and float(q[0]) >= s0 and float(q[0]) < s1:
			var c2 := d.center(q[0]) + d.right_flat(q[0]) * float(q[1])
			if room(d, c2) > 22.0:
				ValleyKit.node("c_saucer", Transform3D(Basis.from_scale(Vector3(1.0, 1.05, 1.0)), Vector3(c2.x, FLOOR_Y, c2.z)), node, "city", false)
	# مرور جوي
	if s0 >= TrackData.BR or s0 < 0.0:
		return
	var st := ValleyArt._st()
	var any := false
	for i in range(3):
		var sv := lerpf(s0, s1, (i + 0.5) / 3.0)
		var sd2 := -1.0 if rng.randf() < 0.5 else 1.0
		var c3 := d.center(sv) + d.right_flat(sv) * (sd2 * rng.randf_range(15.0, 21.0))
		var f := Vector3(d.forward(sv).x, 0, d.forward(sv).z).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
		var h := rng.randf_range(3.0, 16.0) if not _air(sv) else rng.randf_range(-6.0, 14.0)
		var a := c3 - f * 34.0 + Vector3(0, h, 0)
		var b := c3 + f * 34.0 + Vector3(0, h, 0)
		if room(d, a) < 13.0 or room(d, b) < 13.0:
			continue
		any = true
		var col: Color = [Color(1.0, 0.35, 0.40), Color(1.0, 0.85, 0.55), Color(0.35, 0.85, 1.0)][rng.randi() % 3]
		col.a = rng.randf()
		var up := Vector3(0, 0.5, 0)
		var sz := Vector2(68.0, 1.0)
		ValleyArt._quad(st, [a - up, b - up, b + up, a + up], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], [sz, sz, sz, sz], col)
	if any:
		if not _m.has("fl"):
			var fm := ShaderMaterial.new()
			fm.shader = load("res://shaders/city_flow.gdshader")
			_m["fl"] = fm
		ValleyArt._commit(node, st, _m["fl"], false, false)


# ------------------------------------------------------------------ نفق المترو
## قشرة مغلقة: جدران بلاط بشرائط ضوء، أضلاع معدنية، ومصابيح سقف.
static func _metro(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var a := maxf(s0, TrackData.br_s(1, CityTrack.METRO[0]))
	var b := minf(s1, TrackData.br_s(1, CityTrack.METRO[1]))
	if a >= b:
		return
	var st := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	# مقطع النفق: (x، y، لون، نيون؟)
	var prof := [[-5.0, -0.2], [-5.5, 0.5], [-5.6, 1.5], [-5.6, 1.8], [-5.4, 3.6], [-4.6, 5.3], [-3.0, 6.6], [-1.0, 7.2], [1.0, 7.2], [3.0, 6.6], [4.6, 5.3], [5.4, 3.6], [5.6, 1.8], [5.6, 1.5], [5.5, 0.5], [5.0, -0.2]]
	var s := a
	while s < b - 0.01:
		var sn := minf(s + 2.0, b)
		var q := int(fposmod(s, TrackData.BR) / 2.0)
		for k in range(prof.size() - 1):
			var c := Color(0.20, 0.20, 0.36) if (q + k) % 2 == 0 else Color(0.15, 0.15, 0.29)
			if k == 2:
				c = Color(0.10, 0.85, 1.0, 0.0)
			elif k == prof.size() - 4:
				c = Color(1.0, 0.24, 0.76, 0.0)
			elif k == 7:
				c = Color(1.0, 0.90, 0.66, 0.0) if q % 4 < 2 else Color(0.16, 0.17, 0.34)
			elif q % 8 == 0:
				c = Color(0.36, 0.38, 0.62)
			var v := []
			for e in [[s, k], [sn, k], [sn, k + 1], [s, k + 1]]:
				var pr: Array = prof[e[1]]
				v.append(d.center(e[0]) + d.right_flat(e[0]) * float(pr[0]) + Vector3(0, d.deck_h(e[0], 0.0) + float(pr[1]), 0))
			ValleyArt._quad(st, v, z, z, c)
		s = sn
	if not _m.has("mt"):
		_m["mt"] = _slab_mat().duplicate()
		(_m["mt"] as ShaderMaterial).set_shader_parameter("fade0", 0.2)
	ValleyArt._commit(node, st, _m["mt"], false)
	# بوابتا الدخول والخروج
	var fr := []
	for e in CityTrack.METRO:
		var es := TrackData.br_s(1, float(e))
		if es >= s0 and es < s1 + 0.1:
			var f := d.frame(es)
			f.origin += Vector3(0, 0.9, 0)
			f.basis = f.basis * Basis.from_scale(Vector3(0.66, 0.70, 1.0))
			fr.append(f)
	ValleyKit.many("c_halfring", fr, node, "city", false)


# ------------------------------------------------------------------ الأنبوب والطيران
static func _tube(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var hr := []
	var s := ceilf(s0 / 9.0) * 9.0
	while s < s1:
		if s > CityTrack.TUBE[0] + 5.0 and s < CityTrack.TUBE[1] - 5.0:
			var f := d.frame(s)
			var c := d.curl(s) * CityTrack.TUBE_R
			f.origin += f.basis.y * (CityTrack.TUBE_R * lerpf(0.35, 1.0, c) + d.deck_h(s, 0.0))
			f.basis = f.basis * Basis.from_scale(Vector3.ONE * lerpf(1.02, (CityTrack.TUBE_R + 0.62) / 9.5, c))
			hr.append(f)
		s += 9.0
	ValleyKit.many("c_halfring", hr, node, "city", false, 130.0)
	for i in range(d.rings.size()):
		var g: Dictionary = d.rings[i]
		if g.s < s0 or g.s >= s1:
			continue
		var r := Node3D.new()
		r.transform = tv._frame_xf(g.s, g.x, float(g.y))
		node.add_child(r)
		ValleyKit.node("c_ring", Transform3D.IDENTITY, r, "city", false)
		var gl := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 6.2
		gl.mesh = q
		gl.material_override = SnowArt._glow_mat("rg", Color(1.0, 0.66, 0.15, 0.30), true)
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(gl)
		tv.flood_nodes.append({"ring": r, "i": i, "t": -1.0})


# ------------------------------------------------------------------ العقبات
static func build_obstacles(tv: TrackView, s0: float, s1: float, node: Node3D) -> void:
	var d := tv.data
	for o in d.obstacles:
		var so: float = o.s
		if so < s0 or so >= s1:
			continue
		match o.type:
			"log", "vine":
				var ln: float = o.x1 - o.x0
				var n := maxi(1, int(round(ln / (4.0 if d.curl(so) <= 0.0 else 2.0))))
				for i in range(n):
					var f := tv._frame_xf(so, float(o.x0) + ln * (i + 0.5) / n, 0.0)
					f.basis = f.basis * Basis.from_scale(Vector3(ln / n / 4.0, 1.0, 1.0))
					var pc := ValleyKit.node("c_low" if o.type == "log" else "c_high", f, node, "city" if o.type == "log" else "city|near", o.type == "log")
					if o.type == "vine":
						pc.mesh = ValleyKit.beam("c_high", i == 0, i == n - 1)
			"crate":
				tv.crate_nodes[tv.crate_key(o)] = [ValleyKit.node("c_crate", tv._frame_xf(so, o.x, 0.0), node, "city")]
			"roller":
				var rn := Node3D.new()
				rn.transform = tv._frame_xf(so, o.cx, 0.0)
				node.add_child(rn)
				tv.roller_nodes.append({"node": rn, "o": o, "ball": ValleyKit.node("c_orb", Transform3D(Basis(), Vector3(0, 0.95, 0)), rn, "city")})
				ValleyKit.ground_shadow(rn, 1.0)
			"ball":      # سيارة طائرة قادمة
				var cn := Node3D.new()
				node.add_child(cn)
				ValleyKit.node("c_car_a" if o.x < 0.0 else "c_car_b", Transform3D.IDENTITY, cn, "city")
				_beam(cn, Vector3(0, 0.12, 3.6), Vector2(2.4, 6.0), Color(1.0, 0.92, 0.6, 0.5))
				tv.meteors.append({"car": cn, "o": o})
			"tram":
				var tn := Node3D.new()
				node.add_child(tn)
				ValleyKit.node("c_tram", Transform3D.IDENTITY, tn, "city")
				tv.meteors.append({"tram": tn, "o": o})
				var warn := []
				for sd in [-1.0, 1.0]:      # سكة الترام وضوء تحذير
					var gp := tv._frame_xf(so, sd * 5.2, 0.12)
					warn.append(Transform3D(gp.basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(5.0, 5.0, 1.0)), gp.origin))
				var st := ValleyArt._st()
				for e in [-0.62, 0.62]:
					for i in range(4):
						var xa := -6.0 + i * 3.0
						ValleyArt._quad(st, [_p(d, so + e - 0.08, xa, 0.07), _p(d, so + e - 0.08, xa + 3.0, 0.07), _p(d, so + e + 0.08, xa + 3.0, 0.07), _p(d, so + e + 0.08, xa, 0.07)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Color(1.0, 0.62, 0.15, 0.0))
				ValleyArt._commit(node, st, _slab_mat(), false)
				var wq := QuadMesh.new()
				wq.size = Vector2.ONE
				tv._mmi(wq, warn, [], SnowArt._glow_mat("tw", Color(1.0, 0.45, 0.15, 0.55), false), node, false)
				# جسر عرضي يأتي منه الترام
				for sd in [-1.0, 1.0]:
					var bp: Vector3 = d.center(so) + d.right_flat(so) * (sd * 15.2) + Vector3(0, d.deck_h(so, 0.0) - 0.45, 0)
					if room(d, bp + d.right_flat(so) * (sd * 3.0)) > 9.0:
						var bm := BoxMesh.new()
						bm.size = Vector3(17.8, 0.7, 2.8)
						var bi := MeshInstance3D.new()
						bi.mesh = bm
						bi.material_override = _plain()
						bi.transform = Transform3D(Basis(Vector3.UP, atan2(-d.forward(so).x, -d.forward(so).z)), bp)
						bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						node.add_child(bi)
			"drone":
				var dn := Node3D.new()
				dn.transform = tv._frame_xf(so, o.x, float(o.y0) - 0.05)
				node.add_child(dn)
				var dm := ValleyKit.node("c_drone", Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3.ZERO), dn, "city", false)
				tv.meteors.append({"drone": dm, "o": o})
			"holo":
				for i in range(4):
					ValleyKit.node("c_holo", tv._frame_xf(so, -6.0 + i * 4.0, float(o.y0) + 0.6), node, "city", false)
			"hammer":
				if o.px < 0.0:
					ValleyKit.node("c_gantry", tv._frame_xf(so, 0.0, 0.0), node, "city", false)
				var pv := Node3D.new()
				pv.transform = tv._frame_xf(so, o.px, o.pivot_y)
				node.add_child(pv)
				ValleyKit.node("c_swing", Transform3D(Basis(), Vector3(0, -float(o.len), 0)), pv, "city")
				tv.hammer_pivots.append({"node": pv, "o": o})
	for p in d.pads:
		if p.s >= s0 and p.s < s1 and not p.has("per"):
			var pf := tv._frame_xf(p.s, p.x, 0.0)
			pf.basis = pf.basis * Basis(Vector3.UP, PI)
			ValleyKit.node("pad", pf, node, "pad", false)
	for g in [26.0, TrackData.FINISH_S]:
		if s0 < TrackData.BR and g >= s0 and g < s1:
			ValleyKit.node("c_gate", tv._frame_xf(g, 0.0, 0.0), node, "city", false)


static func _beam(parent: Node3D, at: Vector3, size: Vector2, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = SnowArt._glow_mat("bm", col, false)
	mi.rotation.x = -PI * 0.5
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


# ------------------------------------------------------------------ كل إطار
static func tick(tv: TrackView, t: float) -> void:
	var d := tv.data
	for k in range(3):
		var p := {"per": CityTrack.BEAT * 3.0, "on": CityTrack.BEAT * 2.0, "ph": CityTrack.BEAT * k}
		var lf := CityTrack.left(p, t)
		var m := panel_mat("lb%d" % k, Color(0.10, 0.80, 1.0), false)
		m.set_shader_parameter("on", 1.0 if lf > 0.0 else 0.0)
		m.set_shader_parameter("warn", 1.0 if lf > 0.0 and lf < 0.75 else 0.0)
		var p2 := {"per": CityTrack.BEAT * 1.5, "on": CityTrack.BEAT * 0.75, "ph": CityTrack.BEAT * 0.5 * k}
		panel_mat("bp%d" % k, Color(1.0, 0.72, 0.12), true).set_shader_parameter("on", 1.0 if CityTrack.lit(p2, t) else 0.10)
	for q in tv.meteors:
		if not q.has("n"):
			q["n"] = (q.values()[0] as Node).get_parent()
		if not (q.n as Node3D).is_visible_in_tree():      # البعيد المخفي لا يُحسب
			continue
		if q.has("car"):
			var cn: Node3D = q.car
			var cs := TrackData.ball_s(q.o, t)
			cn.transform = tv._frame_xf(cs, q.o.x, 0.18 + 0.08 * sin(t * 5.0 + cs))
			cn.scale = Vector3.ONE * clampf(minf(cs - float(q.o.a), float(q.o.b) - cs) / 4.0, 0.05, 1.0)
		elif q.has("tram"):
			var tx := CityTrack.tram_x(q.o, t)
			var tn: Node3D = q.tram
			var xf := tv._frame_xf(q.o.s, clampf(tx, -5.9, 5.9), 0.05)
			xf.origin += d.right_flat(q.o.s) * (tx - clampf(tx, -5.9, 5.9))
			tn.transform = xf
			tn.scale = Vector3.ONE * clampf((23.0 - absf(tx)) / 2.0, 0.02, 1.0)
		elif q.has("drone"):
			var dm: Node3D = q.drone
			dm.position.y = sin(t * 2.6 + float(q.o.s)) * 0.12
			dm.rotation.y = sin(t * 1.1 + float(q.o.s)) * 0.35
	for q in tv.flood_nodes:
		var r: Node3D = q.ring
		if float(q.t) >= 0.0:
			q.t = float(q.t) + 1.8 * tv.tick_dt
			r.scale = Vector3.ONE * maxf(1.0 + float(q.t) * 1.6, 0.01)
			r.visible = float(q.t) < 0.5
		else:
			r.rotation.z += 0.0
			r.scale = Vector3.ONE * (1.0 + 0.04 * sin(t * 4.0 + float(q.i)))


static func ring_hit(tv: TrackView, i: int) -> void:
	for q in tv.flood_nodes:
		if int(q.i) == i:
			q.t = 0.0


# ------------------------------------------------------------------ البعيد
static func build_far(tv: TrackView) -> void:
	var far := Node3D.new()
	far.name = "Far"
	tv.add_child(far)
	tv.far_nodes = far
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	var pl := MeshInstance3D.new()
	pl.mesh = pm
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/city_floor.gdshader")
	pl.material_override = gm
	pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pl.extra_cull_margin = 4096.0
	far.add_child(pl)
	tv.art_plane = pl


static func follow(tv: TrackView, s: float) -> void:
	if tv.art_plane:
		var c := tv.data.center(s)
		tv.art_plane.position = Vector3(c.x, FLOOR_Y, c.z)
