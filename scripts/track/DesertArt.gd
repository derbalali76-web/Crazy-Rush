class_name DesertArt
extends RefCounted
## رسم حلبة «الصحراء» (layout 8) من صورتها في شاشة المسارات: أقواس حجر رملي، قناة معلقة، شلالات، نخيل، رايات حمراء، وبوابات خضراء.
## كل قطعة من المسار مكان مستقل: وادٍ، كثبان، معبد، واحة، داخل هرم، قناة عالية، ساحة.

const CAVE := [-900.0, -899.0]
const FLOOR := -14.0                  # أرض الوادي تحت القنوات المعلقة (نسبةً إلى الصفر)

static var _m := {}


## نوع المكان: canyon, dune, temple, oasis, inside, sky, arena, storm, river
static func sec(s: float) -> String:
	if s >= TrackData.BR:
		return ["sky", "inside", "storm", "river"][TrackData.br_of(s)]
	if s < 206.0:
		return "canyon"
	if s < 488.0:
		return "dune"
	if s < 600.0:
		return "temple"
	if s < 880.0:
		return "oasis"
	if s < 1090.0:
		return "inside"
	if s < 1310.0:
		return "sky"
	if s < 1480.0:
		return "dune"
	return "arena"


static func is_sky(s: float) -> bool:
	return sec(s) == "sky"


static func gorge_at(_s: float) -> Array:
	return []


static func gorge_ref(_d: TrackData, _g2: Array) -> float:
	return FLOOR


static func _in(r: Array, s: float, pad := 0.0) -> bool:
	return s >= float(r[0]) - pad and s <= float(r[1]) + pad


static func _p(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return ValleyArt._p(d, s, x, dy)


static func vn(a: float, b: float) -> float:
	return ValleyArt.vn(a, b)


static func hash1(a: float, b: float) -> float:
	return ValleyArt.hash1(a, b)


static func ground_mat() -> ShaderMaterial:
	if not _m.has("g"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/desert_ground.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		_m["g"] = m
	return _m["g"]


static func _rock_mat() -> Material:
	if not _m.has("r"):
		var m: ShaderMaterial = ValleyKit.mat("sand").duplicate()
		var sh := Shader.new()
		sh.code = (m.shader as Shader).code.replace("cull_back", "cull_disabled")
		m.shader = sh
		_m["r"] = m
	return _m["r"]


static func portal_mat() -> ShaderMaterial:
	if not _m.has("p"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/portal.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		_m["p"] = m
	return _m["p"]


## ارتفاع الأرض المطلق كما يراه مقطع واحد.
static func ground_y(d: TrackData, s: float, sd: float, ax: float) -> float:
	var k := sec(s)
	var o := ax - d.half_w(s)
	var wob := vn(s * 0.045 + sd * 9.0, ax * 0.07) - 0.42
	var far := smoothstep(44.0, 76.0, ax)
	if k == "sky":
		return FLOOR + wob * 2.0 + smoothstep(20.0, 40.0, ax) * (15.0 + 12.0 * wob) + far * 14.0
	var road := d.center(s).y + d.right(s).y * sd * minf(ax, TrackData.EDGE) + d.deck_h(maxf(s, 0.0), 0.0)
	if k == "inside":
		return road - 7.0
	if o <= 0.0:
		return road
	match k:
		"dune":
			return road + smoothstep(1.5, 8.0, o) * (0.5 + 1.0 * wob) + smoothstep(8.0, 34.0, o) * (3.0 + 11.0 * wob) + far * 8.0
		"oasis", "river":      # ماء على الجانبين ثم ضفاف ترتفع إلى جروف
			return lerpf(road - 3.4 * smoothstep(1.6, 5.0, o), road + 1.4 + 3.0 * wob, smoothstep(11.0, 17.0, o)) + smoothstep(18.0, 36.0, o) * (9.0 + 9.0 * wob) + far * 8.0
		"temple", "arena":
			return road + smoothstep(9.0, 30.0, o) * (3.0 + 5.0 * wob) + far * 10.0
	return road + smoothstep(1.5, 8.0, o) * (0.8 + 1.2 * wob) + smoothstep(8.0, 26.0, o) * (10.0 + 9.0 * wob) + far * 10.0


static func _g(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	var ax := absf(x)
	var p := _p(d, s, x)
	if s < -56.0:
		return p
	var t := ValleyTerrain.sample(p)
	var hw := d.half_w(s)
	if ax < hw + 6.0 and not is_sky(s):
		t = lerpf(ground_y(d, s, signf(x), ax), t, smoothstep(hw + 3.0, hw + 6.0, ax))
	p.y = t + dy
	return p


# ------------------------------------------------------------------ الشريحة
static func build_chunk(tv: TrackView, node: Node3D, s0: float, s1: float, _ci: int) -> void:
	var d := tv.data
	ValleyTerrain.load_map()
	_ground(d, node, s0, s1)
	_decks(d, node, s0, s1)
	_water(tv, node, s0, s1)
	_inside(tv, node, s0, s1)
	_edges(d, node, s0, s1)
	_scatter(tv, node, s0, s1)
	_landmarks(tv, node, s0, s1)


static func _slab(k: String) -> bool:
	return k in ["temple", "inside", "sky", "arena"]


static func _ground(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := ValleyArt._st()
	var hw := d.half_w(s0)
	var kx := 6.0 / hw
	var s := s0
	while s < s1 - 0.03:
		var sn := minf(s + 2.0, s1)
		var sm := 0.5 * (s + sn)
		var k := sec(maxf(sm, 0.0))
		var ins := 0.55 if k == "inside" else 0.0
		var c0 := Color(1.0 if _slab(k) or sm < 22.0 and sm > -60.0 else 0.0, 1, 1)
		for col in range(3):
			var cx: float = TrackData.COLX[col]
			if not d.solid_at(sm, cx):
				continue
			var v := []
			var uv := []
			var u2 := []
			var qa := maxf(-2.0, -hw - cx)
			var qb := minf(2.0, hw - cx)
			for q in [[s, qa], [s, qb], [sn, qb], [sn, qa]]:
				v.append(_p(d, q[0], cx + q[1], 0.02 + d.sink(q[0], cx + q[1])))
				uv.append(Vector2(cx + q[1], fposmod(q[0], TrackData.BR)))
				u2.append(Vector2(d.edge_u(q[0], cx + q[1], kx), ins))
			ValleyArt._quad(st, v, uv, u2, c0)
		if k != "sky":
			for sd in [-1.0, 1.0]:
				var xs := [hw, hw + 1.2, hw + 3.4, hw + 6.6]
				for i in range(3):
					if k == "inside" and i > 1:
						break
					var v2 := []
					var u3 := []
					var uvs := []
					for q in [[s, xs[i]], [s, xs[i + 1]], [sn, xs[i + 1]], [sn, xs[i]]]:
						if k == "inside" or q[1] < hw + 0.01:
							v2.append(_p(d, q[0], sd * q[1], 0.02))
						else:
							v2.append(_g(d, q[0], sd * q[1], -0.7 if q[1] > hw + 6.5 else 0.0))
						uvs.append(Vector2(sd * q[1], fposmod(q[0], TrackData.BR)))
						u3.append(Vector2(q[1] + 6.0 - hw if k != "inside" else 4.0, ins))
					ValleyArt._quad(st, v2 if sd < 0.0 else [v2[1], v2[0], v2[3], v2[2]], uvs if sd < 0.0 else [uvs[1], uvs[0], uvs[3], uvs[2]], u3 if sd < 0.0 else [u3[1], u3[0], u3[3], u3[2]], c0)
		s = sn
	ValleyArt._commit(node, st, ground_mat())


## جوانب الحفر، وسماكة القنوات المعلقة وعقودها.
static func _decks(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var light := Color(0.72, 0.50, 0.26)
	var dark := Color(0.34, 0.19, 0.10)
	var s := s0
	while s < s1 - 0.03:
		var sn := minf(s + 2.0, s1)
		var sm := 0.5 * (s + sn)
		var hw := d.half_w(sm)
		var sky := sec(maxf(sm, 0.0)) == "sky"
		var dp := 1.3 if sky else 5.0
		var dn := Vector3(0, -dp, 0)
		for c in range(3):
			if not d.solid_at(sm, TrackData.COLX[c]):
				continue
			var xa := maxf(TrackData.COLX[c] - 2.0, -hw) - (0.5 if c == 0 and sky else 0.0)
			var xb := minf(TrackData.COLX[c] + 2.0, hw) + (0.5 if c == 2 and sky else 0.0)
			var A := _p(d, s, xa, 0.02)
			var B := _p(d, s, xb, 0.02)
			var C := _p(d, sn, xb, 0.02)
			var D := _p(d, sn, xa, 0.02)
			if sky:
				ValleyArt._quad(st, [A + dn, B + dn, C + dn, D + dn], z, z, dark)
				if c == 0:
					ValleyArt._quad(st, [A, D, D + dn, A + dn], z, z, light)
					ValleyArt._quad(st, [_p(d, s, -hw, 0.02), _p(d, sn, -hw, 0.02), D, A], z, z, light)
				if c == 2:
					ValleyArt._quad(st, [B, C, C + dn, B + dn], z, z, light)
					ValleyArt._quad(st, [_p(d, s, hw, 0.02), _p(d, sn, hw, 0.02), C, B], z, z, light)
			if s > 0.0:
				if not d.solid_at(s - 0.4, TrackData.COLX[c]):
					ValleyArt._quad(st, [A, B, B + dn, A + dn], z, z, light if sky else Color(0.62, 0.40, 0.20))
				if sn < s1 - 0.1 and not d.solid_at(sn + 0.4, TrackData.COLX[c]):
					ValleyArt._quad(st, [D, C, C + dn, D + dn], z, z, light if sky else Color(0.62, 0.40, 0.20))
				if c > 0 and not d.solid_at(sm, TrackData.COLX[c - 1]):
					ValleyArt._quad(st, [A, D, D + dn, A + dn], z, z, Color(0.55, 0.35, 0.18))
				if c < 2 and not d.solid_at(sm, TrackData.COLX[c + 1]):
					ValleyArt._quad(st, [B, C, C + dn, B + dn], z, z, Color(0.55, 0.35, 0.18))
		s = sn
	# قاع الحفر الأرضية
	for p in d.pits:
		if p.s0 < s0 or p.s0 >= s1 or sec(p.s0) in ["sky", "oasis", "river"]:
			continue
		for c in range(3):
			if (int(p.mask) & (1 << c)) != 0:
				var hw2 := d.half_w(p.s0)
				var xa := maxf(TrackData.COLX[c] - 2.0, -hw2)
				var xb := minf(TrackData.COLX[c] + 2.0, hw2)
				ValleyArt._quad(st, [_p(d, p.s0 - 1.0, xa, -4.6), _p(d, p.s0 - 1.0, xb, -4.6), _p(d, p.s1 + 1.0, xb, -4.6), _p(d, p.s1 + 1.0, xa, -4.6)], z, z, dark)
	ValleyArt._commit(node, st, _rock_mat())
	var aq := []
	s = ceilf(s0 / 12.0) * 12.0 + 6.0
	while s < s1:
		if sec(s) == "sky" and d.solid_at(s, 0.0) and d.solid_at(s - 5.0, 0.0) and d.solid_at(s + 5.0, 0.0):
			var o := _p(d, s, 0.0, -0.9)
			var kx := d.half_w(s) / 6.0
			aq.append(Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, s)).scaled(Vector3(kx, clampf((o.y - FLOOR + 3.0) / 31.0, 0.5, 1.6), 1.02)), o))
		s += 12.0
	ValleyKit.many("d_aq", aq, node, "sand", false, 170.0)


static func _water(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var k := sec(maxf(0.5 * (s0 + s1), 0.0))
	if k in ["oasis", "river"]:
		var st := ValleyArt._st()
		var s := s0
		while s < s1 - 0.03:
			var sn := minf(s + 4.0, s1)
			var ed := d.half_w(s)
			for q in [[-ed - 17.0, -ed], [-ed, ed], [ed, ed + 17.0]]:
				var v := []
				var uv := []
				var u2 := []
				for e in [[s, q[0]], [s, q[1]], [sn, q[1]], [sn, q[0]]]:
					var p: Vector3 = d.center(e[0]) + d.right_flat(e[0]) * float(e[1])
					p.y = d.center(e[0]).y - 1.35
					v.append(p)
					uv.append(Vector2(p.x, p.z))
					u2.append(Vector2(0.62 if absf(absf(e[1]) - ed) < 0.1 else 0.0, 0.0))
				ValleyArt._quad(st, v, uv, u2)
			s = sn
		ValleyArt._commit(node, st, ValleyArt.water_mat(), false, false)
	# شلالات من الجروف
	for f in [[632.0, -1.0], [690.0, 1.0], [752.0, -1.0], [812.0, 1.0], [858.0, -1.0], [1112.0, 1.0], [1186.0, -1.0], [1250.0, 1.0], [10064.0, -1.0], [10150.0, 1.0], [10226.0, -1.0], [40050.0, 1.0], [40110.0, -1.0]]:
		if f[0] < s0 or f[0] >= s1:
			continue
		var sky := is_sky(f[0])
		var ax := d.half_w(f[0]) + (25.0 if sky else 20.0)
		var c := d.center(f[0]) + d.right_flat(f[0]) * (float(f[1]) * ax)
		var base := FLOOR if sky else d.center(f[0]).y - 1.3
		c.y = base
		var h := 26.0 if sky else 13.0
		var yaw := ValleyArt._face(d, f[0], f[1])
		var cl := []
		for q in [-6.6, 6.6]:
			cl.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.0, h / 11.0, 1.0)), c + Basis(Vector3.UP, yaw) * Vector3(q, -1.0, -1.6)))
		cl.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.1, h / 14.6, 1.0)), c + Basis(Vector3.UP, yaw) * Vector3(0, -1.0, -3.6)))
		ValleyKit.many("d_cliff_a", cl.slice(0, 2), node, "sand", true)
		ValleyKit.many("d_cliff_b", cl.slice(2), node, "sand", true)
		ValleyArt.fall(tv, node, c, yaw, 6.4, h * 0.94, 1.8)


# ------------------------------------------------------------------ داخل الهرم والسرداب
static func _inside(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	if sec(maxf(0.5 * (s0 + s1), 0.0)) != "inside":
		return
	var hw := d.half_w(s0) + 1.5
	var walls := []
	var s := s0
	var st := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	while s < s1 - 0.03:
		var sn := minf(s + 2.0, s1)
		var a := [_p(d, s, -hw - 0.6, 8.3), _p(d, s, 0.0, 9.3), _p(d, s, hw + 0.6, 8.3)]
		var b := [_p(d, sn, -hw - 0.6, 8.3), _p(d, sn, 0.0, 9.3), _p(d, sn, hw + 0.6, 8.3)]
		var c := Color(0.42, 0.27, 0.16) if int(s / 2.0) % 3 else Color(0.62, 0.42, 0.25)
		for i in range(2):
			ValleyArt._quad(st, [a[i], a[i + 1], b[i + 1], b[i]], z, z, c)
		for sd in [-1.0, 1.0]:      # جدار متصل خلف الألواح يسد فراغات المنعطفات
			var e: float = sd * (hw + 0.45)
			ValleyArt._quad(st, [_p(d, s, e, -0.4), _p(d, sn, e, -0.4), _p(d, sn, e, 8.6), _p(d, s, e, 8.6)], z, z, Color(0.40, 0.25, 0.14))
		s = sn
	ValleyArt._commit(node, st, _in_mat(), false)
	s = s0 + 3.0
	while s < s1 + 2.9:
		var sm := minf(s, s1 - 0.1)
		for sd in [-1.0, 1.0]:
			var cv: float = 1.0 - d.curve_at(sm) * sd * hw      # أقصر داخل المنعطف وأطول خارجه
			walls.append(Transform3D(Basis(Vector3.UP, ValleyArt._face(d, sm, sd)).scaled(Vector3(maxf(cv, 0.4) * 1.03, 1.0, 1.0)), _p(d, sm, sd * hw, -0.1)))
		s += 6.0
	ValleyKit.many("d_wall", walls, node, "sand_in", false, 110.0)
	var tor := []
	var gl := []
	var pool := []
	s = s0 + 6.0
	while s < s1 - 1.0:
		for sd in [-1.0, 1.0]:
			var p := _p(d, s, sd * (hw - 0.9))
			tor.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.72), p))
			gl.append(Transform3D(Basis.from_scale(Vector3.ONE * 5.2), p + Vector3(0, 2.4, 0)))
			pool.append(Transform3D(d.frame(s).basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(7.0, 8.0, 1.0)), _p(d, s, sd * (hw - 3.4), 0.11)))
		s += 12.0
	ValleyKit.many("v_torch", tor, node, "volc", false, 110.0)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	tv._mmi(q, gl, [], SnowArt._glow_mat("vt", Color(1.0, 0.52, 0.16, 0.62), true), node, false)
	tv._mmi(q, pool, [], SnowArt._glow_mat("dp", Color(1.0, 0.55, 0.18, 0.36), false), node, false)


static func _in_mat() -> Material:
	if not _m.has("in"):
		var m: ShaderMaterial = _rock_mat().duplicate()
		m.set_shader_parameter("emit", 0.34)
		_m["in"] = m
	return _m["in"]


# ------------------------------------------------------------------ الحواف
static func _edges(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var stone := []
	var wood := []
	var s := ceilf(s0 / 4.0) * 4.0
	while s < s1 - 3.9:
		var sm := s + 2.0
		var k := sec(maxf(sm, 0.0))
		if k != "inside":
			for sd in [-1.0, 1.0]:
				if not d.solid_at(sm, sd * 4.0) or not d.solid_at(s + 0.4, sd * 4.0) or not d.solid_at(s + 3.6, sd * 4.0):
					continue
				var cv := d.curve_at(maxf(sm, 0.0))
				var xf := SnowArt._edge_xf(d, maxf(s, 0.0), sd, 0.42) if s >= 0.0 else Transform3D()
				if s < 0.0:
					continue
				if k in ["sky", "temple", "arena"]:
					stone.append(xf)
				elif k in ["oasis", "river"] or absf(cv) > 0.012 and signf(cv) != sd:
					wood.append(xf)
		s += 4.0
	ValleyKit.many("d_parapet", stone, node, "sand", true, 120.0)
	ValleyKit.many("d_fence", wood, node, "sand", false, 110.0)


# ------------------------------------------------------------------ توزيع الصخور والنبات
static func _add(b: Dictionary, k: String, xf: Transform3D, room := 7.6) -> void:
	if ValleyTerrain.sample(xf.origin, 1) < room:
		return
	if not b.has(k):
		b[k] = []
	b[k].append(xf)


static func _scatter(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	if s0 < 0.0:
		return
	var k := sec(0.5 * (s0 + s1))
	if k == "inside":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 8800 + int(s0) * 13
	var dn := clampf(tv.density, 0.4, 1.0)
	var b := {}
	var side := func(s: float, sd: float, ax: float, scl: float, sink := 0.2) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(scl, scl * rng.randf_range(0.92, 1.1), scl)), _g(d, s, sd * ax, -sink))
	for sd in [-1.0, 1.0]:
		var s := s0 + rng.randf() * 3.0
		while s < s1:      # قرب الطريق
			var kk := sec(s)
			var hw := d.half_w(s)
			if kk not in ["sky", "oasis", "river"]:
				var r := rng.randf()
				if r < 0.42:
					_add(b, "d_rock_c", side.call(s, sd, hw + rng.randf_range(2.6, 5.4), rng.randf_range(0.6, 1.1)), hw + 1.9)
				elif r < 0.66:
					_add(b, "d_aloe", side.call(s, sd, hw + rng.randf_range(2.4, 5.0), rng.randf_range(0.8, 1.3), 0.05), hw + 1.9)
				elif r < 0.80 and kk != "arena":
					_add(b, "d_cactus", side.call(s, sd, hw + rng.randf_range(4.0, 7.5), rng.randf_range(0.8, 1.2), 0.1), hw + 2.8)
				elif r < 0.90:
					_add(b, "d_pots", side.call(s, sd, hw + rng.randf_range(3.0, 4.5), rng.randf_range(0.8, 1.1), 0.05), hw + 2.4)
			s += rng.randf_range(4.0, 7.5) / dn
		s = s0 + rng.randf() * 5.0
		while s < s1:      # أبعد
			var kk2 := sec(s)
			var ax := rng.randf_range(13.0, 24.0) if kk2 not in ["oasis", "river"] else d.half_w(s) + rng.randf_range(13.5, 19.0)
			var pick := rng.randf()
			if kk2 in ["oasis", "river", "arena"]:
				_add(b, "d_palm_a" if pick < 0.45 else "d_palm_b" if pick < 0.80 else "d_rock_a", side.call(s, sd, ax, rng.randf_range(0.9, 1.25), 0.3), 11.0)
			elif kk2 != "sky":
				_add(b, "d_palm_a" if pick < 0.22 else "d_cactus" if pick < 0.45 else "d_rock_a" if pick < 0.75 else "d_rock_b", side.call(s, sd, ax, rng.randf_range(0.9, 1.5), 0.4), 11.0)
			s += (rng.randf_range(6.0, 11.0) if kk2 in ["oasis", "river"] else rng.randf_range(8.0, 15.0)) / dn
		# الوادي السحيق تحت القنوات: تلال صخرية وواحات نخيل وأطلال
		s = s0 + rng.randf() * 6.0
		while s < s1:
			if sec(s) == "sky":
				var ax3 := rng.randf_range(13.0, 62.0)
				var p3 := _g(d, s, sd * ax3, -0.6)
				if ValleyTerrain.sample(p3, 1) > 12.0:
					var u := rng.randf()
					var kn := "d_cliff_a" if u < 0.20 else "d_cliff_c" if u < 0.40 else "d_rock_b" if u < 0.58 else "d_palm_a" if u < 0.74 else "d_palm_b" if u < 0.84 else "d_colb" if u < 0.90 else "d_col" if u < 0.95 else "d_arch"
					var sc3 := rng.randf_range(1.3, 2.3) if u < 0.58 else rng.randf_range(1.2, 1.7)
					if not b.has(kn):
						b[kn] = []
					b[kn].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc3, sc3 * (rng.randf_range(0.6, 1.2) if u < 0.4 else 1.0), sc3)), p3))
			s += rng.randf_range(3.5, 7.0) / dn
		# جروف
		s = ceilf(s0 / 7.6) * 7.6
		while s < s1:
			var kk3 := sec(s)
			var h := hash1(s, sd)
			var near: float = {"canyon": 11.5, "storm": 9.5, "temple": 17.0, "oasis": 24.0, "river": 22.0, "arena": 26.0, "dune": 0.0, "sky": 0.0}[kk3]
			if near > 0.0 and h > (0.18 if kk3 in ["canyon", "storm"] else 0.36):
				var x := d.half_w(s) + near - 6.0 + h * 2.2 + (6.0 if kk3 in ["oasis", "river", "arena", "temple"] else 0.0)
				var p := _g(d, s, sd * x, -1.6)
				if ValleyTerrain.sample(p, 1) > x - 2.4:
					var kd: String = ["d_cliff_a", "d_cliff_c", "d_cliff_b", "d_cliff_a"][int(h * 37.0) % 4]
					if not b.has(kd):
						b[kd] = []
					b[kd].append(Transform3D(Basis(Vector3.UP, ValleyArt._face(d, s, sd) + (h - 0.5) * 0.3).scaled(Vector3(1.0, 0.72 + 0.40 * h, 1.0)), p))
			s += 7.6
	for n in b.keys():
		var small: bool = n in ["d_rock_c", "d_aloe", "d_pots"]
		ValleyKit.many(n, b[n], node, "sand" if n.begins_with("d_cliff") or n == "d_pots" else "sand_leaf", not small and not n.begins_with("d_cliff"), 75.0 if small else 135.0)


# ------------------------------------------------------------------ معالم
static func _landmarks(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	if s0 < 0.0:
		return
	var inr := func(v: float) -> bool: return v >= s0 and v < s1
	var one := func(n: String, s: float, x: float, yaw: float, scl := 1.0, dy := 0.0, on_road := false) -> void:
		ValleyKit.node(n, Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, s) + yaw).scaled(Vector3.ONE * scl), _p(d, s, x, dy) if on_road else _g(d, s, x, dy)), node, "sand")
	for v in [44.0, 92.0, 140.0, 184.0, 610.0, 700.0, 790.0, 1498.0]:
		if inr.call(v):
			one.call("d_arch", v, 0.0, 0.0, 1.0, -0.3 if v < 600.0 or v > 1000.0 else -2.4, true)
	for v in [1106.0, 1150.0, 1212.0, 1296.0, 10030.0, 10090.0, 10186.0, 10256.0]:      # أقواس فوق القناة
		if inr.call(v):
			var xf := Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, v)).scaled(Vector3(0.92 if v < 9000.0 else 0.70, 0.9, 0.7)), _p(d, v, 0.0, -0.4))
			ValleyKit.node("d_arch", xf, node, "sand")
	var ban := []
	var col := {"d_col": [], "d_colb": []}
	var s := ceilf(s0 / 13.0) * 13.0
	while s < s1:
		var k := sec(s)
		for sd in [-1.0, 1.0]:
			if k in ["temple", "arena"]:
				if d.solid_at(s, sd * 4.0):
					(col["d_col" if hash1(s, sd) > 0.3 else "d_colb"] as Array).append(Transform3D(Basis(Vector3.UP, s), _g(d, s, sd * 8.6, -0.1)))
			elif int(s / 13.0) % 3 == 0 and k in ["canyon", "dune", "storm"]:
				ban.append(Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, s) + (0.0 if sd < 0.0 else PI)), _g(d, s, sd * (d.half_w(s) + 1.9))))
		s += 13.0
	ValleyKit.many("d_banner", ban, node, "sand_leaf", true, 130.0)
	for n in col:
		ValleyKit.many(n, col[n], node, "sand", true, 130.0)
	for t in [[212.0, 1.0], [214.0, -1.0], [470.0, 1.0], [1322.0, -1.0], [1464.0, 1.0], [1540.0, -1.0], [1556.0, 1.0]]:
		if inr.call(t[0]):
			one.call("d_tent", t[0], float(t[1]) * 12.5, 0.4)
	# لافتات المنعطفات
	s = ceilf(s0 / 9.0) * 9.0
	while s < s1:
		var tn := d.curve_at(s)
		if absf(tn) > 0.014 and sec(s) not in ["inside", "sky"]:
			var side := -signf(tn)
			var o := _p(d, s, side * (d.half_w(s) + 1.7)) if sec(s) in ["oasis", "river"] else _g(d, s, side * (d.half_w(s) + 1.9))
			ValleyKit.node("arrow_r" if tn > 0.0 else "arrow_l", Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, s) - side * 0.35), o), node, "clean")
		s += 9.0
	# البوابات: عند كل انتقال دخولًا وخروجًا
	for w in d.warps:
		if inr.call(float(w) - 0.6):
			var tri := false
			for b in d.branches:
				if is_equal_approx(float(b.s0), float(w)):
					tri = true
			if tri:
				for x in [-4.0, 0.0, 4.0]:
					var nm: String = DesertTrack.MAIN_NAMES.get(int(w), "")
					var gold := false
					for k2 in range(d.branches.size()):
						if is_equal_approx(float(d.branches[k2].s0), float(w)) and float(d.branches[k2].x0) == x:
							nm = DesertTrack.NAMES[k2]
							gold = TrackData.gold == k2
					_portal(d, node, float(w) - 0.6, x, 1.0, nm, gold)
			else:
				_portal(d, node, float(w) - 0.6, 0.0, 2.05, "", false)
		if inr.call(float(w) + 0.4):
			_portal(d, node, float(w) + 0.4, 0.0, 2.05, "", false)
	for k3 in range(d.branches.size()):
		var a := TrackData.br_s(k3, 0.4)
		var e := TrackData.br_s(k3, float(d.branches[k3].len) - 0.8)
		if inr.call(a):
			_portal(d, node, a, 0.0, 1.7, "", false)
		if inr.call(e):
			_portal(d, node, e, 0.0, 1.7, "", false)


static func _portal(d: TrackData, node: Node3D, s: float, x: float, scl: float, nm: String, gold: bool) -> void:
	var xf := Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, s)).scaled(Vector3(scl, minf(scl, 1.55), 1.0)), _p(d, s, x, 0.0))
	ValleyKit.node("d_portal", xf, node, "sand")
	if fposmod(s, TrackData.BR) < 1.0 or d.warps.has(s - 0.4):      # بوابة وصول: الكاميرا تعبرها
		return
	var disc := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.7, 3.9)
	disc.mesh = q
	disc.material_override = portal_mat()
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.transform = xf * Transform3D(Basis(), Vector3(0, 2.02, 0.05))
	node.add_child(disc)
	var gl := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2.ONE * 8.0 * scl
	gl.mesh = q2
	gl.material_override = SnowArt._glow_mat("pg", Color(0.25, 1.0, 0.45, 0.42), true)
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gl.transform = xf * Transform3D(Basis(), Vector3(0, 2.0, 0.3))
	node.add_child(gl)
	if nm != "":
		var lb := Label3D.new()
		lb.text = ("★ " if gold else "") + Loc.t(nm)
		lb.font = UiKit.font()
		lb.font_size = 96
		lb.pixel_size = 0.0098
		lb.no_depth_test = true
		lb.visibility_range_end = 62.0
		lb.outline_size = 26
		lb.outline_modulate = Color("3a1a08")
		lb.modulate = Color("ffd23a") if gold else Color.WHITE
		lb.position = _p(d, s, x, 4.55 + (0.95 if x == 0.0 else 0.0))
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		node.add_child(lb)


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
				var n := maxi(1, int(round(ln / 4.0)))
				for i in range(n):
					var f := tv._frame_xf(so, float(o.x0) + ln * (i + 0.5) / n, 0.0)
					f.basis = f.basis * Basis.from_scale(Vector3(ln / n / 4.0, 1.0, 1.0))
					var pc := ValleyKit.node("d_high" if o.type == "vine" else "d_cacti" if sec(so) in ["dune", "storm"] else "d_low", f, node, "sand|near" if o.type == "vine" else "sand")
					if o.type == "vine":
						pc.mesh = ValleyKit.beam("d_high", i == 0, i == n - 1)
			"crate":
				var f2 := tv._frame_xf(so, o.x, 0.0)
				f2.basis = f2.basis * Basis(Vector3.UP, (hash1(so, 1.0) - 0.5) * 0.6) * Basis.from_scale(Vector3.ONE * 1.16)
				tv.crate_nodes[tv.crate_key(o)] = [ValleyKit.node("crate", f2, node, "")]
			"roller":
				var rn := Node3D.new()
				rn.transform = tv._frame_xf(so, o.cx, 0.0)
				node.add_child(rn)
				var mi := ValleyKit.node("d_ball", Transform3D(Basis(), Vector3(0, 0.97, 0)), rn, "sand")
				mi.mesh = ValleyKit.boulder(1.02, Color("d9a860"), Color("f0cf8c"))
				tv.roller_nodes.append({"node": rn, "o": o, "ball": mi})
				ValleyKit.ground_shadow(rn, 1.0)
			"hammer":
				if o.px < 0.0:
					ValleyKit.node("d_gantry", tv._frame_xf(so, 0.0, 0.0), node, "sand")
				var pv := Node3D.new()
				pv.transform = tv._frame_xf(so, o.px, o.pivot_y)
				node.add_child(pv)
				ValleyKit.node("d_swing", Transform3D(Basis(), Vector3(0, -float(o.len), 0)), pv, "sand")
				tv.hammer_pivots.append({"node": pv, "o": o})
			"spikes":
				var m := maxi(1, int(round((float(o.x1) - float(o.x0)) / 2.0)))
				var hold := Node3D.new()
				hold.transform = tv._frame_xf(so, 0.0, 0.0)
				node.add_child(hold)
				var up := Node3D.new()
				hold.add_child(up)
				for i in range(m):
					var xx := lerpf(o.x0, o.x1, (i + 0.5) / m)
					ValleyKit.node("d_spikebase", Transform3D(Basis(), Vector3(xx, 0.06, 0)), hold, "sand", false)
					ValleyKit.node("d_spikes", Transform3D(Basis(), Vector3(xx, 0.0, 0)), up, "clean", false)
				tv.meteors.append({"spikes": up, "o": o})
			"door":
				var dn := Node3D.new()
				dn.transform = tv._frame_xf(so, 0.0, 0.0)
				node.add_child(dn)
				var hs := 1.0 if so < TrackData.BR else 0.9
				var rr := ValleyKit.node("d_door", Transform3D(Basis.from_scale(Vector3(hs, 1, 1)), Vector3.ZERO), dn, "sand")
				var ll := ValleyKit.node("d_door", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(hs, 1, 1)), Vector3.ZERO), dn, "sand")
				tv.meteors.append({"door": rr, "left": ll, "o": o})
			"devil":
				var vn2 := Node3D.new()
				node.add_child(vn2)
				_devil(vn2)
				tv.meteors.append({"devil": vn2, "o": o})
	for p in d.pads:
		if p.s >= s0 and p.s < s1:
			var pf := tv._frame_xf(p.s, p.x, 0.0)
			pf.basis = pf.basis * Basis(Vector3.UP, PI)
			ValleyKit.node("pad", pf, node, "pad", false)
	for g in [26.0, TrackData.FINISH_S]:
		if s0 < TrackData.BR and g >= s0 and g < s1:
			ValleyKit.node("d_gate", tv._frame_xf(g, 0.0, 0.0), node, "sand")


static func _devil(parent: Node3D) -> void:
	if not _m.has("dv"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/devil.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		_m["dv"] = m
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sh in [1.0, 0.62]:
			for j in range(8):
				for i in range(16):
					for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
						var h := float(q[1]) / 8.0
						var a := TAU * float(q[0]) / 16.0
						var r := (0.35 + 1.75 * pow(h, 1.3)) * float(sh)
						st.set_uv(Vector2(float(q[0]) / 16.0 + float(sh), h))
						st.add_vertex(Vector3(cos(a) * r, h * 6.6, sin(a) * r))
		_m["dvm"] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _m["dvm"]
	mi.material_override = _m["dv"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


# ------------------------------------------------------------------ كل إطار
static func tick(tv: TrackView, t: float) -> void:
	for q in tv.meteors:
		if not q.has("n"):
			q["n"] = (q.values()[0] as Node).get_parent()
		if not (q.n as Node3D).is_visible_in_tree():      # البعيد المخفي لا يُحسب
			continue
		if q.has("spikes"):
			(q.spikes as Node3D).position.y = lerpf(-0.95, 0.06, DesertTrack.spike_k(q.o, t))
		elif q.has("door"):
			var x := DesertTrack.door_x(q.o, t)
			(q.door as Node3D).position.x = x + Runner.DOOR_GAP
			(q.left as Node3D).position.x = x - Runner.DOOR_GAP
		elif q.has("devil"):
			(q.devil as Node3D).transform = tv._frame_xf(q.o.s, DesertTrack.devil_x(q.o, t), 0.0)
			(q.devil as Node3D).basis = Basis(Vector3.UP, t * 3.0)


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
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color("e0ac70")
	pl.material_override = gm
	pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pl.extra_cull_margin = 4096.0
	far.add_child(pl)
	tv.art_plane = pl
	# الأهرام: تتبع اللاعب من بعيد فتظهر في كل مكان
	var py := Node3D.new()
	far.add_child(py)
	for q in [[Vector3(-60, -10, -250), 1.0, 0.5], [Vector3(60, -10, -290), 0.72, 0.2], [Vector3(230, -10, 60), 0.9, 0.9], [Vector3(-240, -10, 40), 0.8, 0.3], [Vector3(20, -10, 260), 0.95, 0.6]]:
		ValleyKit.node("d_pyramid", Transform3D(Basis(Vector3.UP, q[2]).scaled(Vector3.ONE * float(q[1])), q[0]), py, "sand_far", false)
	tv.set_meta("pyr", py)
	ValleyTerrain.build(tv, far)


static func follow(tv: TrackView, s: float) -> void:
	var c := tv.data.center(s)
	if tv.art_plane:
		tv.art_plane.position = Vector3(c.x, -17.0, c.z)
	if tv.has_meta("pyr"):
		(tv.get_meta("pyr") as Node3D).position = Vector3(c.x, 0.0, c.z)
