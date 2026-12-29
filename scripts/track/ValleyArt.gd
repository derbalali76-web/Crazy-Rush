class_name ValleyArt
extends RefCounted
## مشهد «وادي الشلالات» المجسم (layout 4): غابة عملاقة، جسر بين شلالين، طريق الجرف، كهف بسقف، منحدر مائي، نهر، أطلال، قفزة كبرى.
## كل العناصر من ValleyKit (نماذج أصلية) والأرض والماء والكهف تُبنى هنا على انحناء المسار.

const GORGE := [[219.0, 330.0, -3.6, 17.0], [1149.0, 1232.0, -2.6, 16.0], [1345.0, 1364.0, -9.5, 999.0],
	[10089.0, 10099.0, -3.0, 12.0], [10163.0, 10174.0, -3.0, 12.0], [20135.0, 20145.0, -5.0, 11.0]]   # بداية، نهاية، مستوى الماء، نصف العرض
const CAVE := [892.0, 945.0]      # ينتهي قبل أن يلتحم به الطريق البديل: لا جدار وسط الطريق
const OVERHANG := [248.0, 268.0]       # الممر خلف ستارة الشلال
const SLIDE := [1000.0, 1149.0]
const RUINS := [1238.0, 1322.0]
const TENTS := [[34.0, 1.0], [1376.0, -1.0], [1392.0, 1.0], [1408.0, -1.0], [1440.0, 1.0]]
const SKY := [338.0, 708.0]            # طريق خشبي معلق: اللولب حول الشجرة العملاقة ثم قمم الأشجار
const SKY_BR := [200.0, 172.0, 1e9, 30.0]   # من هذا الموضع المحلي يصير الطريق البديل خشبًا معلقًا
const SPIRAL := [338.0, 566.0]
const SKY_BASE := -9.0                 # أرض الغابة تحت الطريق المعلق
const VISTA := [[708.0, 872.0, -1.0], [1364.0, 1372.0, 1.0]]   # جانب مفتوح على الوادي (إطلالة)

static var _m := {}
static var _tent_pos: Array = []
static var _tree_c := Vector3.ZERO


# ------------------------------------------------------------------ خامات
static func ground_mat() -> ShaderMaterial:
	if not _m.has("g"):
		var m := ShaderMaterial.new()
		Lite.use(m, "res://shaders/valley_ground.gdshader")
		m.set_shader_parameter("dirt", load("res://assets/valley/dirt.png"))
		m.set_shader_parameter("grass", load("res://assets/valley/grass.png"))
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		_m["g"] = m
	return _m["g"]


static func water_mat(kind := "river") -> ShaderMaterial:
	if not _m.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/valley_water.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		if kind == "slide":
			m.set_shader_parameter("alpha", 0.66)
			m.set_shader_parameter("deep", Color(0.10, 0.60, 0.82))
			m.set_shader_parameter("light_c", Color(0.42, 0.90, 0.97))
			m.set_shader_parameter("flow", Vector2(0.0, -7.0))
			m.set_shader_parameter("cells", 0.55)
			m.render_priority = 1
		_m[kind] = m
	return _m[kind]


static func fall_mat(alpha := 1.0) -> ShaderMaterial:
	var k := "f%.1f" % alpha
	if not _m.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/valley_fall.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		m.set_shader_parameter("alpha", alpha)
		_m[k] = m
	return _m[k]


# ------------------------------------------------------------------ أدوات
static func _p(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return d.center(s) + d.lateral(s, x) + Vector3(0, d.deck_h(s, x) + dy, 0)


## موضع بلا ارتفاع الأعمدة (نسبةً للخط المركزي + الفرق المشترك فقط)
static func _p0(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return d.center(s) + d.lateral(s, x) + Vector3(0, d.deck_h(s, 0.0) + dy, 0)


## نقطة على الأرض الفعلية بجانب الطريق (تفاصيل الحافة قرب الطريق، ثم خريطة التضاريس).
static func _g(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	var ax := absf(x)
	var p := _p(d, s, x)
	if s < -56.0:
		return p
	var t := ValleyTerrain.sample(p)
	var hw := d.half_w(s)
	if ax < hw + 6.0 and gorge_at(s).is_empty() and not is_sky(s):
		t = lerpf(d.center(s).y + d.lateral(s, x).y + d.deck_h(s, signf(x) * 5.0) + hill(s, signf(x), ax), t, smoothstep(hw + 3.0, hw + 6.0, ax))
	p.y = t + dy
	return p


static func is_sky(s: float) -> bool:
	if s >= TrackData.BR:
		return fposmod(s, TrackData.BR) >= float(SKY_BR[TrackData.br_of(s)])
	return s >= SKY[0] and s <= SKY[1]


static func gorge_ref(d: TrackData, g: Array) -> float:
	return d.road_y(0.5 * (float(g[0]) + float(g[1]))) if float(g[3]) < 100.0 else d.road_y(float(g[1]) + 1.0)


## محور الشجرة العملاقة (مركز اللولب) على أرض الغابة.
static func tree_pos(d: TrackData) -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	var s := 372.0
	while s < 535.0:
		var k := d.curve_at(s)
		c += d.center(s) + d.right_flat(s) * (1.0 / k)
		n += 1
		s += 4.0
	c /= float(n)
	return Vector3(c.x, SKY_BASE - 0.4, c.z)


static func yaw_of(d: TrackData, s: float) -> float:
	return atan2(-d.forward(s).x, -d.forward(s).z)


static func gorge_at(s: float) -> Array:
	for g in GORGE:
		if s >= g[0] and s <= g[1]:
			return g
	return []


static func _in(r: Array, s: float, pad := 0.0) -> bool:
	return s >= float(r[0]) - pad and s <= float(r[1]) + pad


static func hash1(a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)


static func vn(a: float, b: float) -> float:
	var ia := floorf(a)
	var ib := floorf(b)
	var fa := a - ia
	var fb := b - ib
	fa = fa * fa * (3.0 - 2.0 * fa)
	fb = fb * fb * (3.0 - 2.0 * fb)
	return lerpf(lerpf(hash1(ia, ib), hash1(ia + 1.0, ib), fa), lerpf(hash1(ia, ib + 1.0), hash1(ia + 1.0, ib + 1.0), fa), fb)


## ارتفاع التضاريس الجانبية فوق حافة الطريق عند بعد جانبي ax (موجب).
static func hill(s: float, sd: float, ax: float) -> float:
	var o := ax - (6.0 if s < TrackData.BR else TrackData.BR_HALF)
	if o <= 0.0:
		return 0.0
	var wob := (vn(s * 0.055 + sd * 9.0, ax * 0.09) - 0.42)
	var h := smoothstep(1.5, 9.0, o) * (0.9 + 1.5 * wob) + smoothstep(9.0, 34.0, o) * (5.0 + 7.0 * wob) + smoothstep(34.0, 70.0, o) * 6.0
	if _in(CAVE, s, 0.0):
		var k := minf(smoothstep(CAVE[0], CAVE[0] + 5.0, s), smoothstep(CAVE[1], CAVE[1] - 5.0, s))
		h = maxf(h, k * 12.0)
	if _in(SLIDE, s, 0.0):
		h += smoothstep(0.6, 6.0, o) * 2.4
	for v in VISTA:
		if sd == v[2] and _in(v, s):
			h = lerpf(0.0, -13.0, smoothstep(2.0, 13.0, o)) + (wob * 1.5) * smoothstep(3.0, 9.0, o) + smoothstep(44.0, 70.0, o) * 14.0
	return h


static func _quad(st: SurfaceTool, v: Array, uv: Array, uv2: Array, col := Color.WHITE) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_uv(uv[i])
		st.set_uv2(uv2[i])
		st.add_vertex(v[i])


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _commit(node: Node3D, st: SurfaceTool, mat: Material, shadow := false, normals := true) -> MeshInstance3D:
	if normals:
		st.index()
		st.generate_normals()
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	return mi


# ------------------------------------------------------------------ الشريحة
static func build_chunk(tv: TrackView, node: Node3D, s0: float, s1: float, ci: int) -> void:
	var d := tv.data
	ValleyTerrain.load_map(tv.data)
	_tree_c = tree_pos(d)
	_tent_pos = []
	for t in TENTS:
		_tent_pos.append(_g(d, t[0], t[1] * 11.5))
	_ground(d, node, s0, s1)
	_planks(d, node, s0, s1)
	_ledge_walls(d, node, s0, s1)
	_water(tv, node, s0, s1)
	_cave(tv, node, s0, s1)
	_scatter(tv, node, s0, s1, ci)
	_sky_frame(d, node, s0, s1)
	_curbs(d, node, s0, s1)
	_landmarks(tv, node, s0, s1)


## عند أنف المفترق: الطريقان مائلان أحدهما على الآخر فيبقى بينهما شق رفيع، يُسد بشريط على مستوى الطريق.
static func seam(d: TrackData, st: SurfaceTool, s: float, sn: float, sd: float, room: float, ins: float, col := Color.WHITE) -> void:
	if room < -1.6 or s >= TrackData.BR or d.over_under(s, sd):
		return
	var hw := d.half_w(s)
	var v := []
	var uv := []
	var u2 := []
	for q in [[s, hw - 0.1], [s, hw + 1.7], [sn, hw + 1.7], [sn, hw - 0.1]]:
		v.append(_p(d, q[0], sd * q[1], -0.06))
		uv.append(Vector2(sd * q[1], q[0]))
		u2.append(Vector2(4.3, ins))
	_quad(st, v if sd < 0.0 else [v[1], v[0], v[3], v[2]], uv, u2, col)


static func _is_wood(s: float) -> bool:
	return (s >= 219.0 and s <= 330.0) or is_sky(s) or (s >= 1149.0 and s <= 1232.0)


static func _ground(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := _st()
	var hw := d.half_w(s0)
	var kx := 6.0 / hw            # الشيدر يتوقع حافة الطريق عند 6
	var s := s0
	while s < s1 - 0.01:
		var sn := minf(s + 2.0, s1)
		var sm := 0.5 * (s + sn)
		var cave := 1.0 if _in(CAVE, sm) else 0.0
		if not _is_wood(sm):
			for col in range(3):
				var cx: float = TrackData.COLX[col]
				if not d.solid_at(sm, cx):
					continue
				var v := []
				var uv2 := []
				var qa := maxf(-2.0, -hw - cx)
				var qb := minf(2.0, hw - cx)
				for q in [[s, qa], [s, qb], [sn, qb], [sn, qa]]:
					v.append(d.center(q[0]) + d.right(q[0]) * (cx + q[1]) + Vector3(0, d.deck_h(q[0], cx) + 0.02 + d.sink(q[0], cx + q[1]), 0))
					uv2.append(Vector2(d.edge_u(q[0], cx + q[1], kx), cave))
				_quad(st, v, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], uv2)
		for sd in [-1.0, 1.0]:
			if not gorge_at(sm).is_empty() or is_sky(sm):
				break
			var room := d.side_room(sm, sd)
			if room < 0.08:
				seam(d, st, s, sn, sd, room, cave)
				continue
			var kr := minf(room / 6.6, 1.0)
			var xs := [hw, hw + 1.2 * kr, hw + 3.4 * kr, hw + 6.6 * kr]
			for k in range(xs.size() - 1):
				var x0: float = xs[k]
				var x1: float = xs[k + 1]
				var v2 := []
				var u2 := []
				for q in [[s, x0], [s, x1], [sn, x1], [sn, x0]]:
					if cave > 0.5:
						v2.append(_p(d, q[0], sd * q[1]))
					elif q[1] < hw + 0.01:
						v2.append(_p(d, q[0], sd * q[1], 0.02))
					else:
						v2.append(_g(d, q[0], sd * q[1], (-0.7 if kr > 0.99 else -0.25) if q[1] > hw + 6.5 * kr else 0.0))
					u2.append(Vector2(maxf(q[1] + 6.0 - hw, 6.0) if cave < 0.5 else 3.4, cave))
				_quad(st, v2 if sd < 0.0 else [v2[1], v2[0], v2[3], v2[2]], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], u2 if sd < 0.0 else [u2[1], u2[0], u2[3], u2[2]])
		s = sn
	_commit(node, st, ground_mat())


## ألواح الجسر والمنصات: لوح كل متر، متفاوت اللون والميل، وينقص حيث الحفر.
static func _planks(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var xfs: Array = []
	var cols: Array = []
	var beams: Array = []
	var s := floorf(s0) + 0.5
	while s < s1:
		if _is_wood(s) and s >= s0:
			var c := 0
			while c < 3:
				if not d.solid_at(s, TrackData.COLX[c]):
					c += 1
					continue
				var c1 := c
				while c1 + 1 < 3 and d.solid_at(s, TrackData.COLX[c1 + 1]):
					c1 += 1
				var a: float = maxf(TrackData.COLX[c] - 2.0, -d.half_w(s))
				var b: float = minf(TrackData.COLX[c1] + 2.0, d.half_w(s))
				while a < b - 0.4 and d.on_main(s, a + 0.4):
					a += 0.4
				while b > a + 0.4 and d.on_main(s, b - 0.4):
					b -= 0.4
				if b - a < 0.9 and s >= TrackData.BR:
					c = c1 + 1
					continue
				var j := hash1(s, float(c))
				var w := (b - a) + (0.5 if c == 0 else 0.0) * j + (0.5 if c1 == 2 else 0.0) * hash1(s, 5.0)
				# ميل سطح المنحدرات (deck_h) فوق ميل الطريق: يميل اللوح معه ويطول فلا تنفتح فراغات بين الألواح
				var mx := 0.5 * (a + b)
				var rise := _p(d, s + 0.5, mx) - _p(d, s - 0.5, mx)
				var fr := d.frame(s).basis
				var pit := atan2(rise.dot(fr.y), maxf(rise.dot(-fr.z), 0.3)) if d.solid_at(s + 0.5, mx) and d.solid_at(s - 0.5, mx) else 0.0
				pit = clampf(pit, -0.8, 0.8)
				var bs := fr * Basis(Vector3.RIGHT, pit) * Basis(Vector3.UP, (j - 0.5) * 0.035) * Basis(Vector3.BACK, (hash1(s, 9.0) - 0.5) * 0.012) * Basis.from_scale(Vector3(w, 1.0, (1.0 + absf(d.curve_at(s)) * 6.8) / cos(pit)))
				xfs.append(Transform3D(bs, _p(d, s, 0.5 * (a + b), (0.02 if s < TrackData.BR or not (d.on_main(s, a) or d.on_main(s, b)) else -0.03) + 0.03 * (j - 0.5) + (0.02 if int(floorf(s)) % 2 == 0 else 0.0))))
				var k := 0.78 + 0.34 * hash1(s, 3.0)
				cols.append(Color(0.50 * k, 0.325 * k, 0.180 * k, 1.0))
				c = c1 + 1
			if int(floorf(s)) % 4 == 0:
				for bx in ([-4.6, 0.0, 4.6] if s < TrackData.BR else [-3.2, 3.2]):
					if d.solid_at(s, bx) and d.solid_at(s + 2.0, bx) and d.solid_at(s - 1.5, bx):
						beams.append(Transform3D(d.frame(s).basis * Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(1.02, 0.7, 0.7)), _p(d, s, bx, -0.78)))
		s += 1.0
	ValleyKit.many("plank", xfs, node, "", true, 0.0, cols)
	ValleyKit.many("log", beams, node, "", false, 90.0)


## الواجهة الصخرية تحت طريق الجرف المرتفع (بين العمود العلوي والطريق السفلي).
static func _ledge_walls(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := _st()
	var rocks: Array = []
	for f in d.forks:
		var sg := -1.0 if int(f.high_col) == 0 else 1.0
		var cx: float = TrackData.COLX[int(f.high_col)]
		var s := maxf(s0, float(f.s0))
		while s < minf(s1, float(f.s1)) - 0.01:
			var sn := minf(s + 2.0, s1)
			var sm := 0.5 * (s + sn)
			var h := d.deck_h(sm, cx) - d.deck_h(sm, 0.0)
			if h > 0.25 and d.solid_at(sm, cx):
				var x := sg * 2.0
				var a := _p0(d, s, x)
				var b := _p0(d, sn, x)
				var ha := d.deck_h(s, cx) - d.deck_h(s, 0.0)
				var hb := d.deck_h(sn, cx) - d.deck_h(sn, 0.0)
				var cc := Color(0.27, 0.28, 0.29) if not TrackData.is_volcano() else Color(0.46, 0.31, 0.38)
				_quad(st, [a, b, b + Vector3(0, hb, 0), a + Vector3(0, ha, 0)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], cc)
				for e in [[s, d.solid_at(s - 0.6, cx)], [sn, d.solid_at(sn + 0.6, cx)]]:
					if not e[1]:
						var q0 := _p0(d, e[0], sg * 2.0)
						var q1 := _p0(d, e[0], sg * 6.0)
						_quad(st, [q0, q1, q1 + Vector3(0, h, 0), q0 + Vector3(0, h, 0)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], cc)
			s = sn
		var r := ceilf(maxf(s0, float(f.s0)) / 3.6) * 3.6
		while r < minf(s1, float(f.s1)):
			var h2 := minf(d.deck_h(r - 1.6, cx), d.deck_h(r + 1.6, cx)) - d.deck_h(r, 0.0)
			if h2 > 0.7 and d.solid_at(r - 1.7, cx) and d.solid_at(r + 1.7, cx):
				# واجهة النموذج (+z) نحو الطريق السفلي
				var hr := hash1(r, 2.0)
				var bs := Basis(Vector3.UP, yaw_of(d, r) + (PI * 0.5 if sg < 0.0 else -PI * 0.5) + (PI if hr > 0.5 else 0.0) + (hash1(r, 6.0) - 0.5) * 0.24) * Basis.from_scale(Vector3(0.46 + 0.22 * hash1(r, 4.0), 0.92 + 0.10 * hr, 0.44 + 0.06 * hash1(r, 8.0)))
				rocks.append(Transform3D(bs, _p0(d, r, sg * 2.66, h2 - 5.9 * (0.94 + 0.10 * hr) + 0.15)))
			r += 3.6
	_commit(node, st, _flat_rock() if not TrackData.is_volcano() else VolcArt._rock_mat())
	if TrackData.is_volcano():      # جدار حجري منحوت: حافة بارزة وأعمدة، بلا صخور معشبة
		VolcArt._ledge_trim(d, node, s0, s1)
		return
	var wa: Array = []
	var wb: Array = []
	for i in range(rocks.size()):
		(wa if hash1((rocks[i] as Transform3D).origin.x, 1.0) > 0.5 else wb).append(rocks[i])
	ValleyKit.many("wall_a", wa, node, "", true, 120.0)
	ValleyKit.many("wall_b", wb, node, "", true, 120.0)


static func _flat_rock() -> Material:
	if not _m.has("fr"):
		var m: ShaderMaterial = ValleyKit.mat("").duplicate()
		var sh := Shader.new()
		sh.code = (m.shader as Shader).code.replace("cull_back", "cull_disabled")
		m.shader = sh
		_m["fr"] = m
	return _m["fr"]


# ------------------------------------------------------------------ ماء وشلالات
static func _water(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var st := _st()
	var rock := _st()
	for g in GORGE:
		if float(g[1]) < s0 or float(g[0]) > s1:
			continue
		var wide: bool = float(g[3]) > 100.0
		var hw: float = 70.0 if wide else float(g[3]) + 1.6
		var ref := gorge_ref(d, g)
		var s := maxf(s0, float(g[0]))
		while s < minf(s1, float(g[1])) - 0.01:
			var sn := minf(s + 4.0, minf(s1, float(g[1])))
			var xs := [-hw, -hw + 2.2, 0.0, hw - 2.2, hw] if not wide else [-hw, -20.0, 0.0, 20.0, hw]
			for k in range(4):
				var v := []
				var uv := []
				var u2 := []
				for q in [[s, k], [s, k + 1], [sn, k + 1], [sn, k]]:
					var x: float = xs[q[1]]
					var p := d.center(q[0]) + d.right_flat(q[0]) * x
					p.y = ref + float(g[2])
					v.append(p)
					uv.append(Vector2(x, -float(q[0])))
					u2.append(Vector2(1.0 if (q[1] == 0 or q[1] == 4) and not wide else 0.0, 0.0))
				_quad(st, v, uv, u2)
			s = sn
		# واجهتا نهاية الطريق عند الوادي
		for e in [float(g[0]), float(g[1])]:
			if e < s0 or e >= s1:
				continue
			var x2 := -hw if wide else -float(g[3]) - 1.0
			while x2 < (hw if wide else float(g[3]) + 1.0) - 0.1:
				var a := d.center(e) + d.lateral(e, x2) + Vector3(0, d.deck_h(e + (-0.5 if e == float(g[0]) else 0.5), 0.0) + 0.01, 0)
				var b := a + d.right_flat(e) * 4.0
				var dn := Vector3(0, float(g[2]) - 2.5 - (a.y - ref), 0)
				_quad(rock, [a, b, b + dn, a + dn], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Color(0.30, 0.31, 0.32))
				x2 += 4.0
	_commit(node, st, water_mat(), false, false)
	_commit(node, rock, _flat_rock())
	# طبقة ماء جارية على المنحدر
	if SLIDE[0] < s1 and SLIDE[1] > s0:
		var sl := _st()
		var s := maxf(s0, SLIDE[0])
		while s < minf(s1, SLIDE[1]) - 0.01:
			var sn := minf(s + 2.0, minf(s1, SLIDE[1]))
			var xs := [-6.6, -5.4, -2.0, 2.0, 5.4, 6.6]
			for k in range(5):
				var v := []
				var uv := []
				var u2 := []
				for q in [[s, k], [s, k + 1], [sn, k + 1], [sn, k]]:
					v.append(_p(d, q[0], xs[q[1]], 0.13))
					uv.append(Vector2(xs[q[1]], float(q[0])))
					u2.append(Vector2(0.95 if q[1] == 0 or q[1] == 5 else 0.0, 0.0))
				_quad(sl, v, uv, u2)
			s = sn
		_commit(node, sl, water_mat("slide"), false, false)


## شلال مجسم منحنٍ: قمته عند top فوق مستوى القاع، ويبرز نحو الطريق.
static func fall(tv: TrackView, node: Node3D, base: Vector3, yaw: float, w: float, h: float, bulge := 1.6, alpha := 1.0, foam := true) -> void:
	var st := _st()
	var b := Basis(Vector3.UP, yaw)
	var ny := 8
	var nx := 4
	for j in range(ny):
		for i in range(nx):
			var v := []
			var uv := []
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var u := float(q[0]) / nx
				var t := float(q[1]) / ny
				var z := bulge * (1.0 - pow(1.0 - minf(t * 2.2, 1.0), 2.0)) - bulge * 0.35 * pow(absf(u * 2.0 - 1.0), 2.0)
				v.append(base + b * Vector3((u - 0.5) * w * (1.0 + 0.10 * t), h * (1.0 - t), z))
				uv.append(Vector2(u, t))
			_quad(st, v, uv, [Vector2(w, h), Vector2(w, h), Vector2(w, h), Vector2(w, h)])
	_commit(node, st, fall_mat(alpha), false, false)
	if foam:
		var fx: Array = []
		var n := maxi(1, int(w / 7.0))
		for i in range(n):
			fx.append(Transform3D(b.scaled(Vector3.ONE * 0.95), base + b * Vector3((float(i) - (n - 1) * 0.5) * 7.0, 0.05, bulge + 0.5)))
		ValleyKit.many("foam", fx, node, "cloud", false)
		if tv.density >= 0.5:
			node.add_child(WaterfallArt._spray(base + b * Vector3(0, 0.4, bulge + 1.4), tv.density * 0.7))


# ------------------------------------------------------------------ الكهف
## غلاف صخري متصل على انحناء المسار. a0..a1 زاويتا البداية والنهاية (0 = يمين الأرض، PI = يسارها).
static func _shell(d: TrackData, st: SurfaceTool, s0: float, s1: float, a0: float, a1: float, rx: float, ry: float, lamps: Array) -> void:
	var ds := 2.0
	var n := int(ceil((a1 - a0) / 0.20))
	var pt := func(s: float, k: int) -> Array:
		var a := lerpf(a0, a1, float(k) / n)
		var ca := cos(a)
		var sa := sin(a)
		# مقطع أقرب إلى المستطيل المدوّر، مع نتوءات كتلية كبيرة
		var px := signf(ca) * pow(absf(ca), 0.62)
		var py := pow(maxf(sa, 0.0), 0.72)
		var ch := vn(s * 0.27 + 11.0, a * 2.3) * 1.5 + vn(s * 0.62, a * 5.1 + 40.0) * 0.9
		var r := 1.0 + (ch - 1.0) * 0.16
		var x := px * rx * maxf(r, 0.90)
		var y := py * ry * r - 0.35
		var p := d.center(s) + d.lateral(s, x) + Vector3(0, d.deck_h(s, 0.0) + y, 0)
		var c := Color(0.33, 0.315, 0.31).lerp(Color(0.50, 0.47, 0.43), clampf(ch - 0.6, 0.0, 1.0))
		c = c.lerp(Color(0.20, 0.36, 0.12), clampf((vn(s * 0.16 + 3.0, a * 1.7) - 0.55) * 4.0, 0.0, 0.75))
		var gl := 0.0
		for l in lamps:
			gl += exp(-((l as Vector3) - p).length_squared() / 16.0)
		c = Color(c.r * (0.72 + gl * 1.5) + gl * 0.16, c.g * (0.70 + gl * 1.0) + gl * 0.07, c.b * (0.78 + gl * 0.35), 1.0)
		return [p, c]
	var s := s0
	var hole := minf(minf(d.side_room(s0, -1.0), d.side_room(s1 - 0.1, -1.0)), minf(d.side_room(s0, 1.0), d.side_room(s1 - 0.1, 1.0))) < 90.0
	while s < s1 - 0.01:
		var sn := minf(s + ds, s1)
		for k in range(n):
			var A: Array = pt.call(s, k)
			var B: Array = pt.call(sn, k)
			var C: Array = pt.call(sn, k + 1)
			var D: Array = pt.call(s, k + 1)
			if hole and (d.on_branch(A[0]) or d.on_branch(B[0]) or d.on_branch(C[0]) or d.on_branch(D[0])):      # طريق بديل يخرج من هنا
				continue
			# مثلثات مستقلة: أوجه صخرية حادة
			for tri in [[A, C, B], [A, D, C]]:
				var nn: Vector3 = ((tri[1][0] - tri[0][0]) as Vector3).cross(tri[2][0] - tri[0][0]).normalized()
				var mid: Vector3 = (tri[0][0] + tri[1][0] + tri[2][0]) / 3.0
				if nn.dot(d.center(s) + Vector3(0, 3.0, 0) - mid) < 0.0:
					nn = -nn
				for v in tri:
					st.set_normal(nn)
					st.set_color(v[1])
					st.set_uv(Vector2.ZERO)
					st.set_uv2(Vector2.ZERO)
					st.add_vertex(v[0])
		s = sn


static func _lamps_in(d: TrackData, a: float, b: float) -> Array:
	var out: Array = []
	var s := CAVE[0] + 8.0
	var k := 0
	while s < CAVE[1] - 4.0:
		if s >= a - 16.0 and s <= b + 16.0:
			var sd := -1.0 if k % 2 == 0 else 1.0
			out.append({"s": s, "sd": sd, "p": _p0(d, s, sd * 5.9, 2.9)})
		s += 13.0
		k += 1
	return out


static func _cave(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var glows: Array = []
	var pools: Array = []
	if CAVE[0] < s1 and CAVE[1] > s0:
		var a := maxf(s0, CAVE[0])
		var b := minf(s1, CAVE[1])
		var ls := _lamps_in(d, a, b)
		var ps: Array = []
		for l in ls:
			ps.append(l.p)
		var st := _st()
		_shell(d, st, a, b, -0.10, PI + 0.10, 8.6, 9.2, ps)
		_commit(node, st, _cave_mat(), true, false)
		var lx: Array = []
		var debris: Array = []
		for l in ls:
			if l.s < s0 or l.s >= s1:
				continue
			var by := yaw_of(d, l.s) + (0.0 if l.sd < 0.0 else PI)
			lx.append(Transform3D(Basis(Vector3.UP, by), _p0(d, l.s, l.sd * 7.0)))
			glows.append(Transform3D(Basis.from_scale(Vector3.ONE * 3.4), l.p))
			pools.append(Transform3D(d.frame(l.s).basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(7.5, 9.0, 1.0)), _p0(d, l.s, l.sd * 4.0, 0.16)))
		ValleyKit.many("lamp", lx, node, "lamp", false)
		var r := a
		while r < b:
			for sd in [-1.0, 1.0]:
				var h := hash1(r, sd)
				debris.append(Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3.ONE * (0.55 + 0.6 * h)), _p0(d, r + h * 2.0, sd * (7.5 + h * 0.6), -0.15)))
			r += 4.2
		var off_br := func(x: Transform3D): return not d.on_branch(x.origin, 1.6, 6.0)
		debris = debris.filter(off_br)
		ValleyKit.many("rock_c", debris, node, "", false, 70.0)
		# كتل بارزة على الجدران والسقف: تكسر نعومة الغلاف
		var big: Array = []
		var top: Array = []
		r = ceilf(a / 5.0) * 5.0
		while r < b - 1.0:
			for sd in [-1.0, 1.0]:
				var h := hash1(r * 1.7, sd + 3.0)
				big.append(Transform3D(Basis(Vector3.UP, h * TAU) * Basis(Vector3.BACK, sd * 0.12) * Basis.from_scale(Vector3(0.95, 1.15 + 0.6 * h, 0.95)), _p0(d, r + h * 3.0, sd * (9.0 + 0.4 * h), -0.2)))
				if h > 0.25:
					top.append(Transform3D(Basis(Vector3.UP, h * 9.0) * Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3.ONE * (0.75 + 0.5 * h)), _p0(d, r + h * 4.0, sd * (2.0 + 4.0 * h), 9.4)))
			r += 5.0
		big = big.filter(off_br)
		ValleyKit.many("rock_d", big, node, "cave", false, 110.0)
		ValleyKit.many("rock_a", top, node, "cave", false, 110.0)
		# أشعة شمس من فتحات السقف
		for sb in [CAVE[0] + 12.0, CAVE[0] + 36.0]:
			if sb >= s0 and sb < s1:
				var x := -2.5 if int(sb) % 4 == 0 else 2.0
				_beam(node, _p0(d, sb, x, 0.05), _p0(d, sb - 1.5, x * 1.7, 8.4), 3.0)
				pools.append(Transform3D(d.frame(sb).basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(5.0, 6.5, 1.0)), _p0(d, sb, x, 0.17)))
	# الممر خلف ستارة الماء: جدار وسقف من اليسار، مفتوح يمينًا
	if OVERHANG[0] < s1 and OVERHANG[1] > s0:
		var st2 := _st()
		_shell(d, st2, maxf(s0, OVERHANG[0]), minf(s1, OVERHANG[1]), PI * 0.36, PI + 0.55, 9.6, 10.2, [])
		_commit(node, st2, _cave_mat(), true, false)
	if not glows.is_empty() or not pools.is_empty():
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		tv._mmi(q, glows, [], WaterfallArt.glow_mat(), node, false)
		tv._mmi(q, pools, [], _pool_mat(), node, false)


static func _cave_mat() -> Material:
	return _flat_rock()


static func _pool_mat() -> StandardMaterial3D:
	if not _m.has("pool"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = WaterfallArt._radial(Color(1, 1, 1, 1))
		m.albedo_color = Color(1.0, 0.66, 0.28, 0.62)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_m["pool"] = m
	return _m["pool"]


static func _beam(node: Node3D, a: Vector3, b: Vector3, w: float) -> void:
	var st := _st()
	for k in range(3):
		var side := Vector3(cos(k * PI / 3.0), 0, sin(k * PI / 3.0))
		for tri in [[a - side * w, a + side * w, b + side * w * 0.35], [a - side * w, b + side * w * 0.35, b - side * w * 0.35]]:
			for v in tri:
				st.set_color(Color(1.0, 0.94, 0.70, 0.17 if absf(v.y - b.y) < 0.01 else 0.0))
				st.add_vertex(v)
	if not _m.has("beam"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_m["beam"] = m
	_commit(node, st, _m["beam"], false, false)


# ------------------------------------------------------------------ توزيع النباتات والصخور
const LOD := 62.0
const NOSHADOW := ["grass_a", "grass_b", "grass_c", "fern_a", "fern_b", "rock_c", "lily", "flowers_a", "flowers_b", "flowers_c"]
const VIS := {"grass_a": 42.0, "grass_b": 46.0, "grass_c": 46.0, "flowers_a": 75.0, "flowers_b": 75.0, "flowers_c": 75.0, "fern_a": 60.0, "fern_b": 62.0, "bush_a": 95.0, "bush_b": 95.0, "bush_c": 95.0, "rock_c": 85.0, "shroom_a": 100.0}


static func _add(b: Dictionary, k: String, xf: Transform3D) -> void:
	var big := k.begins_with("tree") or k.begins_with("pine")
	var near := ValleyTerrain.sample(xf.origin, 1)
	var br: bool = ValleyTerrain.sample(xf.origin, 2) >= TrackData.BR
	if near < ((8.4 if br else 10.0) if big else (5.0 if br else 6.6)):
		return
	if big and _tree_c != Vector3.ZERO and Vector2(xf.origin.x - _tree_c.x, xf.origin.z - _tree_c.z).length() < 21.0:
		return
	if not k.begins_with("grass"):
		for t in _tent_pos:      # لا صخرة ولا شجيرة داخل خيمة
			if Vector2(xf.origin.x - t.x, xf.origin.z - t.z).length() < 5.2:
				return
	if not b.has(k):
		b[k] = []
	b[k].append(xf)


static func _side(d: TrackData, rng: RandomNumberGenerator, s: float, sd: float, ax: float, scl: float, sink := 0.1) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(scl, scl * rng.randf_range(0.92, 1.1), scl)), _g(d, s, sd * ax, -sink))


static func forest_beams(s0: float, s1: float) -> bool:
	return s1 <= 181.0 or (s0 >= 10040.0 and s1 <= 10230.0) or (s0 >= 720.0 and s1 <= 841.0)


static func _scatter(tv: TrackView, node: Node3D, s0: float, s1: float, ci: int) -> void:
	var d := tv.data
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + ci * 37
	var dn := clampf(tv.density, 0.35, 1.0) * (0.72 if s0 >= TrackData.BR else 1.0)
	var b := {}
	for sd in [-1.0, 1.0]:
		# حافة الطريق: عشب وسرخس وزهور وفطر
		var s := s0 + rng.randf()
		while s < s1:
			var g := gorge_at(s)
			if g.is_empty() and not _in(CAVE, s) and not is_sky(s):
				var r := rng.randf()
				var x := rng.randf_range(6.7, 8.8) - 6.0 + d.half_w(s)
				if r < 0.10:
					_add(b, ["flowers_a", "flowers_b", "flowers_c"][rng.randi() % 3], _side(d, rng, s, sd, x + 0.5, rng.randf_range(0.8, 1.2)))
				elif r < 0.46:
					_add(b, "grass_a", _side(d, rng, s, sd, x, rng.randf_range(0.9, 1.5)))
				elif r < 0.62:
					_add(b, "grass_b" if rng.randf() < 0.5 else "grass_c", _side(d, rng, s, sd, x, rng.randf_range(1.0, 1.4)))
				elif r < 0.80:
					_add(b, "fern_a" if rng.randf() < 0.6 else "fern_b", _side(d, rng, s, sd, x + 1.0, rng.randf_range(1.0, 1.6)))
				elif r < 0.90:
					_add(b, "rock_c", _side(d, rng, s, sd, x + 0.7, rng.randf_range(0.6, 1.0), 0.2))
				else:
					_add(b, ["bush_a", "bush_b", "bush_c"][rng.randi() % 3], _side(d, rng, s, sd, x + 1.9, rng.randf_range(0.8, 1.15), 0.15))
			s += rng.randf_range(0.9, 1.7) / dn
		# وسط: فطر، صخور، شجيرات
		s = s0 + rng.randf() * 5.0
		while s < s1:
			if gorge_at(s).is_empty() and not _in(CAVE, s, 3.0) and not is_sky(s):
				var r2 := rng.randf()
				if r2 < 0.30:
					_add(b, "shroom_a", _side(d, rng, s, sd, rng.randf_range(8.6, 11.0), rng.randf_range(0.7, 1.1)))
				elif r2 < 0.42:
					_add(b, "shroom_b", _side(d, rng, s, sd, rng.randf_range(10.5, 13.0), rng.randf_range(0.7, 1.0)))
				elif r2 < 0.75:
					_add(b, ["rock_a", "rock_b", "rock_d", "rock_e", "rock_f"][rng.randi() % 5], _side(d, rng, s, sd, rng.randf_range(9.6, 13.0), rng.randf_range(0.7, 1.15), 0.3))
				else:
					_add(b, "bush_a", _side(d, rng, s, sd, rng.randf_range(9.0, 12.0), rng.randf_range(1.0, 1.6), 0.2))
			s += rng.randf_range(4.5, 8.0) / dn
		# أشجار: عملاقة ملاصقة في الغابة، وأبعد في غيرها
		var forest: bool = s1 <= 240.0 or (s0 >= 300.0 and s1 <= 900.0) or (s0 >= 10000.0 and s1 <= 20240.0)
		s = s0 + rng.randf_range(1.0, 6.0)
		while s < s1:
			var near := rng.randf_range(9.0, 11.0) if forest and s0 >= TrackData.BR else rng.randf_range(10.6, 12.6) if forest else rng.randf_range(12.0, 16.0)
			var g2 := gorge_at(s)
			if not g2.is_empty():
				near = 23.0 + rng.randf() * 4.0
			elif is_sky(s):      # غابة عميقة تحت الطريق المعلق: ترى قممها بجانبك
				near = rng.randf_range(12.5, 34.0)
			if not (_in(CAVE, s, 5.0) and near < 16.0) and not (_in(RUINS, s) and near < 14.0) and s > -40.0 and float(g2[3] if not g2.is_empty() else 0.0) < 100.0:
				var sc_t := rng.randf_range(1.15, 1.7) if is_sky(s) else rng.randf_range(0.85, 1.15)
				var tk: String = ["tree_a", "tree_b", "tree_d", "tree_c", "pine_b"][rng.randi() % 5] if forest else ["tree_a", "pine_a", "pine_b", "tree_c", "pine_a"][rng.randi() % 5]
				_add(b, tk, _side(d, rng, s, sd, near, sc_t, 0.25))
			s += rng.randf_range(6.0, 9.0) if is_sky(s) else rng.randf_range(8.5, 12.5) if forest else rng.randf_range(11.0, 18.0)
		# خلفية قريبة
		s = s0 + rng.randf() * 6.0 if s0 < TrackData.BR else 1e9      # الطريق الرئيسي يملأ الخلفية للجميع
		while s < s1:
			var ax := rng.randf_range(20.0, 42.0)
			if gorge_at(s).is_empty() or float(gorge_at(s)[3]) < 100.0:
				if ValleyTerrain.sample(_p(d, s, sd * ax), 1) > 15.0:
					_add(b, ["pine_a", "pine_b", "pine_a", "tree_a", "tree_c"][rng.randi() % 5], _side(d, rng, s, sd, maxf(ax, 26.0 if not gorge_at(s).is_empty() else 0.0), rng.randf_range(1.0, 1.5), 0.3))
			s += rng.randf_range(6.0, 10.0) / dn
	# ظل تلامس ناعم تحت الأشجار والصخور: يثبتها على الأرض حتى مع إيقاف الظلال
	var cs: Array = []
	const SW := {"tree_a": 5.6, "tree_b": 6.6, "tree_d": 6.2, "tree_c": 3.6, "pine_a": 4.2, "pine_b": 5.0, "rock_a": 3.6, "rock_b": 5.0, "rock_d": 4.2, "rock_e": 4.6, "rock_f": 3.8, "shroom_a": 2.6, "shroom_b": 4.0, "bush_a": 3.2, "bush_b": 3.6, "bush_c": 3.0}
	for k in SW.keys():
		for xf in b.get(k, []):
			var t: Transform3D = xf
			var w: float = float(SW[k]) * t.basis.get_scale().x
			if t.origin.distance_to(d.center(clampf(0.5 * (s0 + s1), 0.0, 1050.0))) < 48.0:
				cs.append(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(w, w, 1.0)), t.origin + Vector3(0, 0.36, 0)))
	if not cs.is_empty():
		var cq := QuadMesh.new()
		cq.size = Vector2.ONE
		tv._mmi(cq, cs, [], WaterfallArt.shadow_mat(), node, false)
	# أشعة شمس مائلة بين الأشجار
	if forest_beams(s0, s1) and tv.density >= 0.5:
		var bs := ceilf(s0 / 19.0) * 19.0
		while bs < s1:
			var sdb := 1.0 if int(bs / 19.0) % 2 == 0 else -1.0
			if gorge_at(bs).is_empty() and bs > 4.0:
				_beam(node, _p(d, bs, sdb * 4.5, 0.1), _p(d, bs - 3.0, sdb * 10.0, 13.0), 1.9)
			bs += 19.0
	for k in b.keys():
		var xs: Array = b[k]
		var far: bool = k.begins_with("tree") or k.begins_with("pine")
		if far:      # نموذج كامل قريبًا، ونسخة خفيفة بعيدًا
			var lite: bool = k.begins_with("tree")      # ظل الشجرة من نسختها الخفيفة: ربع المثلثات والظل نفسه
			ValleyKit.many(k, xs, node, "", not lite, LOD)
			if lite:
				ValleyKit.many(k + "_lo", xs, node, "", true, LOD)
				if node.get_child(-1) is MultiMeshInstance3D:
					(node.get_child(-1) as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			ValleyKit.many(k + "_lo", xs, node, "", false, 190.0, [], LOD)
			continue
		ValleyKit.many(k, xs, node, "", k not in NOSHADOW, float(VIS.get(k, 110.0)))


# ------------------------------------------------------------------ معالم المناطق
static func _face(d: TrackData, s: float, sd: float) -> float:
	return yaw_of(d, s) + (-PI * 0.5 if sd > 0.0 else PI * 0.5)


static func _landmarks(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var inr := func(s: float) -> bool: return s >= s0 and s < s1
	var cl := {"cliff_a": [], "cliff_b": [], "cliff_c": [], "cliff_d": [], "cliff_e": []}
	# ضفتا الوادي: جروف متراصة، والشلالات بينها
	var falls := [[238.0, -1.0, 11.0], [238.0, 1.0, 11.0], [304.0, 1.0, 11.0], [324.0, 1.0, 8.0], [1170.0, 1.0, 12.0], [1192.0, -1.0, 10.0], [1218.0, 1.0, 9.0]]
	for g in GORGE:
		if float(g[3]) > 100.0:
			continue
		for sd in [-1.0, 1.0]:
			var s: float = float(g[0]) - 2.0
			var k := 0
			while s < float(g[1]) + 4.0:
				if inr.call(s):
					var skip: bool = sd < 0.0 and _in(OVERHANG, s, 2.0)
					var kn: String = ["cliff_a", "cliff_d", "cliff_c", "cliff_e", "cliff_b"][(k * 2 + (1 if sd > 0.0 else 0)) % 5]
					var near_fall := false
					for f in falls:
						if f[1] == sd and absf(f[0] - s) < float(f[2]) * 0.5 + 2.0:
							near_fall = true
					if near_fall:
						kn = "cliff_b"
					if skip:
						kn = "cliff_b"
					if true:
						var ref := gorge_ref(d, g) + float(g[2])
						var p: Vector3 = d.center(s) + d.right_flat(s) * (sd * (float(g[3]) + (3.4 if near_fall else (4.5 if skip else 1.5))))
						p.y = ref
						var hc := hash1(s, sd * 3.0)
						if ValleyTerrain.sample(p, 1) > 7.5:
							cl[kn].append(Transform3D(Basis(Vector3.UP, _face(d, s, sd) + (hc - 0.5) * 0.22).scaled(Vector3(1.0, 0.88 + 0.26 * hc, 1.0)), p))
				s += 7.0
				k += 1
	for f in falls:
		if inr.call(f[0]):
			var gg := gorge_at(f[0])
			var ref2 := gorge_ref(d, gg) + float(gg[2])
			var p2: Vector3 = d.center(f[0]) + d.right_flat(f[0]) * (f[1] * (float(gg[3]) + 0.7))
			p2.y = ref2
			fall(tv, node, p2, _face(d, f[0], f[1]), f[2], 12.2)
	# ستارة الماء أمام الممر الصخري (يمين الطريق)
	var ocs := 0.5 * (OVERHANG[0] + OVERHANG[1])
	if inr.call(ocs):
		for q in [-7.4, 0.0, 7.4]:
			var sq := ocs + float(q)
			var p3 := d.center(sq) + d.right_flat(sq) * 8.1
			p3.y = d.road_y(ocs) - 3.6
			fall(tv, node, p3, _face(d, sq, 1.0) + PI, 7.8, 12.6, 0.7, 0.55)
	if inr.call(OVERHANG[0]):
		for e in [[OVERHANG[0] - 0.5, 0.0], [OVERHANG[1] + 0.5, PI]]:
			for q in [[-10.6, 5.0, 1.6], [-8.6, 8.6, 1.3], [-4.6, 10.3, 1.2], [-0.2, 10.9, 1.15], [4.0, 10.5, 1.1]]:
				ValleyKit.node("rock_b", Transform3D(Basis(Vector3.UP, yaw_of(d, e[0]) + float(q[0])).scaled(Vector3.ONE * float(q[2]) * 1.2), _p0(d, e[0], q[0], q[1] - 1.2)), node)
	# مدخلا الكهف: جدار جرف حول الفتحة وكتل فوقها
	for e2 in [[CAVE[0], 1.0], [CAVE[1], -1.0]]:
		if not inr.call(e2[0]):
			continue
		var yw := yaw_of(d, e2[0]) + (0.0 if e2[1] > 0.0 else PI)
		for q in [[12.4, "cliff_b", 0.0], [20.0, "cliff_b", 1.2], [28.0, "cliff_a", 2.5], [36.0, "cliff_a", 3.5]]:
			for sd in [-1.0, 1.0]:
				var pw2: Vector3 = _p0(d, e2[0], sd * float(q[0]), -0.2) + d.forward(e2[0]) * (float(q[2]) + 1.0) * e2[1]
				if _clear_of_road(d, pw2, e2[0], 10.5) and ValleyTerrain.sample(pw2, 1) > 9.5:
					cl[q[1]].append(Transform3D(Basis(Vector3.UP, yw - sd * e2[1] * 0.10), pw2))
		for q in [[-8.2, 7.4, 1.25, "rock_d"], [-6.0, 9.6, 1.35, "rock_b"], [-2.2, 10.7, 1.45, "rock_b"], [2.0, 10.6, 1.5, "rock_b"], [6.0, 9.7, 1.35, "rock_b"], [8.4, 7.2, 1.25, "rock_d"]]:
			ValleyKit.node(q[3], Transform3D(Basis(Vector3.UP, yw + float(q[0]) * 1.7).scaled(Vector3.ONE * float(q[2])), _p0(d, e2[0], q[0], float(q[1]) - 1.5) + d.forward(e2[0]) * 0.4 * e2[1]), node)
		for sd in [-1.0, 1.0]:
			if d.side_room(e2[0] - 3.5 * e2[1], sd) < 4.0:
				continue
			ValleyKit.node("lamp", Transform3D(Basis(Vector3.UP, yaw_of(d, e2[0]) + (0.0 if sd < 0.0 else PI)), _p0(d, e2[0] - 3.5 * e2[1], sd * 7.4)), node, "lamp", false)
	# وجوه الجروف عند القفزات الكبرى: [s، الاتجاه (1 = تواجه القادم)، أخفض مستوى، يبدأ من x، شلالات]
	for e in [[709.6, 1.0, SKY_BASE, 0.0, 0.0], [1343.6, -1.0, d.road_y(1366.0) - 11.0, 0.0, 0.0], [1366.0, 1.0, d.road_y(1366.0) - 11.0, 0.0, 15.0]]:
		if not inr.call(e[0]):
			continue
		var top := d.road_y(float(e[0]) + (2.0 if e[1] > 0.0 else -8.0))
		var tall := (top - float(e[2]) + 0.4) / 12.5
		var q := -36.0
		while q <= 36.1:
			var pq: Vector3 = d.center(e[0]) + d.right_flat(e[0]) * q + d.forward(e[0]) * (2.6 * float(e[1]) + absf(q) * 0.05 * float(e[1]))
			pq.y = float(e[2])
			var on_road := absf(q) < 11.0
			cl["cliff_b"].append(Transform3D(Basis(Vector3.UP, yaw_of(d, e[0]) + (0.0 if e[1] > 0.0 else PI)).scaled(Vector3(1.0, tall * ((0.92 if e[1] > 0.0 else 0.86) if on_road else 1.02), 0.8)), pq))
			q += 7.2
		if float(e[4]) > 0.0:
			for sd in [-1.0, 1.0]:
				var pf: Vector3 = d.center(float(e[0]) - 0.4) + d.right_flat(e[0]) * (sd * float(e[4]))
				pf.y = float(e[2]) + 1.4
				fall(tv, node, pf, yaw_of(d, e[0]), 9.0, top - pf.y + 0.6, 1.2)
	# المنحدر المائي ينتهي شلالًا يقفز فوقه المتسابقون
	if inr.call(1148.9):
		var pw := d.center(1149.2)
		pw.y = gorge_ref(d, GORGE[1]) + float(GORGE[1][2])
		fall(tv, node, pw, yaw_of(d, 1149.0) + PI, 12.6, d.road_y(1148.9) - pw.y - 0.1, 1.5)
	if inr.call(450.0):
		ValleyKit.node("giant_tree", Transform3D(Basis(), tree_pos(d)), node)
	for k in cl.keys():
		ValleyKit.many(k, cl[k], node, "", true)
	_rails(d, node, s0, s1)
	# الأطلال
	for a in [1246.0, 1280.0, 1316.0]:
		if inr.call(a):
			ValleyKit.node("ruin_arch", Transform3D(Basis(Vector3.UP, yaw_of(d, a)), _p0(d, a, 0.0)), node)
	var cols: Array = []
	var colb: Array = []
	var ban: Array = []
	var rs := RUINS[0]
	var rk := 0
	while rs < RUINS[1]:
		if inr.call(rs):
			for sd in [-1.0, 1.0]:
				var xf := Transform3D(Basis(Vector3.UP, rs), _g(d, rs, sd * 8.4, -0.3))
				(cols if (rk + (0 if sd > 0.0 else 1)) % 3 != 0 else colb).append(xf)
				if rk % 2 == 1:
					ban.append(Transform3D(Basis(Vector3.UP, yaw_of(d, rs) + (0.0 if sd < 0.0 else PI)), _p(d, rs + 4.0, sd * 7.5, 0.0)))
		rs += 8.0
		rk += 1
	# خيام ورايات النهاية والبداية
	for q in TENTS:
		if inr.call(q[0]):
			ValleyKit.node("tent", Transform3D(Basis(Vector3.UP, yaw_of(d, q[0]) + float(q[1]) * 1.2), _g(d, q[0], q[1] * 11.5, -0.1)), node, "clean")
	for q in range(1368, 1460, 10):
		if inr.call(float(q)):
			for sd in [-1.0, 1.0]:
				ban.append(Transform3D(Basis(Vector3.UP, yaw_of(d, q) + (0.0 if sd < 0.0 else PI)), _p(d, q, sd * 7.3, 0.0)))
	ValleyKit.many("ruin_col", cols, node)
	ValleyKit.many("ruin_colb", colb, node)
	ValleyKit.many("banner", ban, node, "clean", true, 130.0)
	# لافتات المنعطفات
	var ss := ceilf(s0 / 9.0) * 9.0
	while ss < s1:
		var tn := WaterfallArt._turn(d, ss)
		if absf(tn) > 0.10 and (gorge_at(ss).is_empty() or absf(d.curve_at(ss)) > 0.02) and not _in(CAVE, ss, 6.0) and not _in([722.0, 866.0], ss) and d.solid_at(ss, 0.0) and d.side_room(ss, 1.0 if tn > 0.0 else -1.0) > 2.5:
			var left := tn > 0.0
			var side := 1.0 if left else -1.0
			ValleyKit.node("arrow_l" if left else "arrow_r", Transform3D(Basis(Vector3.UP, yaw_of(d, ss) - side * 0.35), _p(d, ss, side * (d.half_w(ss) + 1.5), 0.1)), node, "clean")
		ss += 9.0
	# زنابق على النهر
	var lil: Array = []
	for q in range(1152, 1232, 5):
		if inr.call(float(q)):
			for sd in [-1.0, 1.0]:
				var h := hash1(q, sd)
				var pl: Vector3 = d.center(q) + d.right_flat(q) * (sd * (8.2 + h * 5.0))
				pl.y = gorge_ref(d, GORGE[1]) - 2.55
				lil.append(Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3.ONE * (0.8 + h * 0.7)), pl))
	ValleyKit.many("lily", lil, node, "", false)


## سياج خشبي على الأرض، وحبال وأعمدة على الجسر.
static func _rails(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var ropes: Array = []
	var fences: Array = []
	var s := ceilf(s0 / 4.0) * 4.0
	while s < s1:
		var sm := s + 2.0
		var rx := d.half_w(sm) + 0.3
		for sd in [-1.0, 1.0]:
			if d.side_room(sm, sd) < 0.5 or s + 4.0 > s1 + 0.1 and s >= TrackData.BR:
				continue
			var a := _p(d, s, sd * rx)
			var b := _p(d, s + 4.0, sd * rx)
			var xv := (b - a).normalized()
			var zv := d.right(sm)
			var yv := zv.cross(xv).normalized()
			if yv.y < 0.0:
				yv = -yv
			zv = xv.cross(yv).normalized()
			var xf := Transform3D(Basis(xv * (a.distance_to(b) / 4.0), yv, zv), (a + b) * 0.5)
			if _is_wood(sm):
				if d.solid_at(sm, sd * 4.0) and d.solid_at(s + 0.3, sd * 4.0) and d.solid_at(s + 3.7, sd * 4.0):
					ropes.append(xf)
			elif not _in(CAVE, sm, 5.0) and not (sm > 209.0 and sm < 219.0) and not (sm > 1336.0 and sm < 1366.0) and (_in(SLIDE, sm) or sm > 1366.0 or (sm > 330.0 and sm < 338.0) or absf(d.curve_at(sm)) > 0.012 and signf(d.curve_at(sm)) != sd or (sd < 0.0 and _in(VISTA[0], sm))):
				fences.append(xf)
		s += 4.0
	ValleyKit.many("ropeside", ropes, node, "", true, 150.0)
	ValleyKit.many("fence", fences, node, "", true, 130.0)


# ------------------------------------------------------------------ العقبات والبوابات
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
					f.basis = f.basis * Basis.from_scale(Vector3(ln / n / 4.0 * (1.03 if o.type == "log" else 1.0), 1.0, 1.0))
					var pc := ValleyKit.node("log" if o.type == "log" else "lowbeam", f, node, "" if o.type == "log" else "|near")
					if o.type == "vine":
						pc.mesh = ValleyKit.beam("lowbeam", i == 0, i == n - 1)
			"crate":
				var arr: Array = []
				for lv in range(int(o.levels)):
					var f2 := tv._frame_xf(so, o.x, 1.42 * lv)
					f2.basis = f2.basis * Basis(Vector3.UP, (hash1(so, lv) - 0.5) * 0.5) * Basis.from_scale(Vector3.ONE * 1.16)
					arr.append(ValleyKit.node("crate", f2, node))
				tv.crate_nodes[tv.crate_key(o)] = arr
			"roller":
				var rn := Node3D.new()
				rn.transform = tv._frame_xf(so, o.cx, 0.0)
				node.add_child(rn)
				var mi := ValleyKit.node("ball", Transform3D(Basis(), Vector3(0, 0.97, 0)), rn)
				mi.mesh = ValleyKit.boulder(1.02, Color("9a8468"), Color("6f9a3a"))
				ValleyKit.ground_shadow(rn, 1.02)
				tv.roller_nodes.append({"node": rn, "o": o, "ball": mi})
			"hammer":
				if o.px < 0.0:
					ValleyKit.node("gantry", tv._frame_xf(so, 0.0, 0.0), node)
				var pv := Node3D.new()
				pv.transform = tv._frame_xf(so, o.px, o.pivot_y)
				node.add_child(pv)
				ValleyKit.node("barrel", Transform3D(Basis(), Vector3(0, -float(o.len), 0)), pv)
				tv.hammer_pivots.append({"node": pv, "o": o})
	for p in d.pads:
		if p.s >= s0 and p.s < s1:
			var pf := tv._frame_xf(p.s, p.x, 0.0)
			pf.basis = pf.basis * Basis(Vector3.UP, PI)
			ValleyKit.node("pad", pf, node, "pad", false)
	for g in [26.0, TrackData.FINISH_S]:
		if g >= s0 and g < s1:
			ValleyKit.node("gate", tv._frame_xf(g, 0.0, 0.0), node, "clean")


# ------------------------------------------------------------------ البعيد
static func build_far(tv: TrackView) -> void:
	var d := tv.data
	var far := Node3D.new()
	far.name = "Far"
	tv.add_child(far)
	tv.far_nodes = far
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# أفق مرسوم على أسطوانة تتبع اللاعب
	var st := _st()
	var n := 40
	for i in range(n):
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var r := 340.0
		_quad(st, [Vector3(cos(a) * r, -34, sin(a) * r), Vector3(cos(b) * r, -34, sin(b) * r), Vector3(cos(b) * r, 92, sin(b) * r), Vector3(cos(a) * r, 92, sin(a) * r)],
			[Vector2(2.0 * i / n, 1), Vector2(2.0 * (i + 1) / n, 1), Vector2(2.0 * (i + 1) / n, 0), Vector2(2.0 * i / n, 0)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.albedo_texture = load("res://assets/valley/horizon.png")
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.cull_mode = BaseMaterial3D.CULL_DISABLED
	hm.disable_fog = true
	hm.render_priority = -10
	var ring := _commit(far, st, hm, false, false)
	ring.extra_cull_margin = 4096.0
	tv.art_ring = ring
	# أرض بعيدة
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	var pl := MeshInstance3D.new()
	pl.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color("5fae5a")
	pl.material_override = gm
	pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pl.extra_cull_margin = 4096.0
	far.add_child(pl)
	tv.art_plane = pl
	# هضاب صخرية بشلالاتها، وقلعة، وغيوم
	var ms := {"mesa_a": [], "mesa_b": []}
	for i in range(36):
		var s := float(i) * 42.0
		var sd := -1.0 if i % 2 == 0 else 1.0
		for mult in [1.0, 1.4, 1.9]:
			var p: Vector3 = d.center(s) + d.right(s) * (sd * rng.randf_range(88.0, 120.0) * mult)
			if tv._dist_to_track(p) > 72.0:
				p.y = minf(d.road_y(s), 4.0) - 6.0
				var yw := atan2((d.center(s) - p).x, (d.center(s) - p).z)
				var sc := rng.randf_range(0.8, 1.15)
				ms["mesa_a" if i % 3 else "mesa_b"].append(Transform3D(Basis(Vector3.UP, yw).scaled(Vector3.ONE * sc), p))
				if i % 3 == 1:
					fall(tv, far, p + Basis(Vector3.UP, yw) * Vector3(2, 1.0, 21.0 * sc), yw, 13.0, 25.0 * sc, 3.0, 1.0, false)
				break
	for k in ms.keys():
		ValleyKit.many(k, ms[k], far, "far", false)
	for q in [[120.0, 1.0], [660.0, -1.0], [1330.0, 1.0]]:
		var pc: Vector3 = d.center(q[0]) + d.right(q[0]) * (q[1] * 175.0) + d.forward(q[0]) * 120.0
		if tv._dist_to_track(pc) > 90.0:
			pc.y = d.center(q[0]).y + 16.0
			ValleyKit.node("castle", Transform3D(Basis().scaled(Vector3.ONE * 1.3), pc), far, "far", false)
	var cl := {"cloud_a": [], "cloud_b": []}
	for i in range(18):
		var s2 := rng.randf_range(0.0, TrackData.LENGTH)
		var pp := d.center(s2) + d.right(s2) * rng.randf_range(-190.0, 190.0)
		pp.y = d.center(s2).y + rng.randf_range(62.0, 105.0)
		cl["cloud_a" if i % 2 else "cloud_b"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, 0.62, 1.0) * rng.randf_range(2.2, 3.8)), pp))
	for k in cl.keys():
		ValleyKit.many(k, cl[k], far, "sky_cloud", false)
	# مناطيد وقوس قزح
	for q in [[40.0, 48.0, 30.0], [300.0, -60.0, 44.0], [590.0, 70.0, 30.0], [640.0, -46.0, 20.0], [800.0, -70.0, 24.0], [1040.0, 60.0, 30.0], [1340.0, 52.0, 30.0], [1410.0, -44.0, 34.0]]:
		var pb := d.center(q[0]) + d.right(q[0]) * float(q[1]) + d.forward(q[0]) * 60.0
		pb.y = d.center(q[0]).y + float(q[2])
		ValleyKit.node("balloon_a" if int(q[1]) % 4 == 0 else "balloon_b", Transform3D(Basis(Vector3.UP, float(q[0])).scaled(Vector3.ONE * 1.7), pb), far, "clean", false)
	_rainbow(d, far)
	ValleyTerrain.build(tv, far)
	# أوراق متطايرة حول اللاعب
	var lf := CPUParticles3D.new()
	lf.amount = int(26 * clampf(tv.density, 0.4, 1.0))
	lf.lifetime = 7.0
	lf.preprocess = 7.0
	lf.local_coords = false
	lf.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	lf.emission_box_extents = Vector3(16, 4, 26)
	lf.direction = Vector3(0.6, -0.5, 0.3)
	lf.spread = 30.0
	lf.gravity = Vector3(0, -0.12, 0)
	lf.initial_velocity_min = 0.5
	lf.initial_velocity_max = 1.4
	lf.angular_velocity_min = -160.0
	lf.angular_velocity_max = 160.0
	lf.scale_amount_min = 0.7
	lf.scale_amount_max = 1.3
	lf.mesh = _leaf_mesh()
	var lg := Gradient.new()
	lg.colors = PackedColorArray([Color("d8e85a"), Color("7cc243"), Color("f2b544"), Color("ff9fc4")])
	lg.offsets = PackedFloat32Array([0.0, 0.4, 0.75, 1.0])
	lf.color_initial_ramp = lg
	lf.extra_cull_margin = 200.0
	far.add_child(lf)
	tv.set_meta("leaves", lf)


static func _leaf_mesh() -> ArrayMesh:
	var st := _st()
	for tri in [[Vector3(-0.10, 0, 0), Vector3(0, 0.05, -0.05), Vector3(0.12, 0, 0)], [Vector3(-0.10, 0, 0), Vector3(0.12, 0, 0), Vector3(0, 0.05, 0.05)]]:
		for v in tri:
			st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var am := st.commit()
	am.surface_set_material(0, m)
	return am


static func _rainbow(d: TrackData, far: Node3D) -> void:
	var st := _st()
	var c := d.center(1400.0) + d.forward(1400.0) * 60.0 + Vector3(0, -14.0, 0)
	var rt := d.right_flat(1400.0)
	var cols := [Color("ff5a5a"), Color("ffb03a"), Color("fff05a"), Color("5ae07a"), Color("4ab0ff"), Color("a070ff")]
	for i in range(40):
		var a := PI * i / 40.0
		var b := PI * (i + 1) / 40.0
		for k in range(6):
			var r0 := 78.0 - k * 1.7
			var r1 := r0 - 1.7
			var co: Color = cols[k]
			var fa := sin(a) * 0.26 + 0.02
			for q in [[a, r0], [b, r0], [b, r1], [a, r0], [b, r1], [a, r1]]:
				st.set_color(Color(co.r, co.g, co.b, fa))
				st.add_vertex(c + rt * (cos(q[0]) * q[1]) + Vector3(0, sin(q[0]) * q[1], 0))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	_commit(far, st, m, false, false)


static func follow(tv: TrackView, s: float) -> void:
	var c := tv.data.center(s)
	if tv.has_meta("leaves"):
		var a := s + 14.0
		(tv.get_meta("leaves") as Node3D).global_position = _p0(tv.data, a, 0.0, 5.5)
		(tv.get_meta("leaves") as CPUParticles3D).emitting = not _in(CAVE, s, 6.0)
	if tv.art_ring:
		tv.art_ring.position = Vector3(c.x, lerpf(tv.art_ring.position.y, c.y, 0.05) if tv.art_ring.position != Vector3.ZERO else c.y, c.z)
	if tv.art_plane:
		tv.art_plane.position = Vector3(c.x, -46.0, c.z)


## هيكل الطريق المعلق: أعمدة من أرض الغابة، عوارض، ودعامات إلى جذع الشجرة العملاقة.
static func _sky_frame(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var poles: Array = []
	var bars: Array = []
	var s := ceilf(s0 / 12.0) * 12.0
	var hw := d.half_w(s0)
	while s < s1:
		if is_sky(s) and s > SKY[0] + 8.0 and (d.solid_at(s - 1.0, 0.0) and d.solid_at(s + 1.0, 0.0) or _in(SPIRAL, s)):
			var spiral := _in(SPIRAL, s)
			for sd in [-1.0, 1.0]:
				if spiral and sd < 0.0:
					# الجانب الداخلي يستند إلى الجذع
					var a := _p(d, s, -6.6, -0.6)
					var b := Vector3(_tree_c.x, a.y - 6.5, _tree_c.z)
					b = b.lerp(Vector3(a.x, b.y, a.z), 0.24)
					poles.append(_strut(a, b, 0.42))
					continue
				var top := _p(d, s, sd * (hw + 1.0), 0.0 if not spiral else 0.4)
				if not _post_free(d, top, s):
					continue
				var gy := ValleyTerrain.sample(top) - 0.5
				if top.y - gy > 1.0:
					poles.append(_strut(top, Vector3(top.x, gy, top.z), 0.40))
			var f := d.frame(s)
			f.origin = _p(d, s, 0.0, -1.15)
			f.basis = f.basis * Basis.from_scale(Vector3(3.55 * (hw + 0.6) / 6.6, 0.8, 0.8))
			bars.append(f)
		s += 12.0
	ValleyKit.many("pole", poles, node, "", true, 170.0)
	ValleyKit.many("log", bars, node, "", false, 120.0)


## هل الموضع بعيد عن محور الطريق حول s؟ (المنعطف قد يمر من خلاله)
static func _clear_of_road(d: TrackData, p: Vector3, s: float, r: float) -> bool:
	for k in range(-30, 31):
		var c := d.center(clampf(s + k * 2.0, 0.0, TrackData.LENGTH))
		if Vector2(c.x - p.x, c.z - p.z).length() < r:
			return false
	return true


## لا ينزل عمود على طريق يمر أسفله
static func _post_free(d: TrackData, p: Vector3, s: float) -> bool:
	for rg in [[0.0, 1500.0]] + d.branches.map(func(b): return [TrackData.br_s(d.branches.find(b), 0.0), TrackData.br_s(d.branches.find(b), b.len)]):
		var q: float = rg[0]
		while q < float(rg[1]):
			if absf(q - s) > 14.0:
				var c := d.center(q)
				if Vector2(c.x - p.x, c.z - p.z).length() < d.half_w(q) + 0.5:
					return false
			q += 3.0
	return true


static func _strut(a: Vector3, b: Vector3, r: float) -> Transform3D:
	var y := (a - b)
	var l := y.length()
	y /= l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x * r, y * l, x.cross(y) * r), b)


## حافة سباق حمراء وبيضاء على جانبي المنعطفات.
static func _curbs(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var xfs: Array = []
	var cols: Array = []
	var s := ceilf(s0 / 1.6) * 1.6
	while s < s1:
		if s > 4.0 and absf(d.curve_at(s)) > 0.009 and not _is_wood(s) and not _in(CAVE, s, 2.0) and not _in(SLIDE, s, 0.0):
			for sd in [-1.0, 1.0]:
				if d.solid_at(s, sd * 4.0) and d.side_room(s, sd) > 0.4:
					var f := d.frame(s)
					f.origin = _p(d, s, sd * (d.half_w(s) + 0.05), 0.10)
					f.basis = f.basis * Basis(Vector3.BACK, -sd * 0.22) * Basis.from_scale(Vector3(0.75, 1.5, 1.70 * (1.0 - d.curve_at(s) * sd * 6.0)))
					xfs.append(f)
					cols.append(Color(0.80, 0.07, 0.05) if int(roundf(s / 1.6)) % 2 == 0 else Color(0.88, 0.86, 0.80))
		s += 1.6
	ValleyKit.many("plank", xfs, node, "clean", false, 110.0, cols)
