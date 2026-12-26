class_name VolcArt
extends RefCounted
## رسم حلبة «البركان» (layout 6) من صورتها في شاشة المسارات: حجارة بنفسجية، أنهار وشلالات حمم، مشاعل، جسر، نفق مقوس، ومنجم بعربات.
## الحلقة تتكرر ثلاث مرات في المسافة s؛ مواقع العناصر كلها بإحداثي اللفة u = s mod L.

const L := VolcTrack.L
const LAVA_Y := -3.5
const CAVE := [446.0, 502.0]                 # نفق المنجم
const BRIDGE := [350.0, 410.0]               # الجسر الحجري فوق خط الانطلاق
const TRESTLE := [508.0, 548.0]              # سكة معلقة فوق الحمم
const ARCHES := [318.0, 332.0, 346.0]
const FALLS := [[136.0, -1.0, 9.0], [176.0, -1.0, 8.0], [262.0, -1.0, 10.0], [558.0, -1.0, 9.0], [584.0, -1.0, 8.0]]

static var _m := {}
static var heat := 0.0


static func u(s: float) -> float:
	return fposmod(s, L)


# ------------------------------------------------------------------ خامات
static func ground_mat() -> ShaderMaterial:
	if not _m.has("g"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/volc_ground.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		_m["g"] = m
	return _m["g"]


static func lava_mat(k := "lake") -> ShaderMaterial:
	if not _m.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/lava.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		if k == "fall":
			m.set_shader_parameter("fall", 1.0)
			m.set_shader_parameter("flow", Vector2(0.0, -0.55))
		elif k == "flood":
			m.set_shader_parameter("flow", Vector2(0.05, -0.35))
			m.set_shader_parameter("bright", 1.08)
		_m[k] = m
	return _m[k]


static func _rock_mat() -> Material:
	if not _m.has("r"):
		var m: ShaderMaterial = ValleyKit.mat("volc").duplicate()
		var sh := Shader.new()
		sh.code = (m.shader as Shader).code.replace("cull_back", "cull_disabled")
		m.shader = sh
		_m["r"] = m
	return _m["r"]


# ------------------------------------------------------------------ أدوات الموضع
static func _in(r: Array, s: float, pad := 0.0) -> bool:
	if s >= TrackData.BR:
		return false
	var v := u(s)
	return v >= float(r[0]) - pad and v <= float(r[1]) + pad


static func is_sky(s: float) -> bool:
	if s >= TrackData.BR:
		var k := TrackData.br_of(s)
		var l := fposmod(s, TrackData.BR)
		return (k == 1 or k == 3) and l > 30.0 and l < 92.0
	return _in(BRIDGE, s) or _in(TRESTLE, s)


static func gorge_at(_s: float) -> Array:
	return []


static func gorge_ref(_d: TrackData, _g: Array) -> float:
	return LAVA_Y


static func _p(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return ValleyArt._p(d, s, x, dy)


static func _p0(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return ValleyArt._p0(d, s, x, dy)


static func yaw_of(d: TrackData, s: float) -> float:
	return ValleyArt.yaw_of(d, s)


static func vn(a: float, b: float) -> float:
	return ValleyArt.vn(a, b)


static func hash1(a: float, b: float) -> float:
	return ValleyArt.hash1(a, b)


## ارتفاع الأرض المطلق كما يراه مقطع واحد من المسار.
static func ground_y(d: TrackData, s: float, sd: float, ax: float) -> float:
	var v := u(s) if s < TrackData.BR else -1.0
	var hw := d.half_w(s)
	var o := ax - hw
	var wob := vn(s * 0.05 + sd * 9.0, ax * 0.08) - 0.42
	var far := smoothstep(44.0, 76.0, ax)
	var road := d.center(s).y + d.right(s).y * sd * minf(ax, TrackData.EDGE)
	if is_sky(s):      # فوق خط الانطلاق أرض، وفوق الفوهة والسكة المعلقة حمم
		return (-1.0 if _in(BRIDGE, s) else LAVA_Y - 2.0) + wob * 1.2 + far * 20.0
	if _in(CAVE, s):
		return road + 12.5 + wob * 2.0 + smoothstep(12.0, 34.0, ax) * 3.0
	if o <= 0.0:
		return road
	if v >= 0.0:
		var inside := 1.0 if v < 330.0 else -1.0
		if sd == inside and v > 118.0 and v < 330.0:      # حافة الفوهة: هبوط إلى بحيرة الحمم
			return lerpf(road + 0.15 * wob, LAVA_Y - 2.2, smoothstep(1.1, 5.2, o) * smoothstep(118.0, 134.0, v) * smoothstep(330.0, 316.0, v))
		if v < 100.0 or v > 606.0:      # ساحة الانطلاق: مصطبة ثم جدران
			return road + smoothstep(1.5, 6.0, o) * 0.4 + smoothstep(11.0, 40.0, o) * (9.0 + 8.0 * wob)
		if v > 236.0 and v < 256.0:
			return road + smoothstep(3.0, 14.0, o) * 7.0 + far * 10.0
	elif TrackData.br_of(s) == 0 and sd < 0.0:      # درب الرماد: إطلالة
		return road - 7.0 * smoothstep(1.4, 8.0, o) + wob * 1.2 * smoothstep(3.0, 9.0, o) + far * 12.0
	return road + smoothstep(1.5, 9.0, o) * (1.0 + 1.6 * wob) + smoothstep(8.0, 32.0, o) * (7.0 + 9.0 * wob) + far * 9.0


static func _g(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	var ax := absf(x)
	var p := _p(d, s, x)
	var t := ValleyTerrain.sample(p)
	var hw := d.half_w(s)
	if ax < hw + 6.0 and not is_sky(s):
		t = lerpf(ground_y(d, s, signf(x), ax) + d.base_h(s, signf(x) * 5.0), t, smoothstep(hw + 3.0, hw + 6.0, ax))
	p.y = t + dy
	return p


# ------------------------------------------------------------------ الشريحة
static func build_chunk(tv: TrackView, node: Node3D, s0: float, s1: float, _ci: int) -> void:
	if s1 <= 0.0:      # خلف خط الانطلاق جزء من الحلقة نفسها
		_ground(tv.data, node, s0, s1)
		return
	var d := tv.data
	ValleyTerrain.load_map(tv.data)
	_ground(d, node, s0, s1)
	_decks(d, node, s0, s1)
	_pit_walls(d, node, s0, s1)
	ValleyArt._ledge_walls(d, node, s0, s1)
	_lava_gap(d, node, s0, s1)
	_cave(tv, node, s0, s1)
	_rails(d, node, s0, s1)
	_scatter(tv, node, s0, s1)
	_edges(d, node, s0, s1)
	_landmarks(tv, node, s0, s1)
	_floods(tv, node, s0, s1)


static func _ground(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := ValleyArt._st()
	var hw := d.half_w(s0)
	var kx := 6.0 / hw
	var s := s0
	while s < s1 - 0.01:
		var sn := minf(s + 2.0, s1)
		var sm := 0.5 * (s + sn)
		var cave := 1.0 if _in(CAVE, sm) else 0.0
		var mine := _in([436.0, 596.0], sm) or (sm >= TrackData.br_s(2, 6.0) and sm < TrackData.br_s(3, 0.0))
		var c0 := Color(0.0 if mine else 1.0, 1, 1)
		if not _in(TRESTLE, sm):
			for col in range(3):
				var cx: float = TrackData.COLX[col]
				if not d.solid_at(sm, cx):
					continue
				var v := []
				var uv := []
				var uv2 := []
				var qa := maxf(-2.0, -hw - cx)
				var qb := minf(2.0, hw - cx)
				for q in [[s, qa], [s, qb], [sn, qb], [sn, qa]]:
					v.append(d.center(q[0]) + d.right(q[0]) * (cx + q[1]) + Vector3(0, d.base_h(q[0], cx) + 0.02 + d.sink(q[0], cx + q[1]), 0))
					uv.append(Vector2(cx + q[1], fposmod(q[0], TrackData.BR)))
					uv2.append(Vector2(d.edge_u(q[0], cx + q[1], kx), cave))
				ValleyArt._quad(st, v, uv, uv2, c0)
		for sd in [-1.0, 1.0]:
			if is_sky(sm):
				break
			var room := d.side_room(sm, sd)
			if room < 0.08:
				ValleyArt.seam(d, st, s, sn, sd, room, cave, c0)
				continue
			var kr := minf(room / 6.6, 1.0)
			var near := room < 14.0
			var xs := [hw, hw + 1.2 * kr, hw + 3.4 * kr, hw + 6.6 * kr]
			for k in range(3):
				var v2 := []
				var u2 := []
				var uvs := []
				for q in [[s, xs[k]], [s, xs[k + 1]], [sn, xs[k + 1]], [sn, xs[k]]]:
					if cave > 0.5:
						v2.append(_p(d, q[0], sd * q[1]))
					elif q[1] < hw + 0.01:
						v2.append(_p(d, q[0], sd * q[1], 0.02))
					else:
						var gv := _g(d, q[0], sd * q[1], (-0.7 if kr > 0.99 else -0.25) if q[1] > hw + 6.5 * kr else 0.0)
						if near:      # لا تعلو الأرض طريقًا مجاورًا
							var od := d.other_deck(gv, sm, 1.6)
							if gv.y > od - 0.3 and gv.y < od + 5.0:
								gv.y = od - 0.3
						v2.append(gv)
					uvs.append(Vector2(sd * q[1], q[0]))
					u2.append(Vector2(maxf(q[1] + 6.0 - hw, 6.0) if cave < 0.5 else 3.4, cave))
				ValleyArt._quad(st, v2 if sd < 0.0 else [v2[1], v2[0], v2[3], v2[2]], uvs if sd < 0.0 else [uvs[1], uvs[0], uvs[3], uvs[2]], u2 if sd < 0.0 else [u2[1], u2[0], u2[3], u2[2]], c0 if cave > 0.5 else Color.WHITE)
		s = sn
	ValleyArt._commit(node, st, ground_mat())


## سماكة الجسور ودعاماتها: الجسر الحجري، جسر الفوهة، الصخور الطافية، والسكة المعلقة.
static func _decks(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var piers: Array = []
	var bents: Array = []
	var cols: Array = []
	var s := s0
	while s < s1 - 0.01:
		var sn := minf(s + 2.0, s1)
		var sm := 0.5 * (s + sn)
		if is_sky(sm) and not _in(TRESTLE, sm):
			var hw := d.half_w(sm)
			var dn := Vector3(0, -1.5, 0)
			for c in range(3):
				if not d.solid_at(sm, TrackData.COLX[c]):
					continue
				var xa := maxf(TrackData.COLX[c] - 2.0, -hw) - (0.7 if c == 0 else 0.0)
				var xb := minf(TrackData.COLX[c] + 2.0, hw) + (0.7 if c == 2 else 0.0)
				ValleyArt._quad(st, [_p(d, s, xa) + dn, _p(d, s, xb) + dn, _p(d, sn, xb) + dn, _p(d, sn, xa) + dn], z, z, Color(0.36, 0.16, 0.14))
				for e in [[c == 0, xa, -1.0, hw], [c == 2, xb, 1.0, hw]]:
					if e[0] and d.side_room(sm, e[2]) > 0.75:      # لا حافة حجرية وسط ملتقى الطريقين
						var a := _p(d, s, e[2] * e[3], 0.02)
						var b := _p(d, sn, e[2] * e[3], 0.02)
						var oa: Vector3 = d.right(s) * (float(e[2]) * 0.7)
						var ob: Vector3 = d.right(sn) * (float(e[2]) * 0.7)
						ValleyArt._quad(st, [a, a + oa, b + ob, b], z, z, Color(0.50, 0.35, 0.42))
						ValleyArt._quad(st, [a + oa, a + oa + dn, b + ob + dn, b + ob], z, z, Color(0.30, 0.20, 0.28))
		s = sn
	ValleyArt._commit(node, st, _rock_mat())
	s = s0
	while s < s1:
		var v := u(s) if s < TrackData.BR else -1.0
		if v >= 0.0 and v > BRIDGE[0] + 2.0 and v < BRIDGE[1] - 12.0 and int(v - BRIDGE[0] - 4.0) % 14 == 0:
			for o in [[0.0, 1.0], [0.0, 0.8], [-3.0, 0.9], [-4.0, 0.75], [3.0, 0.8], [0.0, 0.6]]:      # طريق الانطلاق يمر تحت الجسر: الدعامة وقوسها يقفان خارجه
				var off: float = o[0]
				var f := Transform3D(Basis(Vector3.UP, yaw_of(d, s + off)) * Basis.from_scale(Vector3(1.0, 1.0, o[1])), _p0(d, s + off, 0.0, -0.06 - absf(sin(d.bank_at(s + off))) * 6.6))      # رأسه تحت أخفض طرف للطريق المائل
				if _pier_ok(d, f, floorf(s / L) * L):
					piers.append(f)
					break
		if v >= 0.0 and _in(TRESTLE, s, -1.0) and int(v) % 8 == 0:
			var f2 := Transform3D(d.frame(s).basis, _p0(d, s, 0.0, -0.1))      # يميل مع السكة
			bents.append(f2)
		if s >= TrackData.BR and is_sky(s) and int(fposmod(s, TrackData.BR)) % 12 == 6 and d.solid_at(s, 0.0):
			var top := _p(d, s, 0.0, -2.6)
			cols.append(Transform3D(Basis(Vector3.UP, s).scaled(Vector3(0.75, (top.y - LAVA_Y + 2.0) / 9.8, 1.0)), Vector3(top.x, LAVA_Y - 2.0, top.z)))
		s += 1.0
	ValleyKit.many("v_pier", piers, node, "volc", true)
	ValleyKit.many("v_trestle", bents, node, "volc", true)
	ValleyKit.many("v_cliff_a", cols, node, "volc", true)
	# عوارض طولية تحت السكة المعلقة
	var beams: Array = []
	s = ceilf(s0 / 4.0) * 4.0
	while s < s1:
		if _in(TRESTLE, s, 1.0) and s < TrackData.BR:
			for x in TrackData.COLX:
				if d.solid_at(s + 2.0, x):
					for dx in [-0.9, 0.9]:
						beams.append(ValleyArt._strut(_p(d, s, x + dx, -0.12), _p(d, s + 4.0, x + dx, -0.12), 0.20))
		s += 4.0
	ValleyKit.many("pole", beams, node, "volc_wood", true)


static func _pier_ok(d: TrackData, f: Transform3D, base: float) -> bool:
	for i in range(24):
		var p := f * Vector3(-7.0 + 2.0 * (i % 8), 0, [0.0, -11.2, -14.0][i / 8])
		var q := 30.0
		while q < 92.0:
			var c := d.center(base + q)
			if (c.x - p.x) * (c.x - p.x) + (c.z - p.z) * (c.z - p.z) < 58.0:
				return false
			q += 2.0
	return true


static func _pit_walls(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := ValleyArt._st()
	var lv := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for p in d.pits:
		if float(p.s0) < s0 or float(p.s0) >= s1 or _in(TRESTLE, p.s0):
			continue
		var hw := d.half_w(p.s0)
		var wide := float(p.s1) - float(p.s0) > 15.0
		for col in range(3):
			if (int(p.mask) & (1 << col)) == 0:
				continue
			var x0 := maxf(TrackData.COLX[col] - 2.0, -hw)
			var x1 := minf(TrackData.COLX[col] + 2.0, hw)
			var a := floorf(float(p.s0) / 2.0) * 2.0
			var b := ceilf(float(p.s1) / 2.0) * 2.0
			while a < p.s1 and d.solid_at(a + 1.0, TrackData.COLX[col]):
				a += 2.0
			while b > a and d.solid_at(b - 1.0, TrackData.COLX[col]):
				b -= 2.0
			var edges := [[[a, x0], [a, x1]], [[b, x1], [b, x0]]]
			var ea := a
			while ea < b - 0.01:      # الجانب يتبع انحناء الطريق وميله
				var eb := minf(ea + 2.0, b)
				if col > 0 and (int(p.mask) & (1 << (col - 1))) == 0:
					edges.append([[eb, x0], [ea, x0]])
				if col < 2 and (int(p.mask) & (1 << (col + 1))) == 0:
					edges.append([[ea, x1], [eb, x1]])
				ea = eb
			var deep := -7.0 if wide else -1.7
			for e in edges:
				var q0 := _p(d, e[0][0], e[0][1], 0.02)
				var q1 := _p(d, e[1][0], e[1][1], 0.02)
				if d.base_h(a, TrackData.COLX[col]) > 1.0 and not wide:
					continue
				var dn := Vector3(0, deep, 0)
				for tri in [[q0, q1, q1 + dn], [q0, q1 + dn, q0 + dn]]:
					for v in tri:
						st.set_color(Color(0.46, 0.32, 0.40) if v == q0 or v == q1 else Color(0.52, 0.16, 0.06))
						st.add_vertex(v)
			# حمم في قاع الحفرة (إلا فوق الهاوية المفتوحة)
			if not is_sky(p.s0) and not wide:
				var s := a
				while s < b - 0.01:
					var sn := minf(s + 2.0, b)
					ValleyArt._quad(lv, [_p(d, s, x0, -1.25), _p(d, s, x1, -1.25), _p(d, sn, x1, -1.25), _p(d, sn, x0, -1.25)], [Vector2(x0, s), Vector2(x1, s), Vector2(x1, sn), Vector2(x0, sn)], z)
					s = sn
	ValleyArt._commit(node, st, _rock_mat())
	ValleyArt._commit(node, lv, lava_mat(), false, false)


## فجوة القفز الكبرى: نهر حمم يعبر تحت الطريق ويسقط في الفوهة.
static func _lava_gap(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	for l in d.launches:
		if l.s < s0 or l.s >= s1:
			continue
		var a: float = float(l.s) + 1.5
		var b: float = l.g1
		var st := ValleyArt._st()
		var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		var y := d.road_y(b + 1.0) - 3.4
		for i in range(4):
			var x0 := lerpf(-26.0, 8.0, i / 4.0)
			var x1 := lerpf(-26.0, 8.0, (i + 1) / 4.0)
			var v := []
			var uv := []
			for q in [[a - 1.0, x0], [a - 1.0, x1], [b + 1.0, x1], [b + 1.0, x0]]:
				var p := d.center(q[0]) + d.right_flat(q[0]) * float(q[1])
				p.y = y
				v.append(p)
				uv.append(Vector2(q[1] * 1.0, q[0]))
			ValleyArt._quad(st, v, uv, z)
		ValleyArt._commit(node, st, lava_mat(), false, false)
		var m := 0.5 * (a + b)
		var pf := d.center(m) + d.right_flat(m) * 8.4
		pf.y = LAVA_Y
		_fall(node, pf, ValleyArt._face(d, m, 1.0) + PI, b - a + 1.0, y - LAVA_Y, 1.4)


static func _fall(node: Node3D, base: Vector3, yaw: float, w: float, h: float, bulge := 1.4) -> void:
	var st := ValleyArt._st()
	var b := Basis(Vector3.UP, yaw)
	for j in range(6):
		for i in range(4):
			var v := []
			var uv := []
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a := float(q[0]) / 4.0
				var t := float(q[1]) / 6.0
				v.append(base + b * Vector3((a - 0.5) * w * (1.0 + 0.12 * t), h * (1.0 - t), bulge * (1.0 - pow(1.0 - minf(t * 2.0, 1.0), 2.0)) - bulge * 0.4 * pow(absf(a * 2.0 - 1.0), 2.0)))
				uv.append(Vector2(a, t))
			ValleyArt._quad(st, v, uv, [Vector2(w, h), Vector2(w, h), Vector2(w, h), Vector2(w, h)])
	ValleyArt._commit(node, st, lava_mat("fall"), false, false)


## حافة حجرية على امتداد الممشى العلوي وأعمدة تسند جداره.
static func _ledge_trim(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var bars: Array = []
	for f in d.forks:
		var sg := -1.0 if int(f.high_col) == 0 else 1.0
		var cx: float = TrackData.COLX[int(f.high_col)]
		var s := ceilf(maxf(s0, float(f.s0)) / 2.0) * 2.0
		while s < minf(s1, float(f.s1)):
			var h := d.deck_h(s, cx)
			var h2 := d.deck_h(s + 2.0, cx)
			if minf(h, h2) > 0.5 and d.solid_at(s + 0.1, cx) and d.solid_at(s + 1.9, cx):
				bars.append(ValleyArt._strut(_p0(d, s - 0.06, sg * 1.95, h - 0.14), _p0(d, s + 2.06, sg * 1.95, h2 - 0.14), 0.24))
				if int(s) % 4 == 0:
					bars.append(ValleyArt._strut(_p0(d, s, sg * 1.86, -0.1), _p0(d, s, sg * 1.86, h - 0.1), 0.34))
			s += 2.0
	ValleyKit.many("pole", bars, node, "volc_stone", true)


# ------------------------------------------------------------------ مدّ الحمم في الشارع المنخفض
static func _floods(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	for q in range(VolcTrack.LAPS):
		var a := q * L + float(VolcTrack.FLOOD[0])
		var b := q * L + float(VolcTrack.FLOOD[1])
		if a >= s1 or b <= s0:
			continue
		var st := ValleyArt._st()
		var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		var s := maxf(a - 2.0, s0)
		while s < minf(b + 2.0, s1) - 0.01:
			var sn := minf(s + 4.0, minf(b + 2.0, s1))
			var xs := [-6.4, -2.0, 2.02]
			for k in range(2):
				ValleyArt._quad(st, [_p0(d, s, xs[k]), _p0(d, s, xs[k + 1]), _p0(d, sn, xs[k + 1]), _p0(d, sn, xs[k])], [Vector2(xs[k], s), Vector2(xs[k + 1], s), Vector2(xs[k + 1], sn), Vector2(xs[k], sn)], z)
			s = sn
		var mi := ValleyArt._commit(node, st, lava_mat("flood"), false, false)
		if mi:
			mi.position.y = -1.0
			tv.flood_nodes.append({"n": mi, "lap": q})


# ------------------------------------------------------------------ المنجم
static func _cave(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var base := floorf(s0 / L) * L
	if s0 >= TrackData.BR or s1 <= base + CAVE[0] or s0 >= base + CAVE[1]:
		return
	var a := maxf(s0, base + CAVE[0])
	var b := minf(s1, base + CAVE[1])
	var st := ValleyArt._st()
	var n := 16
	var pt := func(s: float, k: int) -> Array:
		var an := lerpf(-0.10, PI + 0.10, float(k) / n)
		var ca := cos(an)
		var sa := sin(an)
		var v := u(s)
		var ch := vn(v * 0.23 + 11.0, an * 2.1) * 1.4 + vn(v * 0.7, an * 5.0 + 40.0) * 0.8
		var r := 1.0 + (ch - 1.0) * 0.14
		var x := signf(ca) * pow(absf(ca), 0.62) * 8.6 * maxf(r, 0.92)
		var p := d.center(s) + d.lateral(s, x) + Vector3(0, d.base_h(s, 0.0) + pow(maxf(sa, 0.0), 0.72) * 9.2 * r - 0.35, 0)
		var c := Color(0.17, 0.11, 0.17).lerp(Color(0.44, 0.29, 0.30), clampf(ch * 0.7 - 0.25, 0.0, 1.0))
		var gl := pow(maxf(sin(v * TAU / 13.0), 0.0), 4.0)      # قرب المشاعل أدفأ
		c = c.lerp(Color(0.80, 0.36, 0.14), gl * 0.42 * (1.0 - 0.5 * sa))
		return [p, c]
	var s := a
	var hole := d.side_room(a, -1.0) < 90.0 or d.side_room(b, -1.0) < 90.0 or d.side_room(a, 1.0) < 90.0 or d.side_room(b, 1.0) < 90.0
	while s < b - 0.01:
		var sn := minf(s + 2.0, b)
		for k in range(n):
			var A: Array = pt.call(s, k)
			var B: Array = pt.call(sn, k)
			var C: Array = pt.call(sn, k + 1)
			var D: Array = pt.call(s, k + 1)
			if hole and (d.on_branch(A[0]) or d.on_branch(B[0]) or d.on_branch(C[0]) or d.on_branch(D[0])):      # السكة القديمة تخرج من هنا
				continue
			for tri in [[A, C, B], [A, D, C]]:
				var nn: Vector3 = ((tri[1][0] - tri[0][0]) as Vector3).cross(tri[2][0] - tri[0][0]).normalized()
				if nn.dot(d.center(s) + Vector3(0, 3.0, 0) - tri[0][0]) < 0.0:
					nn = -nn
				for v in tri:
					st.set_normal(nn)
					st.set_color(v[1])
					st.add_vertex(v[0])
		s = sn
	if not _m.has("c"):
		var m: ShaderMaterial = _rock_mat().duplicate()
		m.set_shader_parameter("emit", 0.30)
		_m["c"] = m
	ValleyArt._commit(node, st, _m["c"], true, false)
	# إطارات خشبية تسند السقف
	var fr: Array = []
	s = ceilf(a / 9.0) * 9.0
	while s < b:
		for q in [[-6.9, -0.3, -6.3, 7.2], [6.9, -0.3, 6.3, 7.2], [-6.9, 7.1, 6.9, 7.1], [-6.4, 5.4, -4.2, 7.1], [6.4, 5.4, 4.2, 7.1]]:
			if hole and (d.on_branch(_p0(d, s, q[0], maxf(q[1], 0.5)), 0.2) or d.on_branch(_p0(d, s, q[2], q[3]), 0.2)):
				continue
			fr.append(ValleyArt._strut(_p0(d, s, q[2], q[3]), _p0(d, s, q[0], q[1]), 0.30))
		s += 9.0
	ValleyKit.many("pole", fr, node, "volc_wood", true)
	_cave_props(tv, node, a, b)


## أثاث المنجم: فوانيس، عروق ذهب، أكوام خام، هوابط، عربات متوقفة وصناديق.
static func _cave_props(tv: TrackView, node: Node3D, a: float, b: float) -> void:
	var d := tv.data
	var P := {"v_lamp": [], "v_ore": [], "v_stal": [], "v_vein": [], "v_rock_c": [], "v_cart": []}
	var glow: Array = []
	var pool: Array = []
	var s := ceilf(a / 9.0) * 9.0
	while s < b:      # فانوسان في كل إطار خشبي
		if u(s) > CAVE[0] + 3.0 and u(s) < CAVE[1] - 3.0:
			for sd in [-1.0, 1.0]:
				var p := _p0(d, s, sd * 2.6, 7.0)
				P["v_lamp"].append(Transform3D(Basis(Vector3.UP, s), p))
				glow.append(Transform3D(Basis.from_scale(Vector3.ONE * 3.4), p + Vector3(0, -1.4, 0)))
			pool.append(Transform3D(d.frame(s).basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(11.0, 7.0, 1.0)), _p(d, s, 0.0, 0.14)))
		s += 9.0
	s = ceilf(a / 3.0) * 3.0
	while s < b:
		var v := u(s)
		if v > CAVE[0] + 3.5 and v < CAVE[1] - 3.5:
			for sd in [-1.0, 1.0]:
				var h := hash1(v, sd * 3.0)
				var yw := ValleyArt._face(d, s, sd)
				var an := 0.30 if sd > 0.0 else PI - 0.30
				var wx := 8.45 * maxf(1.0 + (vn(v * 0.23 + 11.0, an * 2.1) * 1.4 + vn(v * 0.7, an * 5.0 + 40.0) * 0.8 - 1.0) * 0.14, 0.92)      # موضع الجدار هنا
				var k := int(v / 3.0 + (1.0 if sd > 0.0 else 0.0)) % 6
				match k:
					0:
						P["v_vein"].append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3.ONE * (0.92 + 0.2 * h)), _p0(d, s, sd * wx, -0.2)))
					2:
						P["v_ore"].append(Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3.ONE * (0.8 + 0.3 * h)), _p0(d, s, sd * 7.25, -0.1)))
					3:
						P["v_stal"].append(Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3.ONE * (0.8 + 0.4 * h)), _p0(d, s, sd * (4.0 + h), 8.0)))
					4:
						if h > 0.5:
							P["v_cart"].append(Transform3D(Basis(Vector3.UP, yaw_of(d, s) + (h - 0.5) * 0.8), _p0(d, s, sd * 7.3, 0.0)))
							P["v_ore"].append(Transform3D(Basis(Vector3.UP, h * 9.0).scaled(Vector3.ONE * 0.52), _p0(d, s, sd * 7.3, 0.78)))
						else:
							P["v_vein"].append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3.ONE * 0.8), _p0(d, s, sd * wx, 0.3)))
					_:
						P["v_rock_c"].append(Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3.ONE * (0.7 + 0.5 * h)), _p0(d, s, sd * 7.5, -0.15)))
		s += 3.0
	for k in P.keys():
		P[k] = P[k].filter(func(x: Transform3D): return not d.on_branch(x.origin, 1.2, 5.0))
		ValleyKit.many(k, P[k], node, "volc" if k in ["v_lamp", "v_cart"] else "volc_cave", false, 56.0)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	tv._mmi(q, glow, [], SnowArt._glow_mat("vt", Color(1.0, 0.52, 0.16, 0.62), true), node, false)
	tv._mmi(q, pool, [], SnowArt._glow_mat("vp", Color(1.0, 0.42, 0.12, 0.42), false), node, false)


static func _rails(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var ties: Array = []
	var st := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var top := Color(0.66, 0.62, 0.74)
	var sid := Color(0.30, 0.28, 0.36)
	var any := false
	var s := s0
	while s < s1 - 0.01:
		var sn := minf(s + 1.0, s1)
		var sm := 0.5 * (s + sn)
		if d.is_ride(sm):
			for i in range(3):
				var x: float = TrackData.COLX[i] if s < TrackData.BR else [-2.8, 0.0, 2.8][i]
				if not d.solid_at(sm, x):
					continue
				any = true
				ties.append(Transform3D(d.frame(sm).basis * Basis(Vector3.UP, (hash1(sm, x) - 0.5) * 0.10), _p(d, sm, x, 0.02)))
				for e in [-0.72, 0.72]:      # قضيب متصل: وجه علوي وجانبان
					var a: float = x + e - 0.09
					var b: float = x + e + 0.09
					ValleyArt._quad(st, [_p(d, s, a, 0.33), _p(d, s, b, 0.33), _p(d, sn, b, 0.33), _p(d, sn, a, 0.33)], z, z, top)
					ValleyArt._quad(st, [_p(d, s, a, 0.10), _p(d, s, a, 0.33), _p(d, sn, a, 0.33), _p(d, sn, a, 0.10)], z, z, sid)
					ValleyArt._quad(st, [_p(d, s, b, 0.33), _p(d, s, b, 0.10), _p(d, sn, b, 0.10), _p(d, sn, b, 0.33)], z, z, sid)
		s = sn
	if any:
		ValleyArt._commit(node, st, _rock_mat())
		ValleyKit.many("v_tie", ties, node, "volc", false, 90.0)


# ------------------------------------------------------------------ توزيع الصخور والأشجار (نفسه في كل لفة)
const SW := {"v_rock_a": 4.0, "v_rock_b": 5.0, "v_tree": 3.4, "v_spikes": 4.2}


static func _add(b: Dictionary, k: String, xf: Transform3D, room := 7.6) -> void:
	if ValleyTerrain.sample(xf.origin, 1) < room or xf.origin.y < LAVA_Y - 0.6:
		return
	if not b.has(k):
		b[k] = []
	b[k].append(xf)


static func _side(d: TrackData, rng: RandomNumberGenerator, s: float, sd: float, ax: float, scl: float, sink := 0.2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(scl, scl * rng.randf_range(0.92, 1.1), scl)), _g(d, s, sd * ax, -sink))


static func _scatter(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var rng := RandomNumberGenerator.new()
	rng.seed = 7700 + int(u(s0) if s0 < TrackData.BR else s0) * 13
	var dn := clampf(tv.density, 0.35, 1.0)
	var b := {}
	for sd in [-1.0, 1.0]:
		var s := s0 + rng.randf() * 3.0
		while s < s1:
			var hw := d.half_w(s)
			if not _in(CAVE, s, 3.0) and not is_sky(s):
				var r := rng.randf()
				if r < 0.62:
					_add(b, "v_rock_c", _side(d, rng, s, sd, hw + rng.randf_range(2.4, 5.0), rng.randf_range(0.7, 1.2)), hw + 1.8)
				elif r < 0.84:
					_add(b, "v_spikes", _side(d, rng, s, sd, hw + rng.randf_range(4.2, 7.0), rng.randf_range(0.7, 1.1)))
				else:
					_add(b, "v_rock_a", _side(d, rng, s, sd, hw + rng.randf_range(4.0, 7.0), rng.randf_range(0.8, 1.2)))
			s += rng.randf_range(3.6, 7.0) / dn
		s = s0 + rng.randf_range(0.0, 6.0)
		while s < s1:
			if not _in(CAVE, s, 6.0):
				var ax := rng.randf_range(12.0, 26.0)
				_add(b, ["v_tree", "v_spikes", "v_rock_b", "v_tree"][rng.randi() % 4], _side(d, rng, s, sd, ax, rng.randf_range(0.95, 1.6), 0.3), 10.0)
			s += rng.randf_range(7.0, 13.0) / dn
	for k in b.keys():
		ValleyKit.many(k, b[k], node, "volc", k in ["v_rock_a", "v_rock_b"], 80.0 if k in ["v_rock_c", "v_spikes"] else 120.0)
	var cs: Array = []
	for k in SW.keys():
		for xf in b.get(k, []):
			var w: float = float(SW[k]) * (xf as Transform3D).basis.get_scale().x
			cs.append(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(w, w, 1.0)), (xf as Transform3D).origin + Vector3(0, 0.42, 0)))
	if not cs.is_empty():
		var cq := QuadMesh.new()
		cq.size = Vector2.ONE
		tv._mmi(cq, cs, [], WaterfallArt.shadow_mat(), node, false)


static func _edges(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var rail: Array = []
	var s := ceilf(s0 / 4.0) * 4.0
	while s < s1:
		var sm := s + 2.0
		for sd in [-1.0, 1.0]:
			if d.side_room(sm, sd) < 0.6 or _in(CAVE, sm, 4.0) or _in(TRESTLE, sm, 2.0) or (s >= TrackData.BR and s + 4.0 > s1 + 0.1) or not d.solid_at(sm, sd * 4.0) or not d.solid_at(s + 0.5, sd * 4.0) or not d.solid_at(s + 3.5, sd * 4.0):
				continue
			var v := u(s) if s < TrackData.BR else -1.0
			var cv := d.curve_at(sm)
			if is_sky(sm) or (v > 118.0 and v < 332.0 and sd > 0.0) or absf(cv) > 0.012 and signf(cv) != sd or v >= 0.0 and v < 22.0 or s >= TrackData.BR and TrackData.br_of(s) == 0 and sd < 0.0:
				var ex := SnowArt._edge_xf(d, s, sd, 0.42)
				var shut := false
				for e in [-2.0, 0.0, 2.0]:      # لا سور يقطع مدخل طريق أو مخرجه
					var ep: Vector3 = ex * Vector3(e, 0, 0)
					shut = shut or absf(d.other_deck(ep, sm, 0.1) - ep.y) < 1.6
				if not shut:
					rail.append(ex)
		s += 4.0
	ValleyKit.many("v_railing", rail, node, "volc", true, 100.0)


# ------------------------------------------------------------------ معالم
static func _landmarks(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var br := s0 >= TrackData.BR
	var base := 0.0 if br else floorf(s0 / L) * L
	var inr := func(v: float) -> bool: return not br and base + v >= s0 and base + v < s1
	# مشاعل بوهج، على الجانبين بالتناوب
	var tor: Array = []
	var gl: Array = []
	var pool: Array = []
	var s := ceilf(s0 / 14.0) * 14.0
	while s < s1:
		var sd := 1.0 if int(s / 14.0) % 2 == 0 else -1.0
		var lit := br or not _in(TRESTLE, s, 2.0) and not (u(s) > 548.0 and u(s) < 600.0)
		if lit and d.side_room(s, sd) > 3.0:
			var off := d.half_w(s) + (1.0 if is_sky(s) else 1.7 if not _in(CAVE, s, 2.0) else 1.3)
			var p := _p(d, s, sd * off) if is_sky(s) or _in(CAVE, s, 2.0) else _g(d, s, sd * off)
			if not (is_sky(s) and not d.solid_at(s, sd * 4.0)) and absf(d.other_deck(p, s, 0.6) - p.y) > 2.0:
				tor.append(Transform3D(Basis(Vector3.UP, s).scaled(Vector3.ONE * 0.9), p))
				gl.append(Transform3D(Basis.from_scale(Vector3.ONE * 5.0), p + Vector3(0, 3.2, 0)))
				if not is_sky(s):
					pool.append(Transform3D(d.frame(s).basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(9.0, 10.0, 1.0)), _p(d, s, sd * (d.half_w(s) - 1.6), 0.13)))
		s += 14.0
	ValleyKit.many("v_torch", tor, node, "volc", false, 110.0)
	var q1 := QuadMesh.new()
	q1.size = Vector2.ONE
	tv._mmi(q1, gl, [], SnowArt._glow_mat("vt", Color(1.0, 0.52, 0.16, 0.62), true), node, false)
	tv._mmi(q1, pool, [], SnowArt._glow_mat("vp", Color(1.0, 0.42, 0.12, 0.42), false), node, false)
	# رايات
	var ban: Array = []
	for v in [6.0, 24.0, 96.0, 110.0, 230.0, 300.0, 344.0, 414.0, 436.0, 600.0]:
		if inr.call(v):
			for sd in [-1.0, 1.0]:
				if d.side_room(base + v, sd) > 4.0:
					ban.append(Transform3D(Basis(Vector3.UP, yaw_of(d, base + v) + (0.0 if sd < 0.0 else PI)), _g(d, base + v, sd * 7.8)))
	ValleyKit.many("v_banner", ban, node, "volc", true, 140.0)
	# جدران صخرية خارج الحافة، وشلالات حمم بينها
	var cl := {"v_cliff_a": [], "v_cliff_b": [], "v_cliff_c": []}
	s = ceilf(s0 / 7.0) * 7.0
	while s < s1:
		var v := u(s) if not br else -1.0
		for sd in [-1.0, 1.0]:
			var on: bool = (v > 126.0 and v < 312.0 and sd < 0.0) or (v >= 0.0 and v < 104.0 and sd < 0.0) or (v > 548.0 and v < 600.0 and sd < 0.0) or (v > 416.0 and v < 440.0 and sd > 0.0) or (br and TrackData.br_of(s) == 0 and sd > 0.0 and fposmod(s, TrackData.BR) > 44.0 and fposmod(s, TrackData.BR) < 88.0)
			if not on:
				continue
			var h := hash1(v, sd)
			var nf := false
			for f in FALLS:
				if f[1] == sd and absf(f[0] - v) < 7.0:
					nf = true
			var x := d.half_w(s) + (9.0 if v < 104.0 and v >= 0.0 else 7.6) + h * 1.6 + (2.2 if nf else 0.0)
			var p := _g(d, s, sd * x, -1.4)
			if ValleyTerrain.sample(p, 1) < x - 2.2 or absf(ValleyTerrain.sample(p, 2)) >= TrackData.BR and not br or (h < 0.10 and not nf):
				continue
			if v >= 0.0 and v < 104.0 and absf(v - 60.0) < 15.0:      # لا جرف يخترق الجسر العابر
				continue
			var k: String = ["v_cliff_a", "v_cliff_c", "v_cliff_b", "v_cliff_c"][int(s / 7.0) % 4]
			cl[k].append(Transform3D(Basis(Vector3.UP, ValleyArt._face(d, s, sd) + (h - 0.5) * 0.3).scaled(Vector3(1.0, 0.72 + 0.32 * h, 1.0)), p))
		s += 7.0
	for f in FALLS:
		if inr.call(f[0]):
			if ValleyTerrain.sample(_p(d, base + f[0], f[1] * 15.0), 1) < 12.0:      # لا شلال بلا جرف خلفه
				continue
			for q in [-0.30, 0.30]:
				var bp := _g(d, base + f[0] + float(q) * f[2], f[1] * 17.6, -1.6)
				cl["v_cliff_a"].append(Transform3D(Basis(Vector3.UP, ValleyArt._face(d, base + f[0], f[1])).scaled(Vector3(1.0, 1.22, 1.0)), bp))
			_fall(node, _g(d, base + f[0], f[1] * 13.8, -0.4), ValleyArt._face(d, base + f[0], f[1]), f[2], 10.0, 1.8)
			var pq := _g(d, base + f[0], f[1] * 11.4, 0.0)
			gl.append(Transform3D(Basis.from_scale(Vector3.ONE * 9.0), pq))
	for k in cl.keys():
		ValleyKit.many(k, cl[k], node, "volc", tv.density > 0.8, 110.0)
	# الأقواس الحجرية، وضلوع الكائن المتحجر، ومدخلا المنجم
	for v in ARCHES:
		if inr.call(v):
			ValleyKit.node("v_arch", Transform3D(Basis(Vector3.UP, yaw_of(d, base + v)), _p0(d, base + v, 0.0, 0.1)), node, "volc")
	for v in [206.0, 214.0, 222.0, 230.0]:
		if inr.call(v) and minf(d.side_room(base + v, -1.0), d.side_room(base + v, 1.0)) > 2.0:      # لا تقف ساق الضلع وسط الطريق البديل
			ValleyKit.node("v_ribs", Transform3D(Basis(Vector3.UP, yaw_of(d, base + v)).scaled(Vector3.ONE * (0.92 + 0.05 * hash1(v, 1.0))), _p0(d, base + v, 0.0, 0.0)), node, "volc")
	for e in [[CAVE[0], 1.0], [CAVE[1], -1.0]]:
		if inr.call(e[0]):
			var es: float = base + e[0]
			ValleyKit.node("v_arch", Transform3D(Basis(Vector3.UP, yaw_of(d, es) + (0.0 if e[1] > 0.0 else PI)), _p0(d, es, 0.0, 0.1)), node, "volc")
			var w: Array = []
			for q in [15.0, 21.5, 28.0, 35.0]:
				for sd in [-1.0, 1.0]:
					var pw: Vector3 = _p0(d, es, sd * float(q), -1.0) + d.forward(es) * (2.0 + float(q) * 0.07) * float(e[1])
					if ValleyTerrain.sample(pw, 1) > 10.5:
						w.append(Transform3D(Basis(Vector3.UP, yaw_of(d, es) + (0.0 if e[1] > 0.0 else PI)), pw))
			ValleyKit.many("v_cliff_c", w.filter(func(x2): return hash1(x2.origin.x, x2.origin.z) < 0.6), node, "volc", false, 110.0)
			ValleyKit.many("v_cliff_b", w.filter(func(x2): return hash1(x2.origin.x, x2.origin.z) >= 0.6), node, "volc", false, 110.0)
	# لافتات المنعطفات
	s = ceilf(s0 / 9.0) * 9.0
	while s < s1:
		var tn := d.curve_at(s)
		if absf(tn) > 0.016 and not _in(CAVE, s, 6.0) and not is_sky(s) and (br or not (u(s) > 200.0 and u(s) < 260.0)):
			var side := -signf(tn)
			if d.side_room(s, side) > 2.5:
				ValleyKit.node("arrow_r" if tn > 0.0 else "arrow_l", Transform3D(Basis(Vector3.UP, yaw_of(d, s) - side * 0.35), _g(d, s, side * (d.half_w(s) + 1.9), 0.0)), node, "volc_sign")
		s += 9.0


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
					f.basis = f.basis * Basis.from_scale(Vector3(ln / n / 4.0, 1.34 if o.type == "vine" and d.is_ride(so) else 1.0, 1.0))      # فوق السكة: أعلى من حافة العربة
					var pc := ValleyKit.node("v_log" if o.type == "log" else "v_beam", f, node, "volc" if o.type == "log" else "volc|near")
					if o.type == "vine":
						pc.mesh = ValleyKit.beam("v_beam", i == 0, i == n - 1)
			"crate":
				var f2 := tv._frame_xf(so, o.x, 0.0)
				f2.basis = f2.basis * Basis(Vector3.UP, (hash1(so, 1.0) - 0.5) * 0.6) * Basis.from_scale(Vector3.ONE * 1.16)
				tv.crate_nodes[tv.crate_key(o)] = [ValleyKit.node("crate", f2, node, "volc_wood")]
			"roller":
				var rn := Node3D.new()
				rn.transform = tv._frame_xf(so, o.cx, 0.0)
				node.add_child(rn)
				var mi := ValleyKit.node("v_ball", Transform3D(Basis(), Vector3(0, 0.97, 0)), rn, "volc")
				mi.mesh = ValleyKit.boulder(1.02, Color("5a4148"), Color("7a4a3c"), Color("ff7a1a"))
				ValleyKit.ground_shadow(rn, 1.02)
				tv.roller_nodes.append({"node": rn, "o": o, "ball": mi})
			"meteor":
				var g := Node3D.new()
				var gf := d.frame(so)
				gf.origin = _p(d, so, o.x, 0.12)
				g.transform = gf
				node.add_child(g)
				var ring := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2.ONE * 3.9
				ring.mesh = qm
				ring.material_override = _target_mat()
				ring.rotation.x = -PI * 0.5
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				g.add_child(ring)
				var rk := ValleyKit.node("v_ball", Transform3D(Basis.from_scale(Vector3.ONE * 1.15), Vector3(0, 40, 0)), g, "volc")
				rk.mesh = ValleyKit.boulder(1.02, Color("5a4148"), Color("7a4a3c"), Color("ff7a1a"))
				var tr := MeshInstance3D.new()
				var tq := QuadMesh.new()
				tq.size = Vector2(2.2, 9.0)
				tr.mesh = tq
				tr.material_override = SnowArt._glow_mat("mt", Color(1.0, 0.45, 0.10, 0.75), false)
				tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				g.add_child(tr)
				tv.meteors.append({"o": o, "ring": ring, "rock": rk, "trail": tr, "root": g, "boom": false})
			"hammer":
				if o.px < 0.0:
					ValleyKit.node("v_gantry", tv._frame_xf(so, 0.0, 0.0), node, "volc")
				var pv := Node3D.new()
				pv.transform = tv._frame_xf(so, o.px, o.pivot_y)
				node.add_child(pv)
				ValleyKit.node("v_iron", Transform3D(Basis(), Vector3(0, -float(o.len), 0)), pv, "volc")
				tv.hammer_pivots.append({"node": pv, "o": o})
	for p in d.pads:
		if p.s >= s0 and p.s < s1:
			var pf := tv._frame_xf(p.s, p.x, 0.0)
			pf.basis = pf.basis * Basis(Vector3.UP, PI)
			ValleyKit.node("pad", pf, node, "pad", false)
	var base := floorf(s0 / L) * L
	if s0 < TrackData.BR and base + 26.0 >= s0 and base + 26.0 < s1:
		ValleyKit.node("v_gate", tv._frame_xf(base + 26.0, 0.0, 0.0), node, "volc")


static func _target_mat() -> StandardMaterial3D:
	if not _m.has("tg"):
		var im := Image.create(96, 96, false, Image.FORMAT_RGBA8)
		for y in range(96):
			for x in range(96):
				var r := Vector2(x - 47.5, y - 47.5).length() / 47.5
				var a := smoothstep(0.98, 0.93, r) * smoothstep(0.74, 0.79, r) + smoothstep(0.40, 0.36, r) * smoothstep(0.20, 0.25, r) + 0.28 * smoothstep(0.95, 0.80, r)
				im.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = ImageTexture.create_from_image(im)
		m.albedo_color = Color(1.0, 0.20, 0.08, 0.95)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_m["tg"] = m
	return _m["tg"]


# ------------------------------------------------------------------ البعيد
static func build_far(tv: TrackView) -> void:
	var d := tv.data
	var far := Node3D.new()
	far.name = "Far"
	tv.add_child(far)
	tv.far_nodes = far
	var pm := PlaneMesh.new()
	pm.size = Vector2(760, 760)
	var pl := MeshInstance3D.new()
	pl.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color("4a2a4c")
	pl.material_override = gm
	pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pl.extra_cull_margin = 4096.0
	far.add_child(pl)
	tv.art_plane = pl
	# بحيرات الحمم: لوح واحد يظهر حيث تنخفض الأرض عنه
	var st := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var x := -150.0
	while x < 170.0:
		var zz := -160.0
		while zz < 110.0:
			ValleyArt._quad(st, [Vector3(x, LAVA_Y, zz), Vector3(x + 10, LAVA_Y, zz), Vector3(x + 10, LAVA_Y, zz + 10), Vector3(x, LAVA_Y, zz + 10)], [Vector2(x, zz), Vector2(x + 10, zz), Vector2(x + 10, zz + 10), Vector2(x, zz + 10)], z)
			zz += 10.0
		x += 10.0
	ValleyArt._commit(far, st, lava_mat(), false, false)
	ValleyKit.node("v_volcano", Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3.ONE * 1.25), Vector3(40, -4, -330)), far, "volc_far", false)
	ValleyKit.node("v_volcano", Transform3D(Basis(Vector3.UP, 2.6).scaled(Vector3.ONE * 0.62), Vector3(-280, -6, 90)), far, "volc_far", false)
	ValleyKit.node("v_volcano", Transform3D(Basis(Vector3.UP, 4.4).scaled(Vector3.ONE * 0.55), Vector3(300, -6, 60)), far, "volc_far", false)
	ValleyTerrain.build(tv, far)
	# جمر متطاير حول اللاعب
	var em := CPUParticles3D.new()
	em.amount = int(70 * clampf(tv.density, 0.4, 1.0))
	em.lifetime = 4.0
	em.preprocess = 4.0
	em.local_coords = false
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	em.emission_box_extents = Vector3(17, 4, 26)
	em.direction = Vector3(0.3, 1.0, 0.1)
	em.spread = 35.0
	em.gravity = Vector3(0.2, 0.5, 0)
	em.initial_velocity_min = 0.5
	em.initial_velocity_max = 1.8
	em.scale_amount_min = 0.4
	em.scale_amount_max = 1.2
	var fq := QuadMesh.new()
	fq.size = Vector2(0.13, 0.13)
	var fm: StandardMaterial3D = SnowArt._glow_mat("vem", Color(1.0, 0.55, 0.15, 1.0), true)
	fq.material = fm
	em.mesh = fq
	em.extra_cull_margin = 200.0
	far.add_child(em)
	tv.set_meta("leaves", em)
	# عمود دخان ونار فوق الفوهة الكبيرة
	var sm := CPUParticles3D.new()
	sm.amount = 26
	sm.lifetime = 9.0
	sm.preprocess = 9.0
	sm.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sm.emission_sphere_radius = 14.0
	sm.direction = Vector3(0.25, 1, 0)
	sm.spread = 16.0
	sm.gravity = Vector3(0.8, 0.6, 0)
	sm.initial_velocity_min = 7.0
	sm.initial_velocity_max = 12.0
	sm.scale_amount_min = 26.0
	sm.scale_amount_max = 52.0
	var sq := AbilityFx.quad("soft", false)
	var sqm: StandardMaterial3D = (sq.material as StandardMaterial3D).duplicate()
	var gt := GradientTexture2D.new()      # قرص ناعم ينتهي إلى الصفر تمامًا قبل حافة اللوح
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.96, 0.5)
	gt.width = 128
	gt.height = 128
	var gg := Gradient.new()
	gg.set_color(0, Color(1, 1, 1, 0.9))
	gg.set_color(1, Color(1, 1, 1, 0))
	gg.add_point(0.55, Color(1, 1, 1, 0.5))
	gt.gradient = gg
	sqm.albedo_texture = gt
	sqm.disable_fog = true
	sqm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
	sq.material = sqm
	sq.size = Vector2.ONE
	sm.mesh = sq
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.62, 0.20, 0.0))
	g.set_color(1, Color(0.26, 0.16, 0.28, 0.0))
	g.add_point(0.08, Color(1.0, 0.55, 0.16, 0.95))
	g.add_point(0.26, Color(0.62, 0.22, 0.16, 0.85))
	g.add_point(0.55, Color(0.34, 0.18, 0.28, 0.70))
	sm.color_ramp = g
	sm.position = Vector3(40, 128, -330)
	sm.extra_cull_margin = 500.0
	far.add_child(sm)
	tv.set_meta("plume", sm)


static func follow(tv: TrackView, s: float) -> void:
	var c := tv.data.center(s)
	var lp := VolcTrack.lap(tv.data.prog(s))
	var goal: float = [0.0, 0.5, 1.0, 1.0][lp]
	heat = move_toward(heat, goal, 0.012) if s > 40.0 else 0.0
	ground_mat().set_shader_parameter("heat", heat)
	if tv.has_meta("leaves"):
		var em: CPUParticles3D = tv.get_meta("leaves")
		em.global_position = _p0(tv.data, s + 14.0, 0.0, 3.0)
	if tv.has_meta("plume"):
		(tv.get_meta("plume") as CPUParticles3D).speed_scale = 1.0 + heat * 1.2
	if tv.art_plane:
		tv.art_plane.position = Vector3(c.x, -14.0, c.z)
