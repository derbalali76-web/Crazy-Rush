class_name ForestArt
extends RefCounted
## رسم حلبة «الغابة» (layout 9) من صورتها: غابة سحرية فيروزية، فطر وردي عملاق مضيء، جسور خشبية ملتوية بفوانيس، شلالات ونفق حجري.

const CAVE := [-900.0, -899.0]

static var _m := {}


## grove درب، gorge وادٍ يُعبر جوًا، bridge جسر خشبي، river نهر، climb حول الشجرة، tunnel نفق، meadow مرج، village قرية
static func sec(s: float) -> String:
	if s >= TrackData.BR:
		return ["bridge", "meadow", "bridge", "village"][TrackData.br_of(s)]
	if s < 190.0:
		return "grove"
	if s < 286.0:
		return "gorge"
	if s < 440.0:
		return "bridge"
	if s < 644.0:
		return "river"
	if s < 842.0:
		return "climb"
	if s < 942.0:
		return "gorge"
	if s < 1090.0:
		return "tunnel" if s > ForestTrack.TUNNEL[0] and s < ForestTrack.TUNNEL[1] else "climb"
	if s < 1120.0:
		return "grove"
	if s < 1216.0:
		return "gorge"
	if s < 1278.0:
		return "village"
	if s < 1440.0:
		return "river"
	return "grove"


static func is_sky(_s: float) -> bool:
	return false


static func gorge_at(_s: float) -> Array:
	return []


static func gorge_ref(_d: TrackData, _g2: Array) -> float:
	return -10.0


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
		m.shader = load("res://shaders/forest_ground.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		m.set_shader_parameter("grass", load("res://assets/valley/grass.png"))
		_m["g"] = m
	return _m["g"]


static func _side_mat() -> Material:
	if not _m.has("r"):
		var m: ShaderMaterial = ValleyKit.mat("forest").duplicate()
		var sh := Shader.new()
		sh.code = (m.shader as Shader).code.replace("cull_back", "cull_disabled")
		m.shader = sh
		_m["r"] = m
	return _m["r"]


## عمق ما تحت الطريق في الجسور والوديان.
static func drop_of(k: String) -> float:
	return 15.0 if k == "gorge" else 8.5 if k == "bridge" else 0.0


static func ground_y(d: TrackData, s: float, sd: float, ax: float) -> float:
	var k := sec(s)
	var o := ax - d.half_w(s)
	var wob := vn(s * 0.05 + sd * 9.0, ax * 0.08) - 0.42
	var far := smoothstep(40.0, 74.0, ax)
	var road := d.center(s).y + d.right(s).y * sd * minf(ax, TrackData.EDGE) + d.deck_h(maxf(s, 0.0), 0.0)
	match k:
		"gorge":
			return road - 15.0 + wob * 2.0 + smoothstep(15.0, 24.0, ax) * (17.0 + 5.0 * wob) + far * 9.0
		"bridge":
			return road - 8.5 + wob * 2.4 + smoothstep(14.0, 26.0, ax) * (10.0 + 6.0 * wob) + far * 9.0
	if o <= 0.0:
		return road - (2.6 if k == "river" else 0.0)
	match k:
		"river":
			return lerpf(road - 2.6, road + 1.6 + 2.4 * wob, smoothstep(3.0, 8.0, o)) + smoothstep(9.0, 30.0, o) * (5.0 + 8.0 * wob) + far * 9.0
		"tunnel":
			return road + smoothstep(1.0, 3.5, o) * 12.5 + smoothstep(8.0, 30.0, o) * (2.0 + 6.0 * wob)
		"meadow", "village":
			return road + smoothstep(1.5, 9.0, o) * (0.3 + 0.8 * wob) + smoothstep(12.0, 34.0, o) * (3.0 + 7.0 * wob) + far * 8.0
	return road + smoothstep(1.5, 7.0, o) * (0.5 + 1.1 * wob) + smoothstep(7.0, 28.0, o) * (5.0 + 9.0 * wob) + far * 9.0


static func _g(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	var ax := absf(x)
	var p := _p(d, s, x)
	if s < -56.0:
		return p
	var t := ValleyTerrain.sample(p)
	var hw := d.half_w(s)
	if ax < hw + 6.0 and drop_of(sec(s)) == 0.0:
		t = lerpf(ground_y(d, s, signf(x), ax), t, smoothstep(hw + 3.0, hw + 6.0, ax))
	p.y = t + dy
	return p


static func build_chunk(tv: TrackView, node: Node3D, s0: float, s1: float, _ci: int) -> void:
	var d := tv.data
	ValleyTerrain.load_map()
	_ground(d, node, s0, s1)
	_decks(d, node, s0, s1)
	_water(tv, node, s0, s1)
	_tunnel(tv, node, s0, s1)
	_edges(tv, node, s0, s1)
	_scatter(tv, node, s0, s1)
	_landmarks(tv, node, s0, s1)


static func _planked(s: float) -> bool:
	var k := sec(s)
	if s >= TrackData.BR and s < TrackData.BR + 42.0:      # أول الممشى يلتحم بالدرب الحجري
		return false
	return k == "bridge" or k == "gorge" or k == "river" or s < 22.0 and s > -60.0 or s > 676.0 and s < 850.0 or s > 936.0 and s < 962.0


static func _ground(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := ValleyArt._st()
	var hw := d.half_w(s0)
	var kx := 6.0 / hw
	var s := s0
	while s < s1 - 0.03:
		var sn := minf(s + 2.0, s1)
		var sm := 0.5 * (s + sn)
		var k := sec(maxf(sm, 0.0))
		if d.is_boat(sm):      # الطريق هنا ماء
			s = sn
			continue
		var ins := 0.6 if k == "tunnel" else 0.0
		var c0 := Color(1.0 if _planked(sm) else 0.0, 1, 1)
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
		if drop_of(k) == 0.0 and k != "river":
			var c1 := Color(0, 1, 1)
			for sd in [-1.0, 1.0]:
				var room := d.side_room(sm, sd)
				if room < 0.08:      # طريق ملاصق: لا عشب بينهما
					ValleyArt.seam(d, st, s, sn, sd, room, ins, c0)
					continue
				var kr := minf(room / 6.6, 1.0)
				var xs := [hw, hw + 1.2 * kr, hw + 3.4 * kr, hw + 6.6 * kr]
				for i in range(3):
					if k == "tunnel" and i > 1:
						break
					var v2 := []
					var u3 := []
					var uvs := []
					for q in [[s, xs[i]], [s, xs[i + 1]], [sn, xs[i + 1]], [sn, xs[i]]]:
						if k == "tunnel" or q[1] < hw + 0.01:
							v2.append(_p(d, q[0], sd * q[1], 0.02))
						else:
							v2.append(_g(d, q[0], sd * q[1], (-0.7 if kr > 0.99 else -0.25) if q[1] > hw + 6.5 * kr else 0.0))
						uvs.append(Vector2(sd * q[1], fposmod(q[0], TrackData.BR)))
						u3.append(Vector2(q[1] + 6.0 - hw + (0.02 if _planked(sm) else 0.0), ins))
					ValleyArt._quad(st, v2 if sd < 0.0 else [v2[1], v2[0], v2[3], v2[2]], uvs if sd < 0.0 else [uvs[1], uvs[0], uvs[3], uvs[2]], u3 if sd < 0.0 else [u3[1], u3[0], u3[3], u3[2]], c1)
		s = sn
	ValleyArt._commit(node, st, ground_mat())


static func _decks(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var light := Color(0.42, 0.24, 0.14)
	var dark := Color(0.13, 0.07, 0.06)
	var earth := Color(0.20, 0.13, 0.12)
	var s := s0
	while s < s1 - 0.03:
		var sn := minf(s + 2.0, s1)
		var sm := 0.5 * (s + sn)
		var hw := d.half_w(sm)
		var k := sec(maxf(sm, 0.0))
		var hung := drop_of(k) > 0.0 or k == "river" and not d.is_boat(sm)
		var dp := 0.42 if hung else 5.0
		var dn := Vector3(0, -dp, 0)
		var sc := light if hung else earth
		for c in range(3):
			if not d.solid_at(sm, TrackData.COLX[c]) or d.is_boat(sm):
				continue
			var A := _p(d, s, maxf(TrackData.COLX[c] - 2.0, -hw), 0.02)
			var B := _p(d, s, minf(TrackData.COLX[c] + 2.0, hw), 0.02)
			var C := _p(d, sn, minf(TrackData.COLX[c] + 2.0, hw), 0.02)
			var D := _p(d, sn, maxf(TrackData.COLX[c] - 2.0, -hw), 0.02)
			if hung:
				ValleyArt._quad(st, [A + dn, B + dn, C + dn, D + dn], z, z, dark)
				if c == 0:
					ValleyArt._quad(st, [A, D, D + dn, A + dn], z, z, light)
				if c == 2:
					ValleyArt._quad(st, [B, C, C + dn, B + dn], z, z, light)
			if s > 0.0:
				if not d.solid_at(s - 0.4, TrackData.COLX[c]) or d.is_boat(s - 0.4):
					ValleyArt._quad(st, [A, B, B + dn, A + dn], z, z, sc)
				if sn < s1 - 0.1 and (not d.solid_at(sn + 0.4, TrackData.COLX[c]) or d.is_boat(sn + 0.4)):
					ValleyArt._quad(st, [D, C, C + dn, D + dn], z, z, sc)
				if c > 0 and not d.solid_at(sm, TrackData.COLX[c - 1]):
					ValleyArt._quad(st, [A, D, D + dn, A + dn], z, z, sc)
				if c < 2 and not d.solid_at(sm, TrackData.COLX[c + 1]):
					ValleyArt._quad(st, [B, C, C + dn, B + dn], z, z, sc)
		s = sn
	for p in d.pits:      # قاع الحفر الأرضية
		if p.s0 < s0 or p.s0 >= s1 or drop_of(sec(p.s0)) > 0.0 or p.get("hop", false) or d.is_boat(p.s0):
			continue
		for c in range(3):
			if (int(p.mask) & (1 << c)) != 0:
				var hw2 := d.half_w(p.s0)
				var xa := maxf(TrackData.COLX[c] - 2.0, -hw2)
				var xb := minf(TrackData.COLX[c] + 2.0, hw2)
				ValleyArt._quad(st, [_p(d, p.s0 - 1.0, xa, -4.6), _p(d, p.s0 - 1.0, xb, -4.6), _p(d, p.s1 + 1.0, xb, -4.6), _p(d, p.s1 + 1.0, xa, -4.6)], z, z, dark)
	ValleyArt._commit(node, st, _side_mat())
	# أعمدة الجسور
	var po := []
	s = ceilf(s0 / 9.0) * 9.0
	while s < s1:
		if sec(s) == "bridge" and d.solid_at(s, 0.0):
			for sd in [-1.0, 1.0]:
				var top := _p(d, s, sd * (d.half_w(s) - 0.5), -0.4)
				var h := top.y - ValleyTerrain.sample(top) + 1.0
				if d.solid_at(s, sd * 4.0) and h > 1.0 and d.side_room(s, sd) > 2.0:
					po.append(Transform3D(Basis.from_scale(Vector3(0.34, h, 0.34)), top - Vector3(0, h, 0)))
		s += 9.0
	ValleyKit.many("pole", po, node, "forest", false, 110.0)


static func _water(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var st := ValleyArt._st()
	var s := s0
	var any := false
	while s < s1 - 0.03:
		var sn := minf(s + 4.0, s1)
		var sm := maxf(0.5 * (s + sn), 0.0)
		var k := sec(sm)
		if k == "river" or k == "gorge" or k == "bridge":
			any = true
			var boat := k == "river"
			var ed := d.half_w(s) + (0.0 if boat else 6.0)
			var wd := 7.5 if boat else 22.0
			for q in [[-ed - wd, -ed], [-ed, ed], [ed, ed + wd]]:
				var v := []
				var uv := []
				var u2 := []
				for e in [[s, q[0]], [s, q[1]], [sn, q[1]], [sn, q[0]]]:
					var p: Vector3 = d.center(e[0]) + d.right_flat(e[0]) * float(e[1])
					p.y = d.center(e[0]).y + d.deck_h(e[0], 0.0) - (0.06 if boat else drop_of(k) - 1.4)
					if boat and not d.is_boat(sm):
						p.y -= 0.9 * smoothstep(0.0, 4.0, minf(absf(e[0] - float(ForestTrack.BOATS[0][0])), minf(absf(e[0] - float(ForestTrack.BOATS[0][1])), minf(absf(e[0] - float(ForestTrack.BOATS[1][0])), absf(e[0] - float(ForestTrack.BOATS[1][1]))))))
					v.append(p)
					uv.append(Vector2(p.x, p.z))
					u2.append(Vector2(0.62 if boat and absf(absf(e[1]) - ed) > wd - 0.1 else 0.0, 0.0))
				ValleyArt._quad(st, v, uv, u2)
		s = sn
	if any:
		ValleyArt._commit(node, st, ValleyArt.water_mat(), false, false)
	# التيارات
	var sf := ValleyArt._st()
	var has := false
	for f in d.flows:
		s = maxf(s0, f.s0)
		while s < minf(s1, f.s1) - 0.03:
			has = true
			var sn2 := minf(s + 2.0, minf(s1, f.s1))
			var v := []
			var uv := []
			for e in [[s, -1.6], [s, 1.6], [sn2, 1.6], [sn2, -1.6]]:
				v.append(_p(d, e[0], float(f.x) + float(e[1]), 0.05))
				uv.append(Vector2(0.5 + float(e[1]) / 3.2, e[0]))
			ValleyArt._quad(sf, v, uv, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Color(1, 1, 1, smoothstep(float(f.s0) - 1.0, float(f.s0) + 5.0, s) * smoothstep(float(f.s1), float(f.s1) - 6.0, s)))
			s = sn2
	if has:
		if not _m.has("fl"):
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/flow.gdshader")
			m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
			m.render_priority = 2
			_m["fl"] = m
		ValleyArt._commit(node, sf, _m["fl"], false, false)
	# شلالات
	for f in [[216.0, -1.0, 17.0], [262.0, 1.0, 17.0], [352.0, 1.0, 11.0], [410.0, -1.0, 11.0], [500.0, -1.0, 9.0], [560.0, 1.0, 9.0], [862.0, 1.0, 17.0], [908.0, 1.0, 17.0], [1150.0, -1.0, 17.0], [1190.0, -1.0, 17.0], [1332.0, 1.0, 9.0], [1392.0, -1.0, 9.0], [30060.0, -1.0, 11.0], [30104.0, -1.0, 11.0], [10100.0, -1.0, 11.0]]:
		if f[0] < s0 or f[0] >= s1:
			continue
		var kk := sec(f[0])
		var ax := d.half_w(f[0]) + (15.0 if kk != "river" else 12.5)
		var c := d.center(f[0]) + d.right_flat(f[0]) * (float(f[1]) * ax)
		if ValleyTerrain.sample(c, 1) < ax - 3.0:
			continue
		c.y = d.center(f[0]).y + d.deck_h(f[0], 0.0) - (drop_of(kk) - 1.4 if kk != "river" else 0.1)
		var yaw := ValleyArt._face(d, f[0], f[1])
		var h: float = f[2]
		var cl := []
		for q in [-5.6, 5.6]:
			cl.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(0.9, h / 8.6, 1.0)), c + Basis(Vector3.UP, yaw) * Vector3(q, -1.0, -1.8)))
		cl.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.0, h / 9.6, 1.0)), c + Basis(Vector3.UP, yaw) * Vector3(0, -1.0, -3.8)))
		ValleyKit.many("cliff_a", cl, node, "forest_rock", true)
		ValleyArt.fall(tv, node, c, yaw, 5.2, h, 1.6)


# ------------------------------------------------------------------ النفق الحجري
static func _tunnel(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var t0: float = ForestTrack.TUNNEL[0]
	var t1: float = ForestTrack.TUNNEL[1]
	if s0 >= TrackData.BR or s1 <= t0 or s0 >= t1:
		return
	var st := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var s := maxf(s0, t0)
	var e1 := minf(s1, t1)
	var N := 12
	while s < e1 - 0.03:
		var sn := minf(s + 2.0, e1)
		for i in range(N):
			var a0 := PI * i / N
			var a1 := PI * (i + 1) / N
			var pt := func(ss: float, a: float) -> Vector3: return _p(d, ss, -cos(a) * 8.1, -0.3 + pow(sin(a), 0.8) * 7.9)
			var br := hash1(floorf(s / 2.0) + 0.5 * (i % 2), i)
			var c := Color(0.13, 0.20, 0.27).lerp(Color(0.28, 0.38, 0.44), br)
			if hash1(i, floorf(s / 6.0)) > 0.66:
				c = c.lerp(Color(0.10, 0.36, 0.28), 0.6)
			ValleyArt._quad(st, [pt.call(s, a0), pt.call(sn, a0), pt.call(sn, a1), pt.call(s, a1)], z, z, c)
		s = sn
	ValleyArt._commit(node, st, _in_mat(), false)
	var ring := []
	var gl := []
	var pool := []
	var sh := []
	s = t0
	while s <= t1 + 0.1:
		if s >= s0 and s < s1:
			ring.append(Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, s)), _p(d, s, 0.0, -0.1)))
			for sd in [-1.0, 1.0]:
				var p := _p(d, s + 4.0, sd * 6.9)
				sh.append(Transform3D(Basis(Vector3.UP, s).scaled(Vector3.ONE * 1.25), p))
				gl.append(Transform3D(Basis.from_scale(Vector3.ONE * 5.0), p + Vector3(0, 1.4, 0)))
				pool.append(Transform3D(d.frame(s).basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(7.0, 8.0, 1.0)), _p(d, s + 4.0, sd * 4.8, 0.10)))
		s += 9.35
	ValleyKit.many("f_ring", ring, node, "forest_in", false, 120.0)
	ValleyKit.many("f_shroom_e", sh, node, "forest_glow", false, 100.0)
	_glow(tv, node, gl, "fb", Color(0.20, 0.85, 1.0, 0.42), true)
	_glow(tv, node, pool, "fbp", Color(0.15, 0.75, 1.0, 0.34), false)


static func _in_mat() -> Material:
	if not _m.has("in"):
		var m: ShaderMaterial = _side_mat().duplicate()
		m.set_shader_parameter("emit", 0.42)
		_m["in"] = m
	return _m["in"]


static func _glow(tv: TrackView, node: Node3D, xfs: Array, key: String, col: Color, bill: bool) -> void:
	if xfs.is_empty():
		return
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	tv._mmi(q, xfs, [], SnowArt._glow_mat(key, col, bill), node, false)


# ------------------------------------------------------------------ الحواف والفوانيس
static func _edges(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var fence := []
	var s := ceilf(maxf(s0, 0.0) / 4.0) * 4.0
	while s < s1 - 3.9:
		var sm := s + 2.0
		var k := sec(sm)
		if not d.is_boat(sm) and not d.is_boat(s) and not d.is_boat(s + 4.0) and k != "tunnel":
			for sd in [-1.0, 1.0]:
				if not d.solid_at(sm, sd * 4.0) or not d.solid_at(s + 0.4, sd * 4.0) or not d.solid_at(s + 3.6, sd * 4.0):
					continue
				if d.side_room(sm, sd) < 0.9 or d.side_room(s, sd) < 0.9 or d.side_room(s + 4.0, sd) < 0.9:
					continue
				var cv := d.curve_at(sm)
				if k == "bridge" or k == "gorge" or k == "climb" or k == "river" or absf(cv) > 0.012 and signf(cv) != sd:
					var ex := SnowArt._edge_xf(d, s, sd, 0.32)
					var shut := false
					for e in [-2.0, 0.0, 2.0]:      # لا سور فوق سطح طريق مجاور
						var ep: Vector3 = ex * Vector3(e, 0, 0)
						shut = shut or absf(d.other_deck(ep, sm, 0.15) - ep.y) < 1.6
					if not shut:
						fence.append(ex)
		s += 4.0
	ValleyKit.many("fence", fence, node, "forest", false, 110.0)
	var lamp := []
	var gl := []
	var pool := []
	s = ceilf(maxf(s0, 6.0) / 17.0) * 17.0
	while s < s1:
		var k := sec(s)
		if k in ["bridge", "climb", "village", "grove", "meadow"] and not d.is_boat(s):
			var sd := 1.0 if int(s / 17.0) % 2 == 0 else -1.0
			if d.solid_at(s, sd * 4.0) and d.side_room(s, sd) > 2.2:
				var p := _p(d, s, sd * (d.half_w(s) + 0.75))
				var b := Basis(Vector3.UP, ValleyArt.yaw_of(d, s) + (0.0 if sd < 0.0 else PI))
				if absf(d.other_deck(p, s, 0.4) - p.y) < 2.0:
					s += 17.0
					continue
				lamp.append(Transform3D(b, p))
				var q := p + b * Vector3(1.12, 2.95, 0)
				gl.append(Transform3D(Basis.from_scale(Vector3.ONE * 4.6), q))
				pool.append(Transform3D(d.frame(s).basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(7.5, 7.5, 1.0)), _p(d, s, sd * (d.half_w(s) - 2.0), 0.10)))
		s += 17.0
	ValleyKit.many("lamp", lamp, node, "forest_lamp", false, 120.0)
	_glow(tv, node, gl, "fw", Color(1.0, 0.70, 0.26, 0.60), true)
	_glow(tv, node, pool, "fwp", Color(1.0, 0.62, 0.22, 0.38), false)


# ------------------------------------------------------------------ الأدغال
static func _scatter(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	if s0 < 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 9900 + int(s0) * 13
	var dn := clampf(tv.density, 0.4, 1.0)
	var b := {}
	var gl := []
	var add := func(k: String, xf: Transform3D, room: float) -> void:
		if ValleyTerrain.sample(xf.origin, 1) < room:
			return
		if not b.has(k):
			b[k] = []
		b[k].append(xf)
	var at := func(s: float, sd: float, ax: float, scl: float, sink := 0.2) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(scl, scl * rng.randf_range(0.9, 1.12), scl)), _g(d, s, sd * ax, -sink))
	for sd in [-1.0, 1.0]:
		var s := s0 + rng.randf() * 2.0
		while s < s1:      # حافة الدرب: نباتات وزهور وفطر صغير مضيء
			var k := sec(s)
			var hw := d.half_w(s)
			if drop_of(k) == 0.0 and k != "tunnel":
				var o := rng.randf_range(2.3, 5.2) if k != "river" else rng.randf_range(8.0, 11.0)
				var r := rng.randf()
				if r < 0.34:
					add.call("f_plant_a", at.call(s, sd, hw + o, rng.randf_range(0.8, 1.25), 0.05), hw + 1.8)
				elif r < 0.54:
					add.call("fern_a" if r < 0.44 else "f_plant_b", at.call(s, sd, hw + o + 0.6, rng.randf_range(0.9, 1.3), 0.05), hw + 2.2)
				elif r < 0.68:
					add.call("f_flower_a" if r < 0.61 else "f_flower_b", at.call(s, sd, hw + o, rng.randf_range(0.8, 1.15), 0.05), hw + 1.8)
				elif r < 0.86:
					var xf: Transform3D = at.call(s, sd, hw + o, rng.randf_range(0.8, 1.35), 0.05)
					add.call("f_shroom_d" if r < 0.78 else "f_shroom_e", xf, hw + 1.8)
				else:
					add.call("rock_c", at.call(s, sd, hw + o, rng.randf_range(0.7, 1.1)), hw + 2.0)
			s += rng.randf_range(3.2, 5.8) / dn
		s = s0 + rng.randf() * 6.0
		while s < s1:      # فطر عملاق
			var k2 := sec(s)
			var big := rng.randf()
			var ax: float = {"gorge": 17.0, "bridge": 13.0, "river": 17.0, "tunnel": 22.0}.get(k2, 13.0) + rng.randf_range(0.0, 6.0)
			var nm := "f_shroom_a" if big < 0.45 else "f_shroom_b" if big < 0.80 else "f_shroom_c"
			var scl := rng.randf_range(0.75, 1.25)
			var xf2: Transform3D = at.call(s, sd, ax, scl, 0.4)
			if ValleyTerrain.sample(xf2.origin, 1) > 11.5:
				add.call(nm, xf2, 11.5)
				gl.append(Transform3D(Basis.from_scale(Vector3.ONE * (13.0 if big < 0.45 else 10.0) * scl), xf2.origin + Vector3(0, (8.6 if big < 0.45 else 5.6 if big < 0.8 else 11.0) * scl, 0)))
			s += rng.randf_range(12.0, 22.0) / dn
		s = s0 + rng.randf() * 7.0
		while s < s1:      # أشجار
			var ax2 := rng.randf_range(16.0, 34.0) + (5.0 if sec(s) == "gorge" else 0.0)
			add.call("f_tree_a" if rng.randf() < 0.6 else "f_tree_b", at.call(s, sd, ax2, rng.randf_range(0.8, 1.2), 0.5), 14.5)
			s += rng.randf_range(8.0, 14.0) / dn
		s = s0 + rng.randf() * 4.0
		while s < s1:      # حشو تحت الأشجار
			add.call("bush_a" if rng.randf() < 0.5 else "bush_b", at.call(s, sd, rng.randf_range(12.0, 22.0), rng.randf_range(1.0, 1.9), 0.3), 11.0)
			s += rng.randf_range(8.0, 14.0) / dn
	for n in b.keys():
		var glow: bool = n.begins_with("f_shroom")
		var small: bool = n in ["f_plant_a", "f_plant_b", "f_flower_a", "f_flower_b", "f_shroom_d", "f_shroom_e", "rock_c", "fern_a"]
		ValleyKit.many(n, b[n], node, "forest_glow" if glow else "forest_rock" if n == "rock_c" else "forest_flower" if n.begins_with("f_flower") else "forest_leaf", not small and not glow and not n.begins_with("bush"), 58.0 if small else 120.0)
	_glow(tv, node, gl, "fp", Color(1.0, 0.30, 0.75, 0.26), true)


# ------------------------------------------------------------------ معالم
static func _landmarks(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	if s0 < 0.0:
		return
	var inr := func(v: float) -> bool: return v >= s0 and v < s1
	if inr.call(751.0):      # الشجرة العظيمة في قلب اللولب
		var cv := d.curve_at(751.0)
		var c := d.center(751.0) + d.right_flat(751.0) * (1.0 / cv)
		c.y = ValleyTerrain.sample(c) - 0.6
		var gt := ValleyKit.node("giant_tree", Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3(1.15, 1.0, 1.15)), c), node, "forest_leaf")
		gt.set_meta("far", true)
	for v in [58.0, 118.0, 648.0, 1098.0, 1448.0, 1536.0, 20040.0, 40040.0]:
		if inr.call(v):
			ValleyKit.node("f_root", Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, v)).scaled(Vector3(1.0 if v < 9000.0 else 0.85, 1.0, 1.0)), _p(d, v, 0.0, -0.2)), node, "forest")
	for b in d.branches:      # لافتة الاتجاهين قبل كل مفترق
		var s := float(b.s0) - 6.0
		if inr.call(s):
			ValleyKit.node("f_sign", Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, s)), _g(d, s, signf(b.x0) * 7.6) if drop_of(sec(s)) == 0.0 else _p(d, s, signf(b.x0) * 6.6)), node, "clean")
	var ho := []
	for q in [[1226.0, 1.0, 15.0], [1240.0, -1.0, 14.0], [1262.0, 1.0, 14.0], [40072.0, 1.0, 11.5], [40096.0, -1.0, 11.0], [40118.0, 1.0, 11.5], [40140.0, -1.0, 11.0], [20090.0, 1.0, 13.0], [160.0, 1.0, 14.5], [1552.0, -1.0, 14.0], [1500.0, 1.0, 14.0]]:
		if inr.call(q[0]):
			var g := _g(d, q[0], float(q[1]) * float(q[2]), -0.2)
			if ValleyTerrain.sample(g, 1) > 9.5:
				ho.append(Transform3D(Basis(Vector3.UP, ValleyArt._face(d, q[0], q[1])), g))
	ValleyKit.many("f_house", ho, node, "forest_house", true, 140.0)
	# لافتات المنعطفات
	var s2 := ceilf(s0 / 9.0) * 9.0
	while s2 < s1:
		var tn := d.curve_at(s2)
		if absf(tn) > 0.016 and sec(s2) in ["grove", "climb", "village", "meadow"] and not d.is_boat(s2):
			var side := -signf(tn)
			if d.side_room(s2, side) > 3.0:
				ValleyKit.node("arrow_r" if tn > 0.0 else "arrow_l", Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, s2) - side * 0.35), _g(d, s2, side * (d.half_w(s2) + 1.9))), node, "clean")
		s2 += 9.0
	# قبعات الوديان
	var hv := []
	var gl := []
	for h in d.hops:
		for row in h.rows:
			if not inr.call(float(row.s)):
				continue
			for i in range(row.xs.size()):
				var hold := Node3D.new()
				node.add_child(hold)
				hold.transform = tv._frame_xf(row.s, ForestTrack.cap_x(row, i, 0.0), ForestTrack.CAP_Y)
				hold.basis = Basis(Vector3.UP, ValleyArt.yaw_of(d, row.s))
				ValleyKit.node("f_cap", Transform3D(Basis(Vector3.UP, i * 1.3 + float(row.s)), Vector3.ZERO), hold, "forest_cap")
				tv.meteors.append({"cap": hold, "row": row, "i": i, "sq": 0.0, "xf": hold.transform})
				if float(row.amp) == 0.0:
					gl.append(Transform3D(Basis.from_scale(Vector3.ONE * 9.0), hold.position))
	_glow(tv, node, gl, "fc", Color(1.0, 0.72, 0.24, 0.30), true)
	# كروم تتدلى من غصن عملاق فوق الهاوية
	for q in d.swings:
		var m := 0.5 * (float(q[0]) + float(q[1]))
		if inr.call(m):
			var ax := anchor(d, q, 0.0)
			var xf := Transform3D(Basis(Vector3.UP, ValleyArt.yaw_of(d, m)), ax)
			ValleyKit.node("pole", xf * Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(0.62, 46.0, 0.62)), Vector3(23, 0.3, 0)), node, "forest")
			for vx in ForestTrack.SWING_X:
				hv.append(Transform3D(Basis(d.right_flat(m), 0.50), anchor(d, q, vx)))
	ValleyKit.many("f_hvine", hv, node, "forest_leaf", false, 120.0)


## نقطة تعليق الكرمة.
static func anchor(d: TrackData, q: Array, x: float) -> Vector3:
	var m := 0.5 * (float(q[0]) + float(q[1]))
	return _p(d, m, x, 11.0)


static func build_obstacles(tv: TrackView, s0: float, s1: float, node: Node3D) -> void:
	ValleyArt.build_obstacles(tv, s0, s1, node)
	for o in tv.data.obstacles:
		if o.type == "whirl" and float(o.s) >= s0 and float(o.s) < s1:
			var h := Node3D.new()
			h.transform = tv._frame_xf(o.s, o.x, 0.08)
			node.add_child(h)
			var w := ValleyKit.node("f_whirl", Transform3D.IDENTITY, h, "clean", false)
			tv.meteors.append({"whirl": w, "o": o})


static func tick(tv: TrackView, t: float) -> void:
	for q in tv.meteors:
		if not q.has("n"):
			q["n"] = (q.values()[0] as Node).get_parent()
		if not (q.n as Node3D).is_visible_in_tree():      # البعيد المخفي لا يُحسب
			continue
		if q.has("whirl"):
			(q.whirl as Node3D).rotation.y = t * 4.2
		elif q.has("cap"):
			var n: Node3D = q.cap
			var row: Dictionary = q.row
			q.sq = maxf(float(q.sq) - 2.7 * tv.tick_dt, 0.0)
			var xf: Transform3D = q.xf
			if float(row.amp) > 0.0:
				xf.origin = tv._frame_xf(row.s, ForestTrack.cap_x(row, q.i, t), ForestTrack.CAP_Y).origin
			var k := float(q.sq)
			xf.origin.y -= 0.55 * sin(k * PI) * k
			n.transform = Transform3D(xf.basis * Basis.from_scale(Vector3(1.0 + 0.16 * k, 1.0 - 0.10 * k, 1.0 + 0.16 * k)), xf.origin)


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
	gm.albedo_color = Color("2a7f86")
	pl.material_override = gm
	pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pl.extra_cull_margin = 4096.0
	far.add_child(pl)
	tv.art_plane = pl
	ValleyTerrain.build(tv, far)


static func follow(tv: TrackView, s: float) -> void:
	var c := tv.data.center(s)
	if tv.art_plane:
		tv.art_plane.position = Vector3(c.x, c.y - 26.0, c.z)
