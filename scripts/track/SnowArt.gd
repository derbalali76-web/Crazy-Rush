class_name SnowArt
extends RefCounted
## رسم حلبة «قمة الثلج» المجسمة (layout 5): ليل قطبي وشفق، قناة تزلج، شلال متجمد، بحيرة، جسر حجري، انهيار، كهف جليدي، قرية.
## الشكل مأخوذ من صورة الحلبة في شاشة المسارات. المنطق في SnowTrack، والأدوات العامة من ValleyArt.

const GORGE := [[341.0, 362.0, -0.4, 999.0], [1161.0, 1180.0, -7.0, 999.0]]
const CAVE := [1206.0, 1290.0]
const SLIDE := [-99.0, -98.0]
const BRIDGE := [612.0, 714.0]              # الجسر الحجري (الأرض تحته بعيدة، ووادي الجليد يمر أسفله)
const LAKE := [362.0, 566.0]
const LAKE_W := 27.0
const CHUTES := [[146.0, 338.0], [1292.0, 1372.0]]
const OPEN := [896.0, 1156.0]               # منحدر الانهيار
const CABINS := [[20.0, 1.0, 0], [40.0, -1.0, 1], [1398.0, -1.0, 1], [1418.0, -1.0, 0], [1446.0, -1.0, 1], [1470.0, -1.0, 0], [1494.0, 1.0, 1], [1516.0, -1.0, 1], [1522.0, 1.0, 0]]
const FALLS := [[178.0, -1.0, 9.0, 11.0], [262.0, 1.0, 9.0, 11.0], [820.0, -1.0, 8.0, 10.0], [1330.0, -1.0, 9.0, 11.0]]

static var _m := {}
static var _spots: Array = []               # مواضع لا تُوزع فوقها العناصر (أكواخ...)


# ------------------------------------------------------------------ خامات
static func ground_mat() -> ShaderMaterial:
	if not _m.has("g"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/snow_ground.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		_m["g"] = m
	return _m["g"]


static func ice_mat() -> ShaderMaterial:
	if not _m.has("f"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ice_fall.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		_m["f"] = m
	return _m["f"]


static func water_mat(_k := "") -> ShaderMaterial:
	if not _m.has("w"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/valley_water.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		m.set_shader_parameter("deep", Color(0.02, 0.16, 0.42))
		m.set_shader_parameter("light_c", Color(0.06, 0.40, 0.66))
		_m["w"] = m
	return _m["w"]


# ------------------------------------------------------------------ أدوات الموضع
static func _in(r: Array, s: float, pad := 0.0) -> bool:
	return s >= float(r[0]) - pad and s <= float(r[1]) + pad


static func vn(a: float, b: float) -> float:
	return ValleyArt.vn(a, b)


static func hash1(a: float, b: float) -> float:
	return ValleyArt.hash1(a, b)


static func is_sky(s: float) -> bool:
	return s >= BRIDGE[0] and s <= BRIDGE[1]


static func sky_floor(d: TrackData, s: float) -> float:
	return d.road_y(s) - 12.5


static func gorge_at(s: float) -> Array:
	for g in GORGE:
		if s >= g[0] and s <= g[1]:
			return g
	return []


static func gorge_ref(d: TrackData, g: Array) -> float:
	return d.road_y(float(g[1]) + 1.0)


static func _p(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return ValleyArt._p(d, s, x, dy)


static func _p0(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	return ValleyArt._p0(d, s, x, dy)


static func yaw_of(d: TrackData, s: float) -> float:
	return ValleyArt.yaw_of(d, s)


static func in_any(list: Array, s: float) -> bool:
	for r in list:
		if _in(r, s):
			return true
	return false


## ارتفاع التضاريس الجانبية فوق حافة الطريق عند بعد جانبي ax.
static func hill(s: float, sd: float, ax: float) -> float:
	var o := ax - (6.0 if s < TrackData.BR else TrackData.BR_HALF)
	if o <= 0.0:
		return 0.0
	var wob := vn(s * 0.05 + sd * 9.0, ax * 0.08) - 0.42
	if _in(LAKE, s):
		return -1.6 * smoothstep(0.0, 1.0, o) * smoothstep(LAKE_W - 4.0, LAKE_W - 7.0, ax) + smoothstep(LAKE_W - 6.0, 44.0, ax) * (7.0 + 9.0 * wob) + smoothstep(44.0, 70.0, ax) * 10.0
	if _in(CAVE, s):
		var k := minf(smoothstep(CAVE[0], CAVE[0] + 5.0, s), smoothstep(CAVE[1], CAVE[1] - 5.0, s))
		return maxf(smoothstep(1.5, 9.0, o) * 2.0, k * 12.0)
	if in_any(CHUTES, s):      # جوانب القناة ترتفع كنصف أنبوب
		return smoothstep(0.2, 7.0, o) * 3.4 + smoothstep(7.0, 30.0, o) * (7.0 + 7.0 * wob) + smoothstep(30.0, 70.0, o) * 8.0
	if _in(OPEN, s):           # منحدر مفتوح: ثلج واسع ثم جبل
		return smoothstep(1.0, 8.0, o) * (0.5 + 1.2 * wob) + smoothstep(16.0, 52.0, o) * (9.0 + 9.0 * wob)
	if s > 1384.0 and s < TrackData.BR:      # القرية: مصطبة مستوية للأكواخ
		return smoothstep(1.5, 5.0, o) * 0.35 + smoothstep(17.0, 44.0, o) * (7.0 + 7.0 * wob)
	if s >= TrackData.BR:
		var k2 := TrackData.br_of(s)
		var l := fposmod(s, TrackData.BR)
		if k2 == 0 and l > 40.0 and l < 156.0:      # وادٍ ضيق بين جدران
			return smoothstep(0.4, 5.0, o) * 2.5 + smoothstep(4.0, 22.0, o) * (9.0 + 6.0 * wob)
		if k2 == 2 and sd > 0.0 and l > 36.0 and l < 132.0:      # درب الشفق: إطلالة مفتوحة
			return -5.0 * smoothstep(2.2, 15.0, o) + wob * 1.4 * smoothstep(3.0, 9.0, o) + smoothstep(30.0, 70.0, o) * 17.0
	return smoothstep(1.5, 9.0, o) * (0.9 + 1.4 * wob) + smoothstep(9.0, 34.0, o) * (5.0 + 7.0 * wob) + smoothstep(34.0, 70.0, o) * 7.0


static func _g(d: TrackData, s: float, x: float, dy := 0.0) -> Vector3:
	var ax := absf(x)
	var p := _p(d, s, x)
	if s < -56.0:
		return p
	var t := ValleyTerrain.sample(p)
	var hw := d.half_w(s)
	if ax < hw + 6.0 and gorge_at(s).is_empty() and not is_sky(s):
		t = lerpf(d.center(s).y + d.lateral(s, x).y + d.base_h(s, signf(x) * 5.0) + hill(s, signf(x), ax), t, smoothstep(hw + 3.0, hw + 6.0, ax))
	p.y = t + dy
	return p


## كم جليدًا في سطح الطريق عند s (0 ثلج مضغوط، 1 جليد).
static func ice_k(s: float) -> float:
	if s >= TrackData.BR:
		var k := TrackData.br_of(s)
		var l := fposmod(s, TrackData.BR)
		return smoothstep(20.0, 44.0, l) * (1.0 if k == 3 else 0.55 if k == 0 else 0.25 if k == 2 else 0.0)
	var v := smoothstep(140.0, 170.0, s) * 0.62 * smoothstep(566.0, 560.0, s)
	if _in(LAKE, s):
		v = 1.0
	v = maxf(v, 0.70 * smoothstep(1186.0, 1206.0, s) * smoothstep(1384.0, 1366.0, s))
	return maxf(v, 0.30 * smoothstep(896.0, 920.0, s) * smoothstep(1160.0, 1140.0, s))


# ------------------------------------------------------------------ الشريحة
static func build_chunk(tv: TrackView, node: Node3D, s0: float, s1: float, ci: int) -> void:
	var d := tv.data
	ValleyTerrain.load_map()
	_spots = []
	for c in CABINS:
		_spots.append(_g(d, c[0], c[1] * 14.5))
	_ground(d, node, s0, s1)
	_pit_walls(d, node, s0, s1)
	_lake(d, node, s0, s1)
	_ravine(d, node, s0, s1)
	_cave(tv, node, s0, s1)
	_bridge(d, node, s0, s1)
	_scatter(tv, node, s0, s1, ci)
	_edges(d, node, s0, s1)
	_landmarks(tv, node, s0, s1)


static func _ground(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := ValleyArt._st()
	var hw := d.half_w(s0)
	var kx := 6.0 / hw
	var s := s0
	while s < s1 - 0.01:
		var sn := minf(s + 2.0, s1)
		var sm := 0.5 * (s + sn)
		var cave := 1.0 if _in(CAVE, sm) else 0.0
		var c0 := Color(1.0 - ice_k(sm), 1, 1)
		if gorge_at(sm).is_empty() or sm < 0.0:
			for col in range(3):
				var cx: float = TrackData.COLX[col]
				if not d.solid_at(sm, cx):
					continue
				var v := []
				var uv2 := []
				var uv := []
				var qa := maxf(-2.0, -hw - cx)
				var qb := minf(2.0, hw - cx)
				for q in [[s, qa], [s, qb], [sn, qb], [sn, qa]]:
					v.append(d.center(q[0]) + d.right(q[0]) * (cx + q[1]) + Vector3(0, d.base_h(q[0], cx) + 0.02 + d.sink(q[0], cx + q[1]), 0))
					uv2.append(Vector2(d.edge_u(q[0], cx + q[1], kx), cave))
					uv.append(Vector2(0, q[0]))
				ValleyArt._quad(st, v, uv, uv2, c0)
		for sd in [-1.0, 1.0]:
			if not gorge_at(sm).is_empty() or is_sky(sm) or _in(LAKE, sm):
				break
			var room := d.side_room(sm, sd)
			if room < 0.08:
				ValleyArt.seam(d, st, s, sn, sd, room, cave, c0)
				continue
			var kr := minf(room / 6.6, 1.0)
			var xs := [hw, hw + 1.2 * kr, hw + 3.4 * kr, hw + 6.6 * kr]
			for k in range(3):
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
				var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
				ValleyArt._quad(st, v2 if sd < 0.0 else [v2[1], v2[0], v2[3], v2[2]], z, u2 if sd < 0.0 else [u2[1], u2[0], u2[3], u2[2]], c0 if cave > 0.5 else Color.WHITE)
		s = sn
	ValleyArt._commit(node, st, ground_mat())


static func _rock_mat() -> Material:
	if not _m.has("r"):
		var m: ShaderMaterial = ValleyKit.mat("snow").duplicate()
		var sh := Shader.new()
		sh.code = (m.shader as Shader).code.replace("cull_back", "cull_disabled")
		m.shader = sh
		_m["r"] = m
	return _m["r"]


## سماكة الجليد أو الحجر حول الحفر، وماء داكن أسفل حفر البحيرة.
static func _pit_walls(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var st := ValleyArt._st()
	for p in d.pits:
		if float(p.s0) < s0 or float(p.s0) >= s1 or float(p.s1) - float(p.s0) > 11.0:
			continue
		var ic := ice_k(p.s0) > 0.5
		var c1 := Color(0.42, 0.80, 1.0) if ic else Color(0.40, 0.50, 0.72)
		var c2 := Color(0.05, 0.28, 0.60) if ic else Color(0.16, 0.20, 0.36)
		var hw := d.half_w(p.s0)
		for col in range(3):
			if (int(p.mask) & (1 << col)) == 0:
				continue
			var x0 := maxf(TrackData.COLX[col] - 2.0, -hw)
			var x1 := minf(TrackData.COLX[col] + 2.0, hw)
			var a := floorf(float(p.s0) / 2.0) * 2.0      # حواف الشريحة على مضاعفات 2 م
			var b := ceilf(float(p.s1) / 2.0) * 2.0
			while a < p.s1 and d.solid_at(a + 1.0, TrackData.COLX[col]):
				a += 2.0
			while b > a and d.solid_at(b - 1.0, TrackData.COLX[col]):
				b -= 2.0
			var edges := [[[a, x0], [a, x1]], [[b, x1], [b, x0]]]
			if col > 0 and (int(p.mask) & (1 << (col - 1))) == 0:
				edges.append([[b, x0], [a, x0]])
			if col < 2 and (int(p.mask) & (1 << (col + 1))) == 0:
				edges.append([[a, x1], [b, x1]])
			for e in edges:
				var q0 := _p(d, e[0][0], e[0][1], 0.02)
				var q1 := _p(d, e[1][0], e[1][1], 0.02)
				var dn := Vector3(0, -1.5, 0)
				for tri in [[q0, q1, q1 + dn], [q0, q1 + dn, q0 + dn]]:
					for v in tri:
						st.set_color(c1 if v == q0 or v == q1 else c2)
						st.add_vertex(v)
	ValleyArt._commit(node, st, _rock_mat())


static func _lake(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	if s1 <= LAKE[0] or s0 >= LAKE[1]:
		return
	var st := ValleyArt._st()
	var wt := ValleyArt._st()
	var s := maxf(s0, LAKE[0])
	var e := minf(s1, LAKE[1])
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	while s < e - 0.01:
		var sn := minf(s + 4.0, e)
		for sd in [-1.0, 1.0]:
			var xs := [6.0, 13.0, LAKE_W]
			for k in range(2):
				var v := []
				var u2 := []
				for q in [[s, k], [s, k + 1], [sn, k + 1], [sn, k]]:
					v.append(d.center(q[0]) + d.right_flat(q[0]) * (sd * float(xs[q[1]])) + Vector3(0, d.base_h(q[0], 0.0) + (0.0 if q[1] == 0 else -0.03) + (d.lateral(q[0], sd * 6.0).y if q[1] == 0 else 0.0), 0))
					u2.append(Vector2(8.0 + q[1], 0.0))
				ValleyArt._quad(st, v if sd > 0.0 else [v[1], v[0], v[3], v[2]], z, u2, Color(0, 1, 1))
		var w := []
		var uw := []
		for q in [[s, -6.4], [s, 6.4], [sn, 6.4], [sn, -6.4]]:
			w.append(d.center(q[0]) + d.right_flat(q[0]) * float(q[1]) + Vector3(0, d.base_h(q[0], 0.0) - 1.15, 0))
			uw.append(Vector2(q[1], -q[0]))
		ValleyArt._quad(wt, w, uw, z)
		s = sn
	ValleyArt._commit(node, st, ground_mat())
	ValleyArt._commit(node, wt, water_mat(), false, false)


## الهاوية تحت القفزتين: أرض جليدية أسفل، ووجه الجرف شلال متجمد.
static func _ravine(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	for g in GORGE:
		var lake: bool = float(g[2]) > -1.0
		if g[0] >= s0 and g[0] < s1:
			var ref := gorge_ref(d, g) + float(g[2])
			var st := ValleyArt._st()
			var s: float = g[0] - 3.0
			while s < float(g[1]) + 2.0:
				var sn := minf(s + 4.0, float(g[1]) + 2.0)
				var v := []
				for q in [[s, -44.0], [s, 44.0], [sn, 44.0], [sn, -44.0]]:
					var p: Vector3 = d.center(q[0]) + d.right_flat(q[0]) * float(q[1])
					p.y = ref + (0.3 if lake else 0.0)
					v.append(p)
				ValleyArt._quad(st, v, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Vector2(9, 0), Vector2(9, 0), Vector2(9, 0), Vector2(9, 0)], Color(0, 1, 1))
				s = sn
			ValleyArt._commit(node, st, ground_mat())
			# وجه الجرف تحت حافة الإقلاع: شلالات متجمدة بين جروف
			var top := d.road_y(float(g[0]) - 9.0)
			var fw := d.forward(g[0])
			for q in [[0.0, 15.0], [-19.0, 9.0], [19.0, 9.0]]:
				var b: Vector3 = d.center(g[0]) + d.right_flat(g[0]) * float(q[0]) + Vector3(fw.x, 0, fw.z).normalized() * 0.7
				b.y = ref
				var hh := top - ref + (1.1 if q[0] == 0.0 else 1.8)
				_icefall(node, b, yaw_of(d, g[0]) + PI, q[1], hh, 1.3)
			var cl: Array = []
			for q in [-40.0, -33.0, -26.5, -12.0, 12.0, 26.5, 33.0, 40.0]:
				var b2: Vector3 = d.center(g[0]) + d.right_flat(g[0]) * float(q) - Vector3(fw.x, 0, fw.z).normalized() * 2.0
				b2.y = ref - 0.5
				var tall := (top - ref + (0.6 if absf(q) < 14.0 else 2.4)) / 10.0
				cl.append(Transform3D(Basis(Vector3.UP, yaw_of(d, g[0]) + PI + (hash1(q, 1.0) - 0.5) * 0.2).scaled(Vector3(1.0, tall, 1.0)), b2))
			ValleyKit.many("s_cliff_a", cl, node, "snow", true)
			var ic: Array = []
			for q in range(-2, 3):
				ic.append(Transform3D(Basis(Vector3.UP, yaw_of(d, g[0]) + PI), d.world(float(g[0]) - 0.1, q * 2.9, d.base_h(float(g[0]) - 0.6, 0.0) - 0.15)))
			ValleyKit.many("s_ices", ic, node, "snow", false, 130.0)
		# وجه الضفة المقابلة
		if not lake and g[1] >= s0 and g[1] < s1:
			var cl2: Array = []
			var ref2 := gorge_ref(d, g) + float(g[2])
			for q in range(-5, 6):
				var b3: Vector3 = d.center(g[1]) + d.right_flat(g[1]) * (q * 7.0) + d.forward(g[1]) * 2.2
				b3.y = ref2 - 0.6
				cl2.append(Transform3D(Basis(Vector3.UP, yaw_of(d, g[1])).scaled(Vector3(1.0, (-float(g[2]) + (0.45 if absi(q) < 2 else 1.6)) / 10.0, 1.0)), b3))
			ValleyKit.many("s_cliff_a", cl2, node, "snow", true)


static func _icefall(node: Node3D, base: Vector3, yaw: float, w: float, h: float, bulge := 1.4) -> void:
	var st := ValleyArt._st()
	var b := Basis(Vector3.UP, yaw)
	var ny := 6
	var nx := 6
	for j in range(ny):
		for i in range(nx):
			var v := []
			var uv := []
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var u := float(q[0]) / nx
				var t := float(q[1]) / ny
				var z := bulge * (1.0 - pow(1.0 - minf(t * 2.0, 1.0), 2.0)) + 0.55 * absf(sin(u * PI * 3.0)) * t - bulge * 0.4 * pow(absf(u * 2.0 - 1.0), 2.0)
				v.append(base + b * Vector3((u - 0.5) * w * (1.0 + 0.12 * t), h * (1.0 - t), z))
				uv.append(Vector2(u, t))
			ValleyArt._quad(st, v, uv, [Vector2(w, h), Vector2(w, h), Vector2(w, h), Vector2(w, h)])
	ValleyArt._commit(node, st, ice_mat(), false, false)


# ------------------------------------------------------------------ الكهف الجليدي
static func _cave(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	if s1 <= CAVE[0] or s0 >= CAVE[1]:
		return
	var a := maxf(s0, CAVE[0])
	var b := minf(s1, CAVE[1])
	var st := ValleyArt._st()
	var n := 18
	var pt := func(s: float, k: int) -> Array:
		var an := lerpf(-0.10, PI + 0.10, float(k) / n)
		var ca := cos(an)
		var sa := sin(an)
		var ch := vn(s * 0.21 + 11.0, an * 2.1) * 1.3 + vn(s * 0.7, an * 5.0 + 40.0) * 0.8
		var r := 1.0 + (ch - 1.0) * 0.13
		var x := signf(ca) * pow(absf(ca), 0.62) * 8.6 * maxf(r, 0.92)
		var p := d.center(s) + d.lateral(s, x) + Vector3(0, d.base_h(s, 0.0) + pow(maxf(sa, 0.0), 0.72) * 9.4 * r - 0.35, 0)
		# ضوء أزرق ينبض في الجليد: عروق فاتحة وعمق داكن
		var c := Color(0.05, 0.24, 0.62).lerp(Color(0.36, 0.80, 1.0), clampf(ch * 0.75 - 0.25, 0.0, 1.0))
		var au := pow(maxf(sin(s * 0.16 + an * 0.8), 0.0), 3.0)
		c = c.lerp(Color(0.25, 0.95, 0.80), au * 0.35 * sa)
		return [p, c * (0.75 + 0.35 * maxf(sa, 0.0))]
	var s := a
	while s < b - 0.01:
		var sn := minf(s + 2.0, b)
		for k in range(n):
			var A: Array = pt.call(s, k)
			var B: Array = pt.call(sn, k)
			var C: Array = pt.call(sn, k + 1)
			var D: Array = pt.call(s, k + 1)
			for tri in [[A, C, B], [A, D, C]]:
				var nn: Vector3 = ((tri[1][0] - tri[0][0]) as Vector3).cross(tri[2][0] - tri[0][0]).normalized()
				if nn.dot(d.center(s) + Vector3(0, 3.0, 0) - tri[0][0]) < 0.0:
					nn = -nn
				for v in tri:
					st.set_normal(nn)
					st.set_color(v[1])
					st.add_vertex(v[0])
		s = sn
	ValleyArt._commit(node, st, _cave_mat(), true, false)
	var top: Array = []
	var sh: Array = []
	var glows: Array = []
	var pools: Array = []
	var r2 := ceilf(a / 4.0) * 4.0
	while r2 < b - 1.0:
		for x in [-5.5, -2.0, 2.2, 5.6]:
			var h := hash1(r2, x)
			if h > 0.30:
				top.append(Transform3D(Basis(Vector3.UP, h * 9.0).scaled(Vector3(0.8, 0.7 + 0.7 * h, 0.8)), _p0(d, r2 + h * 3.0, x, 9.1 - absf(x) * 0.22)))
		r2 += 4.0
	r2 = ceilf(a / 13.0) * 13.0
	while r2 < b - 2.0:
		var sd := 1.0 if int(r2 / 13.0) % 2 == 0 else -1.0
		if r2 > CAVE[0] + 5.0:
			sh.append(Transform3D(Basis(Vector3.UP, r2).scaled(Vector3.ONE * 0.95), _p0(d, r2, sd * 7.6, -0.2)))
			var gp := _p0(d, r2, sd * 7.0, 1.6)
			glows.append(Transform3D(Basis.from_scale(Vector3.ONE * 5.0), gp))
			pools.append(Transform3D(d.frame(r2).basis * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(8.5, 10.0, 1.0)), _p0(d, r2, sd * 4.4, 0.14)))
		r2 += 13.0
	ValleyKit.many("s_ices", top, node, "snow_glow", false, 110.0)
	ValleyKit.many("s_shard", sh, node, "snow_glow", false, 120.0)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	tv._mmi(q, glows, [], _glow_mat("gb", Color(0.35, 0.85, 1.0, 0.75), true), node, false)
	tv._mmi(q, pools, [], _glow_mat("pb", Color(0.22, 0.70, 1.0, 0.55), false), node, false)


static func _cave_mat() -> Material:
	if not _m.has("c"):
		var m: ShaderMaterial = _rock_mat().duplicate()
		m.set_shader_parameter("emit", 0.42)
		m.set_shader_parameter("grain", 0.24)
		_m["c"] = m
	return _m["c"]


static func _glow_mat(k: String, c: Color, bill: bool) -> StandardMaterial3D:
	if not _m.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = WaterfallArt._radial(Color(1, 1, 1, 1))
		m.albedo_color = c
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
		if bill:
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.billboard_keep_scale = true
		_m[k] = m
	return _m[k]


# ------------------------------------------------------------------ الجسر الحجري
static func _bridge(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	if s0 >= TrackData.BR or s1 < BRIDGE[0] or s0 > BRIDGE[1]:
		return
	var piers: Array = []
	var s: float = BRIDGE[0] + 7.0
	while s < BRIDGE[1] - 1.0:
		if s >= s0 and s < s1:
			var ok := true
			# لا دعامة على طريق وادي الجليد المار أسفله
			var b: Dictionary = d.branches[0]
			for i in range(0, int(b.len), 3):
				var c := d.center(TrackData.br_s(0, i))
				var p := d.center(s)
				var rel := c - p
				if absf(rel.dot(d.forward(s))) < 6.6 and absf(rel.dot(d.right_flat(s))) < 11.5 and c.y < p.y - 5.0:
					ok = false
			var f := Transform3D(Basis(Vector3.UP, yaw_of(d, s)), _p0(d, s, 0.0, -0.40))
			f.basis = f.basis * Basis(Vector3.BACK, -d.bank_at(s))
			piers.append([f, ok])
		s += 14.0
	for q in piers:
		if q[1]:
			ValleyKit.node("s_pier", q[0], node, "snow")
	# بطانة تحت السطح حتى لا يبدو الطريق ورقة
	var st := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	s = maxf(s0, BRIDGE[0] - 2.0)
	while s < minf(s1, BRIDGE[1] + 2.0) - 0.01:
		var sn := minf(s + 2.0, s1)
		for sd in [-1.0, 1.0]:
			var a0 := _p(d, s, sd * 6.0, 0.02)
			var a1 := _p(d, sn, sd * 6.0, 0.02)
			var o0: Vector3 = d.right(s) * (sd * 0.75)
			var o1: Vector3 = d.right(sn) * (sd * 0.75)
			ValleyArt._quad(st, [a0, a0 + o0, a1 + o1, a1], z, z, Color(0.62, 0.72, 0.95))
			ValleyArt._quad(st, [a0 + o0, a0 + o0 + Vector3(0, -1.5, 0), a1 + o1 + Vector3(0, -1.5, 0), a1 + o1], z, z, Color(0.36, 0.44, 0.66))
		var u := Vector3(0, -1.5, 0)
		ValleyArt._quad(st, [_p(d, s, -6.7) + u, _p(d, s, 6.7) + u, _p(d, sn, 6.7) + u, _p(d, sn, -6.7) + u], z, z, Color(0.20, 0.25, 0.42))
		s = sn
	ValleyArt._commit(node, st, _rock_mat())
	for g in [BRIDGE[0], BRIDGE[1]]:
		if g >= s0 and g < s1:
			var dir := 1.0 if g == BRIDGE[0] else -1.0
			var cl: Array = []
			for x in [-13.0, -5.0, 3.0, 11.0]:
				var b2 := d.center(g) + d.right_flat(g) * float(x) - d.forward(g) * 1.6 * dir
				if d.side_room(g, signf(x)) < 9.0 and absf(x) > 9.0:
					continue
				b2.y = d.road_y(g) - 13.0
				cl.append(Transform3D(Basis(Vector3.UP, yaw_of(d, g) + (PI if dir > 0.0 else 0.0)).scaled(Vector3(1.05, 1.19, 1.0)), b2))
			ValleyKit.many("s_cliff_a", cl, node, "snow", true)


# ------------------------------------------------------------------ توزيع الأشجار والصخور
const VIS := {"s_drift": 85.0, "s_rock_c": 80.0, "s_shard": 110.0}
const SW := {"s_fir_a": 4.8, "s_fir_b": 6.0, "s_fir_c": 3.6, "s_rock_a": 4.0, "s_rock_b": 5.0}


static func _add(b: Dictionary, k: String, xf: Transform3D) -> void:
	var fir := k.begins_with("s_fir")
	var near := ValleyTerrain.sample(xf.origin, 1)
	var br: bool = ValleyTerrain.sample(xf.origin, 2) >= TrackData.BR
	if near < ((8.0 if br else 9.6) if fir else (6.0 if br else 7.6)):
		return
	for t in _spots:
		if Vector2(xf.origin.x - t.x, xf.origin.z - t.z).length() < 6.6:
			return
	if not b.has(k):
		b[k] = []
	b[k].append(xf)


static func _side(d: TrackData, rng: RandomNumberGenerator, s: float, sd: float, ax: float, scl: float, sink := 0.1) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(scl, scl * rng.randf_range(0.92, 1.1), scl)), _g(d, s, sd * ax, -sink))


static func _scatter(tv: TrackView, node: Node3D, s0: float, s1: float, ci: int) -> void:
	var d := tv.data
	var rng := RandomNumberGenerator.new()
	rng.seed = 5200 + ci * 41
	var dn := clampf(tv.density, 0.35, 1.0)
	var b := {}
	for sd in [-1.0, 1.0]:
		var s := s0 + rng.randf() * 3.0
		while s < s1:
			var hw := d.half_w(s)
			if gorge_at(s).is_empty() and not _in(CAVE, s, 3.0) and not is_sky(s) and not _in(LAKE, s, 2.0):
				var r := rng.randf()
				if r < 0.62:
					_add(b, "s_drift", _side(d, rng, s, sd, hw + rng.randf_range(2.4, 5.0), rng.randf_range(0.6, 1.1), 0.12))
				elif r < 0.90:
					_add(b, "s_rock_c", _side(d, rng, s, sd, hw + rng.randf_range(2.6, 5.0), rng.randf_range(0.7, 1.1), 0.2))
				else:
					_add(b, "s_rock_a", _side(d, rng, s, sd, hw + rng.randf_range(4.0, 7.0), rng.randf_range(0.8, 1.2), 0.3))
			s += rng.randf_range(3.2, 6.0) / dn
		# التنوب: كثيف في الغابة، متباعد على المنحدر المفتوح
		var dense: bool = s0 >= 740.0 and s1 <= 902.0 or (s0 >= 20000.0 and s0 < 30000.0)
		var open: bool = _in(OPEN, 0.5 * (s0 + s1))
		s = s0 + rng.randf_range(0.0, 5.0)
		while s < s1:
			var near := rng.randf_range(9.6, 13.0) if dense else rng.randf_range(14.0, 26.0) if open else rng.randf_range(11.5, 16.0)
			if _in(LAKE, s, 3.0):
				near = LAKE_W + rng.randf_range(4.0, 14.0)
			elif is_sky(s):
				near = rng.randf_range(16.0, 30.0)
			if gorge_at(s).is_empty() and not (_in(CAVE, s, 6.0) and near < 18.0) and s > -46.0:
				_add(b, ["s_fir_a", "s_fir_b", "s_fir_c", "s_fir_a"][rng.randi() % 4], _side(d, rng, s, sd, near, rng.randf_range(0.85, 1.2), 0.3))
			s += rng.randf_range(5.0, 8.5) if dense else rng.randf_range(10.0, 17.0)
		s = s0 + rng.randf() * 6.0 if s0 < TrackData.BR else 1e9
		while s < s1:
			var ax := rng.randf_range(24.0, 46.0)
			if ValleyTerrain.sample(_p(d, s, sd * ax), 1) > 17.0 and gorge_at(s).is_empty():
				if _in(LAKE, s, 3.0):
					ax += 8.0
				_add(b, ["s_fir_a", "s_fir_b", "s_fir_b"][rng.randi() % 3], _side(d, rng, s, sd, ax, rng.randf_range(1.0, 1.55), 0.3))
			s += rng.randf_range(7.0, 12.0) / dn
	var cs: Array = []
	for k in SW.keys():
		for xf in b.get(k, []):
			var w: float = float(SW[k]) * (xf as Transform3D).basis.get_scale().x
			cs.append(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(w, w, 1.0)), (xf as Transform3D).origin + Vector3(0, 0.40, 0)))
	if not cs.is_empty():
		var cq := QuadMesh.new()
		cq.size = Vector2.ONE
		tv._mmi(cq, cs, [], WaterfallArt.shadow_mat(), node, false)
	for k in b.keys():
		if (k as String).begins_with("s_fir"):
			ValleyKit.many(k, b[k], node, "snow", true, 60.0)
			ValleyKit.many(k + "_lo", b[k], node, "snow", false, 190.0, [], 60.0)
		else:
			ValleyKit.many(k, b[k], node, "snow", k != "s_drift", float(VIS.get(k, 110.0)))


# ------------------------------------------------------------------ حواف الطريق
static func _edge_xf(d: TrackData, s: float, sd: float, off: float, L := 4.0) -> Transform3D:
	var rx := d.half_w(s + L * 0.5) + off
	var a := _p(d, s, sd * rx)
	var b := _p(d, s + L, sd * rx)
	var xv := (b - a).normalized()
	var zv := d.right(s + L * 0.5)
	var yv := zv.cross(xv).normalized()
	if yv.y < 0.0:
		yv = -yv
	return Transform3D(Basis(xv * (a.distance_to(b) / L), yv, xv.cross(yv).normalized()), (a + b) * 0.5)


static func _edges(d: TrackData, node: Node3D, s0: float, s1: float) -> void:
	var fence: Array = []
	var wall: Array = []
	var fr: Array = []
	var fb: Array = []
	var s := ceilf(s0 / 4.0) * 4.0
	while s < s1:
		var sm := s + 2.0
		for sd in [-1.0, 1.0]:
			if d.side_room(sm, sd) < 0.6 or not gorge_at(sm).is_empty() or _in(CAVE, sm, 4.0) or (s >= TrackData.BR and s + 4.0 > s1 + 0.1):
				continue
			var cv := d.curve_at(sm)
			if is_sky(sm):
				if not (d.solid_at(sm, sd * 4.0)):
					continue
				wall.append(_edge_xf(d, s, sd, 0.42))
			elif _in(LAKE, sm):
				if int(s) % 12 == 0:
					(fr if int(s) % 24 == 0 else fb).append(Transform3D(Basis(Vector3.UP, yaw_of(d, s)), _p(d, s, sd * 6.7)))
			elif s < TrackData.BR and (sm < 52.0 or sm > 1380.0 or absf(cv) > 0.010 and signf(cv) != sd) or (s >= TrackData.BR and TrackData.br_of(s) == 2 and sd > 0.0):
				fence.append(_edge_xf(d, s, sd, 0.42))
		s += 4.0
	ValleyKit.many("s_parapet", wall, node, "snow", true, 170.0)
	ValleyKit.many("s_fence", fence, node, "snow", true, 130.0)
	ValleyKit.many("s_flag_r", fr, node, "snow", false, 130.0)
	ValleyKit.many("s_flag_b", fb, node, "snow", false, 130.0)


# ------------------------------------------------------------------ معالم المقاطع
static func _landmarks(tv: TrackView, node: Node3D, s0: float, s1: float) -> void:
	var d := tv.data
	var inr := func(s: float) -> bool: return s >= s0 and s < s1
	for i in range(CABINS.size()):
		var c: Array = CABINS[i]
		if inr.call(c[0]):
			ValleyKit.node("s_cabin_a" if c[2] == 0 else "s_cabin_b", Transform3D(Basis(Vector3.UP, yaw_of(d, c[0]) + (PI * 0.5 if c[1] < 0.0 else -PI * 0.5) + (hash1(c[0], 1.0) - 0.5) * 0.5).scaled(Vector3.ONE * 1.12), _g(d, c[0], c[1] * 14.5, -0.15)), node, "snow")
	# رجال الثلج
	for q in [[58.0, 1.0], [150.0, 1.0], [768.0, 1.0], [808.0, 1.0], [858.0, -1.0], [890.0, 1.0], [1376.0, -1.0], [1436.0, 1.0], [1486.0, 1.0], [TrackData.br_s(1, 40.0), -1.0], [TrackData.br_s(1, 64.0), 1.0], [TrackData.br_s(1, 88.0), -1.0]]:
		if inr.call(q[0]) and d.side_room(q[0], q[1]) > 4.5:
			var x: float = d.half_w(q[0]) + 2.9
			ValleyKit.node("s_snowman", Transform3D(Basis(Vector3.UP, yaw_of(d, q[0]) + float(q[1]) * -0.5).scaled(Vector3.ONE * (0.95 + 0.25 * hash1(q[0], 2.0))), _g(d, q[0], float(q[1]) * x, -0.1)), node, "snow")
	# فوانيس ورايات
	var lamps: Array = []
	var glows: Array = []
	var ban: Array = []
	var s := ceilf(s0 / 14.0) * 14.0
	while s < s1:
		var town := s < 62.0 or (s > 1384.0 and s < TrackData.BR) or is_sky(s) or (s > 740.0 and s < 896.0) or (s >= TrackData.br_s(1, 0.0) and s < TrackData.br_s(2, 0.0))
		if town and s > -30.0:
			var sd := 1.0 if int(s / 14.0) % 2 == 0 else -1.0
			if d.side_room(s, sd) > 3.0:
				var off := d.half_w(s) + (0.55 if is_sky(s) else 1.35)
				var by := yaw_of(d, s) + (0.0 if sd < 0.0 else PI)
				var base := _p(d, s, sd * off, 0.55 if is_sky(s) else 0.0) if is_sky(s) else _g(d, s, sd * off)
				lamps.append(Transform3D(Basis(Vector3.UP, by), base))
				glows.append(Transform3D(Basis.from_scale(Vector3.ONE * 3.2), base + Basis(Vector3.UP, by) * Vector3(1.12, 2.95, 0)))
		s += 14.0
	for q in range(1488, 1560, 12):
		if inr.call(float(q)):
			for sd in [-1.0, 1.0]:
				ban.append(Transform3D(Basis(Vector3.UP, yaw_of(d, q) + (0.0 if sd < 0.0 else PI)), _g(d, q, sd * 7.6)))
	for q in [12.0, 36.0, 60.0, 144.0, 332.0, 600.0, 724.0, 900.0, 1150.0, 1198.0, 1300.0, 1386.0]:
		if inr.call(q):
			for sd in [-1.0, 1.0]:
				if d.side_room(q, sd) > 4.0:
					ban.append(Transform3D(Basis(Vector3.UP, yaw_of(d, q) + (0.0 if sd < 0.0 else PI)), _g(d, q, sd * 7.9)))
	ValleyKit.many("s_lamp", lamps, node, "snow", false, 140.0)
	ValleyKit.many("s_banner", ban, node, "snow", true, 140.0)
	if not glows.is_empty():
		var gq := QuadMesh.new()
		gq.size = Vector2.ONE
		tv._mmi(gq, glows, [], _glow_mat("gw", Color(1.0, 0.66, 0.28, 0.60), true), node, false)
	# جروف القناة وشلالاتها المتجمدة
	var cl := {"s_cliff_a": [], "s_cliff_b": [], "s_cliff_c": []}
	var k := 0
	s = ceilf(s0 / 7.0) * 7.0
	while s < s1:
		k = int(s / 7.0)
		var chute := in_any(CHUTES, s)
		var ravine: bool = s >= TrackData.BR and TrackData.br_of(s) == 0 and fposmod(s, TrackData.BR) > 42.0 and fposmod(s, TrackData.BR) < 152.0
		if chute or ravine:
			for sd in [-1.0, 1.0]:
				var h := hash1(s, sd)
				var near_fall := false
				for f in FALLS:
					if f[1] == sd and absf(f[0] - s) < 8.0:
						near_fall = true
				var x := d.half_w(s) + (6.8 if ravine else 10.0) + h * 1.5 + (2.0 if near_fall else 0.0)
				var p := _g(d, s, sd * x, -1.6)
				if ValleyTerrain.sample(p, 1) < x - 2.4 or (ravine and h < 0.18) or (chute and h < 0.12 and not near_fall):
					continue
				# لا جرف يحجب الطريق المقابل من المنعطف نفسه أو يخترق الجسر
				if ravine and absf(ValleyTerrain.sample(p, 2)) < TrackData.BR and ValleyTerrain.sample(p, 1) < 13.0:
					continue
				var nm: String = ["s_cliff_a", "s_cliff_c", "s_cliff_b", "s_cliff_c"][k % 4] if chute else ["s_cliff_c", "s_cliff_a"][k % 2]
				cl[nm].append(Transform3D(Basis(Vector3.UP, ValleyArt._face(d, s, sd) + (h - 0.5) * 0.3).scaled(Vector3(1.0, 0.72 + 0.3 * h, 1.0)), p))
		s += 7.0
	for kk in cl.keys():
		ValleyKit.many(kk, cl[kk], node, "snow", true)
	for f in FALLS:
		if inr.call(f[0]):
			var p := _g(d, f[0], f[1] * 14.0, -0.5)
			_icefall(node, p, ValleyArt._face(d, f[0], f[1]), f[2], f[3] * 0.92, 1.8)
	# مدخلا الكهف
	for e in [[CAVE[0], 1.0], [CAVE[1], -1.0]]:
		if inr.call(e[0]):
			ValleyKit.node("s_ark", Transform3D(Basis(Vector3.UP, yaw_of(d, e[0]) + (0.0 if e[1] > 0.0 else PI)), _p0(d, e[0], 0.0, 0.1)), node, "snow")
			var w: Array = []
			for q in [14.5, 21.0, 28.0, 35.0]:
				for sd in [-1.0, 1.0]:
					var pw: Vector3 = _p0(d, e[0], sd * float(q), -1.0) + d.forward(e[0]) * (1.5 + q * 0.07) * float(e[1])
					if ValleyArt._clear_of_road(d, pw, e[0], 11.0) and ValleyTerrain.sample(pw, 1) > 10.0:
						w.append(Transform3D(Basis(Vector3.UP, yaw_of(d, e[0]) + (0.0 if e[1] > 0.0 else PI)), pw))
			ValleyKit.many("s_cliff_b", w, node, "snow", true)
	# بلورات قليلة كما في الصورة: عند مدخلي الكهف وفي وادي الجليد فقط
	var sh: Array = []
	for q in [[1200.0, 1.0], [1296.0, -1.0], [TrackData.br_s(0, 56.0), 1.0], [TrackData.br_s(0, 96.0), -1.0], [TrackData.br_s(0, 128.0), 1.0]]:
		if inr.call(q[0]) and d.side_room(q[0], q[1]) > 4.0:
			sh.append(Transform3D(Basis(Vector3.UP, q[0]), _g(d, q[0], float(q[1]) * (d.half_w(q[0]) + 2.6), -0.1)))
	ValleyKit.many("s_shard", sh, node, "snow_glow", false, 130.0)
	# لافتات المنعطفات
	s = ceilf(s0 / 9.0) * 9.0
	while s < s1:
		var tn := d.curve_at(s)
		if absf(tn) > 0.013 and gorge_at(s).is_empty() and not _in(CAVE, s, 6.0) and not is_sky(s) and not _in(LAKE, s):
			var side := -signf(tn)
			if d.side_room(s, side) > 2.5:
				ValleyKit.node("s_arrow_r" if tn > 0.0 else "s_arrow_l", Transform3D(Basis(Vector3.UP, yaw_of(d, s) - side * 0.35), _g(d, s, side * (d.half_w(s) + 1.8), 0.0)), node, "snow")
		s += 9.0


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
					f.basis = f.basis * Basis.from_scale(Vector3(ln / n / 4.0, 1.0, 1.0))
					var pc := ValleyKit.node("s_log" if o.type == "log" else "s_beam", f, node, "snow" if o.type == "log" else "snow|near")
					if o.type == "vine":
						pc.mesh = ValleyKit.beam("s_beam", i == 0, i == n - 1)
			"crate":
				var f2 := tv._frame_xf(so, o.x, 0.0)
				f2.basis = f2.basis * Basis(Vector3.UP, (hash1(so, 1.0) - 0.5) * 0.6) * Basis.from_scale(Vector3.ONE * 1.18)
				tv.crate_nodes[tv.crate_key(o)] = [ValleyKit.node("s_ice", f2, node, "snow_ice")]
			"roller", "ball":
				var rn := Node3D.new()
				rn.transform = tv._frame_xf(so, o.get("cx", o.x if o.has("x") else 0.0), 0.0)
				node.add_child(rn)
				var r: float = 1.05 if o.type == "roller" else 1.40
				var mi := ValleyKit.node("s_ball", Transform3D(Basis.from_scale(Vector3.ONE * r), Vector3(0, r * 0.95, 0)), rn, "snow")
				ValleyKit.ground_shadow(rn, r)
				tv.roller_nodes.append({"node": rn, "o": o, "ball": mi})
			"hammer":
				if o.px < 0.0:
					ValleyKit.node("s_gantry", tv._frame_xf(so, 0.0, 0.0), node, "snow")
				var pv := Node3D.new()
				pv.transform = tv._frame_xf(so, o.px, o.pivot_y)
				node.add_child(pv)
				ValleyKit.node("s_iceball", Transform3D(Basis(), Vector3(0, -float(o.len), 0)), pv, "snow_ice")
				tv.hammer_pivots.append({"node": pv, "o": o})
	for p in d.pads:
		if p.s >= s0 and p.s < s1 and not p.has("ramp"):
			var pf := tv._frame_xf(p.s, p.x, 0.0)
			pf.basis = pf.basis * Basis(Vector3.UP, PI)
			ValleyKit.node("pad", pf, node, "pad", false)
	for l in d.launches:      # منصة الإقلاع: ثلاثة منحدرات جليدية متلاصقة على كامل العرض
		if l.s >= s0 and l.s < s1:
			for x in (TrackData.COLX if l.s < TrackData.BR else [-2.2, 2.2]):
				var c := d.center(float(l.s) + 1.4) + d.right(l.s) * float(x) + Vector3(0, d.base_h(float(l.s) - 4.6, 0.0) + 0.05, 0)
				var lf := d.frame(l.s)
				lf.origin = c + Vector3(0, 0.0, 0)
				ValleyKit.node("s_kicker", Transform3D(lf.basis * Basis.from_scale(Vector3(1.04, 0.86, 1.55)), c), node, "snow_glow", false)
	for q in d.kickers:
		if q.s >= s0 and q.s < s1:
			var kf := d.frame(float(q.s) - TrackData.KICK_LEN * 0.5)
			kf.origin = d.center(q.s) + d.right(q.s) * float(q.x) + Vector3(0, d.base_h(q.s, q.x), 0)
			ValleyKit.node("s_kicker", kf, node, "snow_glow", true)
	for q in d.gates:
		if q.s >= s0 and q.s < s1:
			var red := d.gates.find(q) % 2 == 0
			for sd in [-1.0, 1.0]:
				var gf := d.frame(q.s)
				gf.origin = _p(d, q.s, clampf(float(q.x) + sd * 1.85, -6.2, 6.2))
				if sd > 0.0:
					gf.basis = gf.basis * Basis(Vector3.UP, PI)
				ValleyKit.node("s_flag_r" if red else "s_flag_b", gf, node, "snow_flag", false)
			var gq := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(3.4, 1.6)
			gq.mesh = qm
			gq.material_override = _glow_mat("gr" if red else "gbl", Color(1.0, 0.35, 0.30, 0.55) if red else Color(0.25, 0.60, 1.0, 0.55), false)
			var qf := d.frame(q.s)
			qf.basis = qf.basis * Basis(Vector3.RIGHT, -PI * 0.5)
			qf.origin = _p(d, q.s, q.x, 0.09)
			gq.transform = qf
			gq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(gq)
	for q in d.rails_ice:
		if q.s0 >= s0 and q.s0 < s1:
			_rail_mesh(d, node, q)
	for g in [26.0, TrackData.FINISH_S]:
		if g >= s0 and g < s1:
			ValleyKit.node("s_gate", tv._frame_xf(g, 0.0, 0.0), node, "snow")


## سكة الانزلاق: أنبوب جليد مضيء فوق قوائم خشبية، يبدأ من الأرض.
static func _rail_mesh(d: TrackData, node: Node3D, q: Dictionary) -> void:
	var st := ValleyArt._st()
	var n := 8
	var posts: Array = []
	var s: float = q.s0
	var pt := func(sv: float) -> Vector3: return d.world(sv, q.x, d.base_h(sv, q.x) + TrackData.rail_y(q, sv) - 0.10)
	while s < float(q.s1) - 0.01:
		var sn := minf(s + 1.0, q.s1)
		var a: Vector3 = pt.call(s)
		var b: Vector3 = pt.call(sn)
		var r := d.right(s)
		for k in range(n):
			var v := []
			for e in [[a, k], [b, k], [b, k + 1], [a, k + 1]]:
				var an := TAU * float(e[1]) / n
				v.append((e[0] as Vector3) + r * cos(an) * 0.15 + Vector3.UP * sin(an) * 0.15)
			var stripe := int(floorf(s)) % 4 < 2
			ValleyArt._quad(st, v, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Color(0.35, 0.85, 1.0) if stripe else Color(0.92, 0.99, 1.0))
		if int(roundf(s - float(q.s0))) % 4 == 3:
			posts.append(ValleyArt._strut(a, a - Vector3(0, TrackData.rail_y(q, s) + 0.3, 0), 0.12))
		s = sn
	ValleyArt._commit(node, st, _rail_mat(), true)
	ValleyKit.many("pole", posts, node, "snow", true, 110.0)
	for e in [q.s0, q.s1]:
		ValleyKit.node("s_ball", Transform3D(Basis.from_scale(Vector3.ONE * 0.24), pt.call(e)), node, "snow_glow", false)


static func _rail_mat() -> Material:
	if not _m.has("rail"):
		var m: ShaderMaterial = _rock_mat().duplicate()
		m.set_shader_parameter("emit", 0.55)
		m.set_shader_parameter("grain", 0.05)
		_m["rail"] = m
	return _m["rail"]


# ------------------------------------------------------------------ التلفريك والشفق
const LIFTS := [[52.0, 332.0, 30.0], [900.0, 1140.0, -31.0]]       # [من s، إلى s، الجانب]


static func _lift(tv: TrackView, far: Node3D) -> void:
	var d := tv.data
	var list: Array = []
	for l in LIFTS:
		var tops: Array = []
		var a := d.center(l[0]) + d.right_flat(l[0]) * float(l[2])
		var b := d.center(l[1]) + d.right_flat(l[1]) * float(l[2])
		var n := int(ceil(a.distance_to(b) / 48.0))
		var yw := atan2((a - b).x, (a - b).z)
		var tw: Array = []
		for i in range(n + 1):
			var p := a.lerp(b, float(i) / n)
			if ValleyTerrain.sample(p, 1) < 12.0:      # برج على الطريق: أزحه جانبًا
				continue
			p.y = ValleyTerrain.sample(p)
			tops.append(p + Vector3(0, 20.0, 0))
			tw.append(Transform3D(Basis(Vector3.UP, yw), p))
		ValleyKit.many("s_tower", tw, far, "snow", false, 260.0)
		var st := ValleyArt._st()
		var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		var side := Vector3(cos(yw), 0, -sin(yw))
		for i in range(tops.size() - 1):
			for sd in [-2.1, 2.1]:
				var o: Vector3 = side * float(sd)
				var u := Vector3(0, 0.10, 0)
				ValleyArt._quad(st, [tops[i] + o, tops[i + 1] + o, tops[i + 1] + o + u, tops[i] + o + u], z, z, Color(0.08, 0.11, 0.22))
		ValleyArt._commit(far, st, _rock_mat())
		for i in range(5):
			for sd in [-2.1, 2.1]:
				var g := ValleyKit.node("s_gondola", Transform3D(Basis(Vector3.UP, yw), tops[0]), far, "snow", false)
				g.visibility_range_end = 230.0
				list.append({"n": g, "tops": tops, "o": side * float(sd), "u": (i + (0.5 if sd > 0.0 else 0.0)) / 5.0, "dir": signf(sd)})
	tv.set_meta("lift", list)


static func _aurora(tv: TrackView, far: Node3D) -> void:
	var root := Node3D.new()
	far.add_child(root)
	for q in [[300.0, 62.0, 95.0, 0.4, 2.3, 0.0], [330.0, 92.0, 110.0, 3.4, 2.1, 4.0]]:
		var st := ValleyArt._st()
		var n := 44
		for i in range(n):
			var v := []
			var uv := []
			for e in [[i, 0], [i + 1, 0], [i + 1, 1], [i, 1]]:
				var u := float(e[0]) / n
				var an: float = q[3] + q[4] * u
				v.append(Vector3(cos(an) * q[0], q[1] + q[2] * float(e[1]), sin(an) * q[0]))
				uv.append(Vector2(u, 1.0 - float(e[1])))
			ValleyArt._quad(st, v, uv, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/aurora.gdshader")
		m.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
		m.set_shader_parameter("seed", q[5])
		var mi := ValleyArt._commit(root, st, m, false, false)
		mi.extra_cull_margin = 4096.0
	tv.set_meta("aurora", root)


# ------------------------------------------------------------------ البعيد
static func build_far(tv: TrackView) -> void:
	var d := tv.data
	var far := Node3D.new()
	far.name = "Far"
	tv.add_child(far)
	tv.far_nodes = far
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var pm := PlaneMesh.new()
	pm.size = Vector2(760, 760)
	var pl := MeshInstance3D.new()
	pl.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color("5f86c8")
	pl.material_override = gm
	pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pl.extra_cull_margin = 4096.0
	far.add_child(pl)
	tv.art_plane = pl
	var ms := {"s_mount_a": [], "s_mount_b": []}
	for i in range(34):
		var s := float(i) * 47.0
		var sd := -1.0 if i % 2 == 0 else 1.0
		for lat in [170.0, 210.0, 260.0]:
			var p: Vector3 = d.center(s) + d.right_flat(s) * (sd * (lat + rng.randf_range(-15.0, 15.0)))
			if tv._dist_to_track(p) > 128.0:
				p.y = d.road_y(s) - 26.0
				var sc := rng.randf_range(0.75, 1.15)
				ms["s_mount_a" if i % 3 else "s_mount_b"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.25), sc)), p))
				break
	for k in ms.keys():
		ValleyKit.many(k, ms[k], far, "snow_far", false)
	ValleyTerrain.build(tv, far)
	_lift(tv, far)
	if Settings.quality != Settings.Quality.LOW:
		_aurora(tv, far)
	# ندف ثلج حول اللاعب
	var sn := CPUParticles3D.new()
	sn.amount = int(90 * clampf(tv.density, 0.4, 1.0))
	sn.lifetime = 5.0
	sn.preprocess = 5.0
	sn.local_coords = false
	sn.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sn.emission_box_extents = Vector3(18, 6, 26)
	sn.direction = Vector3(0.5, -1.0, 0.2)
	sn.spread = 25.0
	sn.gravity = Vector3(0, -0.4, 0)
	sn.initial_velocity_min = 0.8
	sn.initial_velocity_max = 1.9
	sn.scale_amount_min = 0.5
	sn.scale_amount_max = 1.2
	var fq := QuadMesh.new()
	fq.size = Vector2(0.10, 0.10)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_texture = WaterfallArt._radial(Color(1, 1, 1, 1))
	fm.albedo_color = Color(1, 1, 1, 0.95)
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.billboard_keep_scale = true
	fq.material = fm
	sn.mesh = fq
	sn.extra_cull_margin = 200.0
	far.add_child(sn)
	tv.set_meta("leaves", sn)


static func follow(tv: TrackView, s: float) -> void:
	var c := tv.data.center(s)
	if tv.has_meta("leaves"):
		(tv.get_meta("leaves") as Node3D).global_position = _p0(tv.data, s + 14.0, 0.0, 6.0)
		(tv.get_meta("leaves") as CPUParticles3D).emitting = not _in(CAVE, s, 6.0)
	if tv.has_meta("aurora"):
		(tv.get_meta("aurora") as Node3D).position = c
	if tv.has_meta("lift"):
		var t := Time.get_ticks_msec() * 0.001
		for g in tv.get_meta("lift"):
			var tops: Array = g.tops
			var u := fposmod(float(g.u) + t * 0.022 * float(g.dir), 1.0) * (tops.size() - 1)
			var i := mini(int(u), tops.size() - 2)
			(g.n as Node3D).position = (tops[i] as Vector3).lerp(tops[i + 1], u - i) + g.o
			(g.n as Node3D).rotation.z = sin(t * 1.3 + float(g.u) * 20.0) * 0.05
	if tv.art_plane:
		tv.art_plane.position = Vector3(c.x, c.y - 48.0, c.z)
