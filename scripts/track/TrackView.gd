class_name TrackView
extends Node3D
## المشهد المرئي للمسار: ألواح، حبال، ديكور، عقبات، عملات، عناصر بعيدة. يعتمد MultiMesh وتقسيم الأجزاء (Chunks).

const COL_W_VIS := 4.2
const CHUNK := 60.0
const WATER_Y := -24.0

signal meteor_hit(pos: Vector3, s: float)

var data: TrackData
var density := 1.0
var chunks: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var crate_nodes: Dictionary = {}     # id(obstacle) -> Array[Node3D]
var roller_nodes: Array = []         # [{node, o}]
var hammer_pivots: Array = []        # [{node, o}]
var far_nodes: Node3D
var water: MeshInstance3D
var valley := false                  # وادي الشلالات المجسم (التخطيط 4)
var flood_nodes: Array = []          # ألواح مدّ الحمم {n, lap}
var meteors: Array = []              # حجارة تسقط {o, ring, rock, trail, root}
var tiles: Array = []                # مربعات تضاريس الوادي {n, c}
var _ranges: Array = []              # [s0, s1] لكل شريحة
var _ch_pts: Array = []              # نقاط كل شريحة لحساب بعدها الحقيقي (المسار يمر فوق نفسه)
var art := false                     # حلبة الشلالات الفنية (التخطيط 3)
var art_ring: MeshInstance3D
var art_plane: MeshInstance3D
var _coin_xf: Array[Transform3D] = []
var fade: Fade


func build(p_data: TrackData, p_density: float, progress: Callable = Callable()) -> void:
	data = p_data
	density = p_density
	art = TrackData.layout == 3
	valley = TrackData.is_kit()
	_rng.seed = 20261122
	var cl := 56.0 if TrackData.is_volcano() else CHUNK      # 11 شريحة تمامًا في كل لفة
	var n_chunks := int(ceil(TrackData.LENGTH / cl))
	for ci in range(n_chunks):
		_ranges.append(Vector2(ci * cl, minf((ci + 1) * cl, TrackData.LENGTH + (0.0 if TrackData.is_volcano() else 20.0))))
	if TrackData.has_warps():      # الشريحة لا تعبر بوابة
		var out: Array = []
		for rg in _ranges:
			var a: float = rg.x
			for w in data.warps:
				if float(w) > a and float(w) < rg.y:
					out.append(Vector2(a, float(w) - 0.02))
					a = float(w)
			out.append(Vector2(a, float(rg.y) - (0.02 if data.warps.has(rg.y) else 0.0)))
		_ranges = out
	for k in range(data.branches.size()):      # الطرق البديلة: شرائح خاصة بها
		var bl := float(data.branches[k].len)
		var q := 0.0
		while q < bl - 1.0:
			var e := bl if bl - q < CHUNK * 1.4 else q + CHUNK
			_ranges.append(Vector2(TrackData.br_s(k, q), TrackData.br_s(k, e)))
			q = e
	n_chunks = _ranges.size()
	for ci in range(n_chunks):
		var node := Node3D.new()
		node.name = "Chunk%d" % ci
		add_child(node)
		chunks.append(node)
		_build_chunk(ci, node)
		if progress.is_valid():
			await progress.call(float(ci + 1) / float(n_chunks + 2))
	_build_coins()
	if valley:
		TrackData.art().build_far(self)
	elif art:
		WaterfallArt.build_far(self)
	else:
		_build_far()
		_build_water()
	fade = Fade.new()
	add_child(fade)
	fade.setup(self)
	if progress.is_valid():
		await progress.call(1.0)


# ------------------------------------------------------------------ أدوات
func _mmi(mesh: Mesh, xfs: Array, cols: Array, mat: Material, parent: Node3D, shadow := false) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
		if mm.use_colors:
			mm.set_instance_color(i, cols[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	if mat != null:
		inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)


func _frame_xf(s: float, x: float, y: float = 0.0) -> Transform3D:
	var f := data.frame(s)
	if data.curls.size() > 0 and data.curl(s) > 0.0005:      # على جدار الأنبوب
		f = data.frame_at(s, x)
		f.origin += f.basis.y * y
	else:
		f.origin = data.center(s) + data.right(s) * x + Vector3.UP * y
	if data.has_heights:
		# ارتفاع العمود + ميل المنحدر الفعلي لسطحه (الألواح تتبع الصعود والهبوط)
		f.origin.y += data.deck_h(s, x)
		var a := atan2(data.deck_h(s + 0.6, x) - data.deck_h(s - 0.6, x), 1.2)
		if absf(a) > 0.001:
			f.basis = f.basis * Basis(Vector3.RIGHT, a)
	return f


func _place(s: float, x: float, y: float, yaw := 0.0, scl := 1.0) -> Transform3D:
	# موضع على مسافة جانبية مع محاذاة اتجاه المسار (للديكور)
	var origin := data.center(s) + data.right(s) * x
	origin.y = data.center(s).y + y
	var b := Basis(Vector3.UP, yaw + atan2(-data.forward(s).x, -data.forward(s).z)) * Basis.from_scale(Vector3.ONE * scl)
	return Transform3D(b, origin)


func _in_canyon(s: float) -> bool:
	for c in data.canyon:
		if s >= c[0] - 20.0 and s <= c[1] + 20.0:
			return true
	return false


# ------------------------------------------------------------------ جزء المسار
## خطان متقطعان خفيفان يوضحان المسارات الثلاثة.
static var _lane_mat: StandardMaterial3D


func _lane_marks(node: Node3D, s0: float, s1: float) -> void:
	if _lane_mat == null:
		_lane_mat = StandardMaterial3D.new()
		_lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_lane_mat.vertex_color_use_as_albedo = true
		_lane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_lane_mat.render_priority = 1
	var st := ValleyArt._st()
	var z := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var any := false
	var w := 0.07
	var s := ceilf(maxf(s0, 28.0) / 5.0) * 5.0
	while s < s1 - 2.0 and (s0 >= TrackData.BR or s < TrackData.FINISH_S):
		var br := s >= TrackData.BR
		var cx := 1.3 if br else 2.0
		if not data.is_wing(s) and data.curl(s) < 0.01:
			for sd in [-1.0, 1.0]:
				if data.solid_at(s, sd * (cx - 0.3)) and data.solid_at(s + 2.0, sd * (cx - 0.3)) and data.solid_at(s, sd * (cx + 0.3)) and data.solid_at(s + 2.0, sd * (cx + 0.3)) and absf(data.deck_h(s, sd * (cx - 0.3)) - data.deck_h(s, sd * (cx + 0.3))) < 0.1 and not data.on_main(s, sd * cx) and not data.on_main(s + 2.0, sd * cx):
					any = true
					var x: float = sd * cx
					ValleyArt._quad(st, [ValleyArt._p(data, s, x - w, 0.07), ValleyArt._p(data, s, x + w, 0.07), ValleyArt._p(data, s + 2.0, x + w, 0.07), ValleyArt._p(data, s + 2.0, x - w, 0.07)], z, z, Color(1, 1, 1, 0.34))
		s += 5.0
	if any:
		ValleyArt._commit(node, st, _lane_mat, false, false)


func _build_chunk(ci: int, node: Node3D) -> void:
	var s0: float = _ranges[ci].x
	var s1: float = _ranges[ci].y
	if valley:
		TrackData.art().build_chunk(self, node, s0, s1, ci)
		if Settings.lane_mode:
			_lane_marks(node, s0, s1)
		TrackData.art().build_obstacles(self, s0, s1, node)
		if ci == 0:
			var pre2 := Node3D.new()
			pre2.name = "Behind"
			node.add_child(pre2)
			TrackData.art().build_chunk(self, pre2, -56.0, 0.0, -1)
		return
	if art:
		WaterfallArt.build_chunk(self, node, s0, s1, ci)
		if ci == 0:
			# الطريق والغابة خلف خط الانطلاق (عقدة مستقلة: تُستبعد من الرسم فور الانطلاق)
			var pre := Node3D.new()
			pre.name = "Behind"
			node.add_child(pre)
			WaterfallArt.build_chunk(self, pre, -56.0, 0.0, -1)
		WaterfallArt.relief(self, node, s0, s1)
		_build_obstacles(s0, s1, node)
		return
	var boards: Array = []
	var board_cols: Array = []
	var stringers: Array = []
	var posts: Array = []
	var pennants: Array = []
	var s := s0
	while s < s1:
		var sm := s + 0.5
		for col in range(3):
			if data.solid_at(sm, TrackData.COLX[col]):
				var f := _frame_xf(sm, TrackData.COLX[col], 0.0)
				boards.append(f)
				var v := 0.9 + 0.12 * float((int(s) * 7 + col * 3) % 5) / 4.0
				var tint := Color(v, v * 0.97, v * 0.93)
				if int(s) % 2 == 0:
					tint = tint.darkened(0.05)
				if Toon.premium_enabled:
					# خشب معتّق: بني رمادي بتفاوت بين الألواح (بدل الأصفر الساطع)
					var wv := 0.52 + 0.20 * float((int(s) * 13 + col * 7) % 9) / 8.0
					tint = Color(wv * 0.95, wv * 0.78, wv * 0.60)
				board_cols.append(tint)
		s += 1.0
	# العوارض السفلية
	s = s0 + 3.0
	while s < s1:
		for xx in [-4.8, 0.0, 4.8]:
			if data.solid_at(s, xx):
				stringers.append(_frame_xf(s, xx, 0.0))
		s += 6.0
	var lanterns: Array = []
	# الأعمدة والحبال
	s = s0
	while s < s1:
		for sd in [-1.0, 1.0]:
			if data.solid_at(s, sd * 4.0):
				posts.append(_frame_xf(s, sd * 6.25, 0.0))
				if int(round(s / 3.0)) % 5 == 0:
					pennants.append(_frame_xf(s, sd * 6.25, 1.4))
				if int(round(s / 3.0)) % 4 == 0 and density >= 0.5:
					lanterns.append(_frame_xf(s, sd * 6.25, 0.0))
		s += 3.0
	_mmi(TrackProtos.get_mesh("board_p" if Toon.premium_enabled else "board"), boards, board_cols, Toon.textured(1, 0.34), node, false)
	_mmi(TrackProtos.get_mesh("stringer"), stringers, [], Toon.textured(1, 0.34), node, false)
	_mmi(TrackProtos.get_mesh("post_p" if Toon.premium_enabled else "post"), posts, [], Toon.textured(1, 0.34), node, true)
	if not Toon.premium_enabled:
		_mmi(TrackProtos.get_mesh("pennant"), pennants, [], Toon.double_sided(false), node, false)
		_mmi(TrackProtos.get_mesh("lantern"), lanterns, [], Toon.solid(false), node, false)
	_build_ropes(s0, s1, node)
	if data.has_heights:
		_build_relief(s0, s1, node)   # Graybox: كتل صخرية وأنفاق وجدران بدل الديكور
	else:
		_build_scenery(s0, s1, node, ci)
	if Toon.premium_enabled and not data.has_heights:
		_build_premium_props(s0, s1, node)
		_build_ruins(s0, s1, node)
	_build_obstacles(s0, s1, node)


# ------------------------------------------------------------------ أطلال حجرية (بريميوم فقط): بوابة عند البداية وبوابة المعبد قبل المنعطف الثالث
const RUIN_GATES := [22.0, 262.0]
static var _ruin_mesh: ArrayMesh
static var _ruin_deco: ArrayMesh


static func _stone(v: float, rng: RandomNumberGenerator) -> Color:
	var w := v * rng.randf_range(0.9, 1.1)
	return Color(w * 0.98, w * 0.97, w * 0.90)


static func _ruin_meshes() -> void:
	if _ruin_mesh != null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var mb := MeshBuilder.new()
	for sx in [-1.0, 1.0]:
		var px: float = sx * 9.2
		mb.add_rbox(Vector3(3.0, 1.2, 3.0), 0.12, _stone(0.55, rng), Transform3D(Basis.IDENTITY, Vector3(px, -1.4, 0)), 3)
		mb.add_rbox(Vector3(2.0, 8.4, 2.0), 0.15, _stone(0.62, rng), Transform3D(Basis(Vector3.UP, sx * 0.05), Vector3(px, 3.4, 0)), 3)
		mb.add_rbox(Vector3(2.6, 0.8, 2.6), 0.12, _stone(0.58, rng), Transform3D(Basis.IDENTITY, Vector3(px, 7.9, 0)), 3)
		# حلقات حجرية تكسر الاستقامة
		for k in range(3):
			mb.add_rbox(Vector3(2.25, 0.35, 2.25), 0.08, _stone(0.5, rng), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)), Vector3(px, 0.6 + k * 2.4, 0)), 2)
	# العتبة العلوية (مكسورة من جهة)
	mb.add_rbox(Vector3(14.0, 1.5, 2.2), 0.18, _stone(0.6, rng), Transform3D(Basis(Vector3.FORWARD, 0.0), Vector3(-2.4, 9.0, 0)), 3)
	mb.add_rbox(Vector3(6.0, 1.5, 2.2), 0.18, _stone(0.6, rng), Transform3D(Basis(Vector3.FORWARD, -0.06), Vector3(6.6, 8.95, 0)), 3)
	# كتل ساقطة بجوار العمود الأيمن
	mb.add_rbox(Vector3(2.6, 1.3, 1.8), 0.15, _stone(0.55, rng), Transform3D(Basis(Vector3.UP, 0.6), Vector3(13.2, -1.0, 1.6)), 3)
	mb.add_rbox(Vector3(1.8, 1.0, 1.6), 0.12, _stone(0.5, rng), Transform3D(Basis(Vector3.UP, -0.4), Vector3(14.6, -1.2, -1.2)), 3)
	_ruin_mesh = mb.build()
	# قطع أطلال متفرقة (جدار منهار وأعمدة قصيرة)
	var md := MeshBuilder.new()
	for k in range(5):
		var h := rng.randf_range(1.5, 4.5)
		md.add_rbox(Vector3(1.8, h, 1.8), 0.14, _stone(0.58, rng), Transform3D(Basis(Vector3.UP, rng.randf() * 0.4), Vector3(k * 3.4, h * 0.5 - 1.4, rng.randf_range(-0.6, 0.6))), 3)
		if rng.randf() < 0.6:
			md.add_rbox(Vector3(2.2, 0.7, 1.6), 0.1, _stone(0.52, rng), Transform3D(Basis(Vector3.UP, rng.randf() * 1.2), Vector3(k * 3.4 + 0.4, h - 1.1, 0.8)), 2)
	for k in range(4):
		md.add_rbox(Vector3(1.6, 0.9, 1.3), 0.12, _stone(0.5, rng), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(rng.randf_range(-1.0, 15.0), -1.3, rng.randf_range(2.0, 4.0))), 2)
	_ruin_deco = md.build()


func _build_ruins(s0: float, s1: float, node: Node3D) -> void:
	if _in_canyon(0.5 * (s0 + s1)):
		return
	_ruin_meshes()
	var gate_xfs: Array = []
	for g in RUIN_GATES:
		if g >= s0 and g < s1:
			gate_xfs.append(_place(g, 0.0, 0.0))
	var deco_xfs: Array = []
	# أطلال متفرقة على جانبي منطقة المعبد (إزاحة >= 11 م، المسار وما حوله خالٍ)
	var s_d := 268.0
	var k := 0
	while s_d < 340.0:
		if s_d >= s0 and s_d < s1:
			var sd := -1.0 if k % 2 == 0 else 1.0
			deco_xfs.append(_place(s_d, sd * (13.0 + float((k * 7) % 5)), 0.0, (0.0 if sd < 0 else PI) + 0.25 * float(k % 3)))
		s_d += 14.0
		k += 1
	var mat := Toon.premium(5)
	if gate_xfs.size() > 0:
		_mmi(_ruin_mesh, gate_xfs, [], mat, node, true)
	if deco_xfs.size() > 0:
		_mmi(_ruin_deco, deco_xfs, [], mat, node, true)


# ------------------------------------------------------------------ Graybox للتضاريس (layout 2)
## كتل تحت الأسطح المرتفعة، جدران وأسقف الأنفاق، وكتل الجبال فوقها. ألوان رمادية بسيطة للاختبار.
func _build_relief(s0: float, s1: float, node: Node3D) -> void:
	var mb := MeshBuilder.new()
	var rock := Color("7d7468")
	var rock_d := Color("5a544c")
	var ceil_c := Color("4a4640")
	var s := floorf(s0 / 4.0) * 4.0 + 2.0
	while s < s1:
		var up := data.forward(s)
		var yaw := atan2(-up.x, -up.z)
		for col in range(3):
			var cx: float = TrackData.COLX[col]
			if not data.solid_at(s, cx):
				continue
			var h := data.deck_h(s, cx)
			if h > 0.8 or data.has_heights and h < -0.8:
				# كتلة داعمة تحت السطح المرتفع (من السطح إلى القاع)
				var top := h - 0.3
				var bot := -10.0
				var base := data.center(s) + data.right(s) * cx
				var sz := Vector3(COL_W_VIS, top - bot, 4.1)
				var xf := Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, (top + bot) * 0.5, 0))
				mb.add_rbox(sz, 0.25, rock if int(s / 4.0) % 2 == 0 else rock_d, xf, 2)
		s += 4.0
	# أنفاق: سقف وجدار داخلي وخارجي + كتلة جبل
	for t in data.tunnels:
		if t.s1 < s0 or t.s0 > s1:
			continue
		var col: int = t.col
		var sgn := 1.0 if col == 2 else -1.0
		var ss := maxf(floorf(maxf(t.s0, s0) / 4.0) * 4.0 + 2.0, t.s0)
		while ss < minf(t.s1, s1):
			var up2 := data.forward(ss)
			var yaw2 := atan2(-up2.x, -up2.z)
			var dh2 := data.deck_h(ss, sgn * 4.0)
			var c0 := data.center(ss)
			var r0 := data.right(ss)
			var ch: float = t.height
			var basis := Basis(Vector3.UP, yaw2)
			# سقف (x من 2 إلى 7)
			mb.add_rbox(Vector3(5.6, 1.2, 4.1), 0.2, ceil_c, Transform3D(basis, c0 + r0 * (sgn * 4.6) + Vector3(0, dh2 + ch + 0.6, 0)), 2)
			# جدار داخلي (جهة الفراغ) وجدار خارجي
			if int(ss / 4.0) % 4 == 0:   # أعمدة داعمة كل 16 م بدل جدار كامل: نوافذ تُظهر المسار المجاور وتفتح المشهد
				mb.add_rbox(Vector3(1.1, ch + 1.6, 4.1), 0.15, rock_d, Transform3D(basis, c0 + r0 * (sgn * 1.9) + Vector3(0, dh2 + ch * 0.5 - 0.2, 0)), 2)
			mb.add_rbox(Vector3(1.4, ch + 1.6, 4.1), 0.15, rock, Transform3D(basis, c0 + r0 * (sgn * 6.9) + Vector3(0, dh2 + ch * 0.5 - 0.2, 0)), 2)
			ss += 4.0
	# كتل الجبل فوق الأنفاق
	for m in data.mounds:
		var sm0 := maxf(float(m.s0), s0)
		var sm1 := minf(float(m.s1), s1)
		if sm1 <= sm0:
			continue
		var sc := 0.5 * (float(m.s0) + float(m.s1))
		if sc < s0 or sc >= s1:
			continue   # كل كتلة تُرسم مرة واحدة في الشريحة التي تحوي منتصفها
		var cc := data.center(sc)
		var rr := data.right(sc)
		var xc := 0.5 * (float(m.x0) + float(m.x1))
		var up3 := data.forward(sc)
		var basis3 := Basis(Vector3.UP, atan2(-up3.x, -up3.z))
		var dh3 := data.deck_h(sc, 4.0 if xc > 0.0 else -4.0)
		var ch3: float = 6.5
		for t3 in data.tunnels:
			if t3.s0 >= float(m.s0) - 1.0 and t3.s0 <= float(m.s1):
				ch3 = float(t3.height)
		# كتلة الجبل فوق السقف (مستطيلة مدوّرة): لا تتداخل مع فراغ النفق
		var xf3 := Transform3D(basis3, cc + rr * xc + Vector3(0, dh3 + ch3 + 1.2 + 3.6, 0))
		mb.add_rbox(Vector3(float(m.x1) - float(m.x0), 7.2, float(m.s1) - float(m.s0)), 3.0, Color("6e7a5a"), xf3, 5, Color("8a9a6a"))
	if mb.vertex_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build()
	mi.material_override = Toon.solid(false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


func _build_ropes(s0: float, s1: float, node: Node3D) -> void:
	var mb := MeshBuilder.new()
	for sd in [-1.0, 1.0]:
		for lvl in [1.05, 0.55]:
			var pts: Array = []
			var s := s0
			while s <= s1 + 0.01:
				var sag := 0.14 * (1.0 - pow(fmod(s, 3.0) / 1.5 - 1.0, 2.0))
				pts.append(data.center(s) + data.right(s) * (sd * 6.25) + Vector3.UP * (lvl - sag + data.deck_h(s, sd * 5.0)))
				s += 0.75
			mb.add_tube(pts, 0.05, TrackProtos.ROPE, 5, Transform3D.IDENTITY, false, false)
	# عارضتان خشبيتان تحدّان حافتي الجسر (تعطيان عمقًا وتفصيلًا)
	for sd in [-1.0, 1.0]:
		var edge: Array = []
		var s2 := s0
		while s2 <= s1 + 0.01:
			edge.append(data.center(s2) + data.right(s2) * (sd * 6.6) + Vector3.UP * (-0.14 + data.deck_h(s2, sd * 5.0)))
			s2 += 3.0
		mb.add_tube(edge, 0.17, TrackProtos.WOOD_D, 6, Transform3D.IDENTITY, false, false)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build()
	mi.material_override = Toon.solid(false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


# ------------------------------------------------------------------ الديكور الجانبي
func _build_scenery(s0: float, s1: float, node: Node3D, ci: int) -> void:
	var palms_a: Array = []
	var palms_b: Array = []
	var bushes: Array = []
	var mush: Array = []
	var rocks_a: Array = []
	var rocks_b: Array = []
	var flowers: Array = []
	var pillars: Array = []
	var trees_r: Array = []
	var trees_c: Array = []
	var tufts: Array = []
	var flowers_b: Array = []
	var boulders: Array = []
	var d := density
	var canyon_here := _in_canyon(0.5 * (s0 + s1))
	# شريط الأرض الجانبي
	if not canyon_here:
		_build_ground_strip(s0, s1, node)
	var s := s0
	while s < s1:
		for sd in [-1.0, 1.0]:
			if canyon_here:
				if _rng.randf() < 0.22 * d:
					var xx: float = sd * _rng.randf_range(15.0, 34.0)
					pillars.append(_place(s + _rng.randf_range(0, 6), xx, -9.5, _rng.randf() * TAU, _rng.randf_range(0.8, 1.35)))
					var top_y := -1.6
					if _rng.randf() < 0.8 and not Toon.premium_enabled:
						(palms_a if _rng.randf() < 0.5 else palms_b).append(_place(s, xx + _rng.randf_range(-1.5, 1.5), top_y, _rng.randf() * TAU, _rng.randf_range(0.8, 1.2)))
				continue
			# أشجار النخيل
			if _rng.randf() < 0.30 * d and not Toon.premium_enabled:
				var xp: float = sd * _rng.randf_range(10.5, 26.0)
				(palms_a if _rng.randf() < 0.5 else palms_b).append(_place(s + _rng.randf_range(0, 5), xp, -1.0, _rng.randf() * TAU, _rng.randf_range(0.85, 1.35)))
			if _rng.randf() < 0.55 * d and not Toon.premium_enabled:
				bushes.append(_place(s + _rng.randf_range(0, 5), sd * _rng.randf_range(7.8, 16.0), -1.0, _rng.randf() * TAU, _rng.randf_range(0.7, 1.4)))
			if _rng.randf() < 0.14 * d:
				mush.append(_place(s + _rng.randf_range(0, 5), sd * _rng.randf_range(8.0, 13.0), -1.0, _rng.randf() * TAU, _rng.randf_range(0.8, 1.6)))
			if _rng.randf() < 0.14 * d and not Toon.premium_enabled:
				(rocks_a if _rng.randf() < 0.5 else rocks_b).append(_place(s + _rng.randf_range(0, 5), sd * _rng.randf_range(8.0, 20.0), -1.1, _rng.randf() * TAU, _rng.randf_range(0.8, 1.8)))
			if d >= 0.5:
				if _rng.randf() < 0.20 * d and not Toon.premium_enabled:
					trees_r.append(_place(s + _rng.randf_range(0, 5), sd * _rng.randf_range(11.0, 30.0), -1.0, _rng.randf() * TAU, _rng.randf_range(0.8, 1.5)))
				if _rng.randf() < 0.16 * d and not Toon.premium_enabled:
					trees_c.append(_place(s + _rng.randf_range(0, 5), sd * _rng.randf_range(13.0, 34.0), -1.0, _rng.randf() * TAU, _rng.randf_range(0.8, 1.6)))
				if _rng.randf() < 0.05 * d and not Toon.premium_enabled:
					boulders.append(_place(s + _rng.randf_range(0, 5), sd * _rng.randf_range(15.0, 30.0), -1.2, _rng.randf() * TAU, _rng.randf_range(0.7, 1.4)))
				for k in range(2):
					flowers_b.append(_place(s + _rng.randf_range(0, 5), sd * _rng.randf_range(7.8, 13.0), -1.0, _rng.randf() * TAU, _rng.randf_range(0.8, 1.3)))
			for k in range(0 if Toon.premium_enabled else int(5.0 * d) + 1):
				tufts.append(_place(s + _rng.randf_range(0, 6), sd * _rng.randf_range(7.6, 20.0), -1.0, _rng.randf() * TAU, _rng.randf_range(0.8, 1.6)))
			if _rng.randf() < 0.9 * d:
				for k in range(3):
					flowers.append(_place(s + _rng.randf_range(0, 5), sd * _rng.randf_range(7.8, 12.0), -1.0, _rng.randf() * TAU, _rng.randf_range(0.8, 1.3)))
		s += 6.0
	_mmi(TrackProtos.get_mesh("palm_a"), palms_a, [], Toon.textured(2, 0.35, 0.05), node, true)
	_mmi(TrackProtos.get_mesh("palm_b"), palms_b, [], Toon.textured(2, 0.35, 0.05), node, true)
	_mmi(TrackProtos.get_mesh("bush"), bushes, [], Toon.textured(2, 0.42), node, false)
	if not Toon.premium_enabled:
		_mmi(TrackProtos.get_mesh("mushroom"), mush, [], Toon.solid(false), node, true)
	_mmi(TrackProtos.get_mesh("rock_a"), rocks_a, [], Toon.textured(3, 0.55), node, true)
	_mmi(TrackProtos.get_mesh("rock_b"), rocks_b, [], Toon.textured(3, 0.55), node, true)
	_mmi(TrackProtos.get_mesh("flower"), flowers, [], Toon.solid(false), node, false)
	_mmi(TrackProtos.get_mesh("pillar"), pillars, [], _cliff_mat() if Toon.premium_enabled else Toon.solid(false), node, false)
	_mmi(TrackProtos.get_mesh("tree_round"), trees_r, [], Toon.textured(2, 0.42), node, true)
	_mmi(TrackProtos.get_mesh("tree_cone"), trees_c, [], Toon.textured(2, 0.42), node, true)
	_mmi(TrackProtos.get_mesh("tuft"), tufts, [], Toon.textured(2, 0.42), node, false)
	_mmi(TrackProtos.get_mesh("flower_b"), flowers_b, [], Toon.solid(false), node, false)
	_mmi(TrackProtos.get_mesh("boulder"), boulders, [], Toon.textured(3, 0.55), node, true)


## ديكور «بريميوم»: صخور ونباتات حقيقية (PropLib) بمجموعات، مع LOD بالمسافة عبر visibility_range لكل شريحة 30 م.
## المسار وما حوله (إزاحة < 7.8 م) خالٍ دائمًا.
const LOD_RANGES := [[0.0, 24.0], [24.0, 60.0], [60.0, 190.0]]
const LOD_RANGES_TREE := [[0.0, 28.0], [28.0, 75.0], [75.0, 190.0]]


func _build_premium_props(s0: float, s1: float, node: Node3D) -> void:
	if _in_canyon(0.5 * (s0 + s1)):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + int(s0)
	var slice_len := 30.0
	var kinds := ["rock1", "rock2", "rock3", "fern", "anthurium", "calathea", "tree_a", "tree_b", "tree_stump_01", "tree_stump_02", "dead_tree_trunk", "dead_tree_trunk_02", "root_cluster_01", "single_root"]
	var s_a := s0
	while s_a < s1:
		var buckets := {}
		for k in kinds:
			buckets[k] = []
		var n_rock := int(round(5.0 * density))
		for i in range(n_rock):
			var sd := -1.0 if rng.randf() < 0.5 else 1.0
			var k: String = "rock%d" % (1 + rng.randi() % 3)
			buckets[k].append(_place(s_a + rng.randf() * slice_len, sd * rng.randf_range(8.2, 22.0), -1.2, rng.randf() * TAU, rng.randf_range(0.9, 2.1)))
		var n_cl := int(round(7.0 * density))
		for c in range(n_cl):
			var sd2 := -1.0 if rng.randf() < 0.5 else 1.0
			var cs := s_a + rng.randf() * slice_len
			var cx := sd2 * rng.randf_range(8.2, 17.0)
			var kind: String = ["fern", "anthurium", "calathea"][rng.randi() % 3]
			for j in range(3 + rng.randi() % 3):
				var xx := cx + rng.randf_range(-1.6, 1.6)
				if absf(xx) < 7.6:
					continue
				buckets[kind].append(_place(cs + rng.randf_range(-1.8, 1.8), xx, -1.0, rng.randf() * TAU, rng.randf_range(1.6, 2.8)))
		# أشجار حقيقية (لحاء + أوراق) وبقايا خشب وجذور
		var n_tree := int(round(2.4 * density))
		for i in range(n_tree):
			var sdt := -1.0 if rng.randf() < 0.5 else 1.0
			var tk := "tree_a" if rng.randf() < 0.5 else "tree_b"
			buckets[tk].append(_place(s_a + rng.randf() * slice_len, sdt * rng.randf_range(10.5, 24.0), -1.0, rng.randf() * TAU, rng.randf_range(1.2, 2.0)))
		for i in range(int(round(2.0 * density))):
			var sdw := -1.0 if rng.randf() < 0.5 else 1.0
			var wk: String = ["tree_stump_01", "tree_stump_02", "dead_tree_trunk", "dead_tree_trunk_02", "root_cluster_01", "single_root"][rng.randi() % 6]
			buckets[wk].append(_place(s_a + rng.randf() * slice_len, sdw * rng.randf_range(8.4, 15.0), -1.0, rng.randf() * TAU, rng.randf_range(1.6, 2.6)))
		for k in kinds:
			var xfs: Array = buckets[k]
			if xfs.is_empty():
				continue
			var is_tree: bool = k.begins_with("tree_a") or k.begins_with("tree_b")
			var mat_kind: String = "rock" if k.begins_with("rock") else k
			var mat: Material = null if is_tree else PropLib.material(mat_kind, Toon.use_normal_maps)
			var ranges: Array = LOD_RANGES_TREE if is_tree else LOD_RANGES
			for lod in range(3):
				var m: Mesh = PropLib.tree_mesh(k, lod, Toon.use_normal_maps) if is_tree else PropLib.mesh(k, lod)
				if m == null:
					continue
				var before := node.get_child_count()
				_mmi(m, xfs, [], mat, node, lod == 0 and (mat_kind == "rock" or is_tree))
				var inst := node.get_child(node.get_child_count() - 1)
				if node.get_child_count() > before and inst is MultiMeshInstance3D:
					inst.visibility_range_begin = ranges[lod][0]
					inst.visibility_range_end = ranges[lod][1]
		s_a += slice_len


func _build_ground_strip(s0: float, s1: float, node: Node3D) -> void:
	# شريط أرض على الجانبين: حافة صخرية قرب الجسر ثم عشب ثم تلال بعيدة
	var mb := MeshBuilder.new()
	var xs := [7.4, 9.0, 18.0, 32.0, 52.0]
	var ys := [-1.0, -1.0, -1.0, 0.4, 3.5]
	var cols := [Color("c79ab0"), Color("5fd445"), Color("4ec23f"), Color("3fae3b"), Color("6ac4a8")]
	if Toon.premium_enabled:
		# ألوان غابة طبيعية: حافة ترابية، أرض عشبية داكنة، تلال خضراء عميقة
		cols = [Color("6b5238"), Color("3f5a2a"), Color("38512a"), Color("2f4a28"), Color("2a4a30")]
	for sd in [-1.0, 1.0]:
		var rows := int((s1 - s0) / 4.0) + 1
		var prev: Array = []
		for r in range(rows + 1):
			var s := minf(s0 + float(r) * 4.0, s1)
			var cur: Array = []
			for k in range(xs.size()):
				cur.append(data.center(s) + data.right(s) * (sd * xs[k]) + Vector3(0, ys[k], 0))
			if r > 0:
				for k in range(xs.size() - 1):
					var c0: Color = cols[k]
					var c1: Color = cols[k + 1]
					var a: Vector3 = prev[k]
					var b: Vector3 = prev[k + 1]
					var c: Vector3 = cur[k + 1]
					var dd: Vector3 = cur[k]
					# ترتيب يضمن أن الوجه العلوي ظاهر لكلا الجانبين
					if sd > 0:
						mb.add_triangle(a, c, dd, c0.lerp(c1, 0.5))
						mb.add_triangle(a, b, c, c0.lerp(c1, 0.5))
					else:
						mb.add_triangle(a, dd, c, c0.lerp(c1, 0.5))
						mb.add_triangle(a, c, b, c0.lerp(c1, 0.5))
			prev = cur
		# جدار الحافة الصخرية نحو الأسفل
		prev = []
		for r in range(rows + 1):
			var s2 := minf(s0 + float(r) * 4.0, s1)
			var top: Vector3 = data.center(s2) + data.right(s2) * (sd * 7.4) + Vector3(0, -1.0, 0)
			var bot: Vector3 = data.center(s2) + data.right(s2) * (sd * 7.0) + Vector3(0, -9.0, 0)
			var cur2 := [top, bot]
			if r > 0:
				var a2: Vector3 = prev[0]
				var b2: Vector3 = prev[1]
				var c2: Vector3 = cur2[1]
				var d2: Vector3 = cur2[0]
				var cc := Color("9a7aa6") if not Toon.premium_enabled else Color("5a4632")
				if sd > 0:
					mb.add_triangle(a2, b2, c2, cc)
					mb.add_triangle(a2, c2, d2, cc)
					mb.add_triangle(a2, c2, b2, cc)
					mb.add_triangle(a2, d2, c2, cc)
				else:
					mb.add_triangle(a2, c2, b2, cc)
					mb.add_triangle(a2, d2, c2, cc)
					mb.add_triangle(a2, b2, c2, cc)
					mb.add_triangle(a2, c2, d2, cc)
			prev = cur2
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build()
	mi.material_override = Toon.premium(4) if Toon.premium_enabled else Toon.textured(2, 0.40, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


# ------------------------------------------------------------------ العقبات
func _mesh_node(proto: String, xf: Transform3D, parent: Node3D, mat: Material = null, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TrackProtos.get_mesh(proto)
	mi.material_override = mat if mat else Toon.solid(false)
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_obstacles(s0: float, s1: float, node: Node3D) -> void:
	for o in data.obstacles:
		var so: float = o.s
		if so < s0 or so >= s1:
			continue
		match o.type:
			"log":
				if art:
					var lg := _frame_xf(so, 0.5 * (o.x0 + o.x1), 0.0)
					var lw: float = maxf(o.x1 - o.x0, 2.0)
					WaterfallArt.sprite_node("log", lw * 0.88, lw * 0.88 * 356.0 / 700.0, lg, node)
					continue
				var len: float = o.x1 - o.x0
				var f := _frame_xf(so, o.x0, 0.0)
				var fs := f
				fs.basis = f.basis * Basis.from_scale(Vector3(len, 1.0, 1.0))
				_mesh_node("log", fs, node)
				_mesh_node("log_end", f, node)
				var fe := _frame_xf(so, o.x1, 0.0)
				fe.basis = fe.basis * Basis(Vector3.UP, PI)
				_mesh_node("log_end", fe, node)
			"vine":
				var len2: float = o.x1 - o.x0
				var x0v: float = o.x0
				var x1v: float = o.x1
				if art:
					var gn := maxi(1, int(ceil(len2 / 4.6)))
					var gw := (len2 + 0.5) / float(gn)
					for gi in range(gn):
						var gx := x0v - 0.25 + gw * (float(gi) + 0.5)
						WaterfallArt.sprite_node("vgate", gw, 3.3, _frame_xf(so, gx, 0.0), node)
					continue
				var fb := _frame_xf(so, x0v, 0.0)
				fb.basis = fb.basis * Basis.from_scale(Vector3(len2, 1.0, 1.0))
				_mesh_node("vine_gate", fb, node)
				for xe in [x0v + (0.4 if x0v > -5.9 else -0.3), x1v - (0.4 if x1v < 5.9 else -0.3)]:
					_mesh_node("gate_post", _frame_xf(so, xe, 0.0), node)
				var xv := x0v + 0.9
				while xv < x1v - 0.5:
					_mesh_node("vine_hang", _frame_xf(so, xv, 0.0), node, Toon.double_sided(false), false)
					xv += 1.7
			"roller":
				var rn := Node3D.new()
				rn.transform = _frame_xf(so, o.cx, 0.0)
				node.add_child(rn)
				if art:
					roller_nodes.append({"node": rn, "o": o, "mi": WaterfallArt.sprite_node("roller0", 2.3, 2.3, Transform3D.IDENTITY, rn)})
			"crate":
				var arr: Array = []
				for lv in range(int(o.levels)):
					if art:
						arr.append(WaterfallArt.sprite_node("crate", 2.4, 2.3, _frame_xf(so, o.x, 1.25 * float(lv)), node))
						continue
					arr.append(_mesh_node("crate", _frame_xf(so, o.x, 1.25 * float(lv)), node))
				crate_nodes[crate_key(o)] = arr
			"hammer":
				if o.px < 0.0:
					# بوابة التعليق تُبنى مرة واحدة لكل زوج
					_build_gantry(so, node)
				var pivot := Node3D.new()
				pivot.transform = _frame_xf(so, o.px, o.pivot_y)
				node.add_child(pivot)
				if art:
					var hh: float = float(o.len) + 1.4
					WaterfallArt.sprite_node("hammer_head", hh * 1.0, hh * 437.0 / 440.0, Transform3D.IDENTITY, pivot, "top")
				else:
					_mesh_node("hammer_arm", Transform3D.IDENTITY, pivot)
					_mesh_node("hammer_head", Transform3D(Basis(), Vector3(0, -o.len, 0)), pivot)
				hammer_pivots.append({"node": pivot, "o": o})
	# مسرّعات
	for p in data.pads:
		if p.s >= s0 and p.s < s1:
			if art:
				var pf := _frame_xf(p.s, p.x, 0.07)
				pf.basis = pf.basis * Basis(Vector3.RIGHT, -PI * 0.5)
				WaterfallArt.sprite_node("pad", 3.4, 3.4 * 389.0 / 513.0, pf, node, "center")
				continue
			_mesh_node("pad", _frame_xf(p.s, p.x, 0.03), node, null, false)
	# لافتات تحذير عند الحفر
	for sg in data.signs:
		if art:
			break
		if sg >= s0 and sg < s1:
			for sd in [-1.0, 1.0]:
				_mesh_node("sign", _frame_xf(sg, sd * 5.7, 0.0), node)
	# بوابتا البداية والنهاية
	if s0 <= TrackData.start_s + 26.0 and s1 > TrackData.start_s + 26.0:
		_arch(TrackData.start_s + 26.0, node, "START")
	if s0 <= TrackData.FINISH_S and s1 > TrackData.FINISH_S:
		_arch(TrackData.FINISH_S, node, "FINISH")


func _build_gantry(s: float, node: Node3D) -> void:
	var span := 7.0
	if art:
		WaterfallArt.sprite_node("gantry", 15.0, 8.0, _frame_xf(s, 0.0, 0.0), node)
		return
	for sd in [-1.0, 1.0]:
		var f := _frame_xf(s, sd * span, 0.0)
		f.basis = f.basis * Basis.from_scale(Vector3(1.0, 3.0, 1.0))
		_mesh_node("gate_post", f, node)
	var fb := _frame_xf(s, -span, 5.0)
	fb.basis = fb.basis * Basis.from_scale(Vector3(span * 2.0, 0.95, 1.0))
	_mesh_node("vine_gate", fb, node)


func _arch(s: float, node: Node3D, label: String) -> void:
	if art:
		WaterfallArt.sprite_node("finish_gate", 17.5, 17.5 * 421.0 / 1024.0, _frame_xf(s, 0.0, -0.1), node)
		return
	_mesh_node("arch", _frame_xf(s, 0.0, 0.0), node)
	var lb := Label3D.new()
	lb.text = label
	lb.font_size = 160
	lb.pixel_size = 0.012
	lb.outline_size = 24
	lb.modulate = Color("ffd23a")
	lb.outline_modulate = Color("3a1a7a")
	lb.no_depth_test = false
	lb.double_sided = false
	lb.font = load("res://assets/fonts/Cairo.ttf")
	var f := _frame_xf(s, 0.0, 7.55)
	f.origin += data.forward(s) * -0.45
	lb.transform = f
	node.add_child(lb)


# ------------------------------------------------------------------ عملات
## عملات كل شريحة في مجموعة مستقلة: تختفي مع شريحتها بدل رسم مئات العملات البعيدة كل إطار.
var _coin_at: Array = []        # رقم العملة -> [MultiMesh، موضعها فيه]


func _build_coins() -> void:
	var by := {}
	for i in range(data.coins.size()):
		var c: Vector3 = data.coins[i]
		_coin_xf.append(_frame_xf(c.x, c.y, c.z))
		var ci := 0
		for q in range(_ranges.size()):
			if c.x >= _ranges[q].x and c.x < _ranges[q].y + 0.01:
				ci = q
				break
		if not by.has(ci):
			by[ci] = []
		by[ci].append(i)
	_coin_at.resize(data.coins.size())
	for ci in by:
		var ids: Array = by[ci]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = TrackProtos.get_mesh("coin")
		mm.instance_count = ids.size()
		for k in range(ids.size()):
			mm.set_instance_transform(k, _coin_xf[ids[k]])
			_coin_at[ids[k]] = [mm, k]
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = Toon.coin()
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.extra_cull_margin = 3.0
		inst.visibility_range_end = 120.0
		chunks[ci].add_child(inst)


func hide_coin(i: int) -> void:
	(_coin_at[i][0] as MultiMesh).set_instance_transform(_coin_at[i][1], Transform3D(Basis.from_scale(Vector3.ZERO), _coin_xf[i].origin))


## الأشياء الصغيرة لا تُرسم بعيدًا: لا تُرى أصلًا وكل نوع منها أمر رسم. تتغير مع الجودة أثناء السباق.
func apply_quality() -> void:
	var q := Settings.quality
	var near: float = [42.0, 78.0, 125.0][q]
	var mid: float = [66.0, 118.0, 0.0][q]
	for ch in chunks:
		for n in ch.find_children("*", "GeometryInstance3D", true, false):
			var g: GeometryInstance3D = n
			if g is CPUParticles3D or g is GPUParticles3D or g is Label3D:
				continue
			var m: Mesh = g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else g.mesh if g is MeshInstance3D else null
			if m == null:
				continue
			if not g.has_meta("vr"):
				g.set_meta("vr", g.visibility_range_end)
			var own: float = g.get_meta("vr")
			var sz := m.get_aabb().size.length()
			var lim := near if sz < 3.4 else mid if sz < 7.5 else 0.0
			if g is MultiMeshInstance3D and lim > 0.0:      # المسافة تقاس إلى مركز المجموعة
				lim += minf(g.get_aabb().size.length() * 0.5, 22.0)
			if own > 0.0 and lim > 0.0:
				lim = minf(own, lim)
			g.visibility_range_end = lim if lim > 0.0 else own


## لفة جديدة: تعود العملات والصناديق المكسورة إلى أماكنها.
func reset_lap() -> void:
	for i in range(_coin_at.size()):
		(_coin_at[i][0] as MultiMesh).set_instance_transform(_coin_at[i][1], _coin_xf[i])
	for k in _broken:
		for n in _broken[k]:
			if is_instance_valid(n):
				n.visible = true
		crate_nodes[k] = _broken[k]
	_broken.clear()


var _broken := {}


func crate_key(o: Dictionary) -> int:
	return int(float(o.s) * 100.0 + float(o.x) * 7.0)


func break_crate(o: Dictionary) -> Array:
	var arr: Array = crate_nodes.get(crate_key(o), [])
	var positions: Array = []
	for n in arr:
		if is_instance_valid(n):
			positions.append(n.global_position + Vector3(0, 0.6, 0))
			n.visible = false
	if not arr.is_empty():
		_broken[crate_key(o)] = arr
	crate_nodes.erase(crate_key(o))
	return positions


# ------------------------------------------------------------------ عناصر بعيدة

## أقصر مسافة أفقية بين نقطة في العالم ومحور المسار (للتأكد أن العناصر البعيدة لا تقع فوق منعطفات الحلبة المتعرجة).
func _dist_to_track(w: Vector3) -> float:
	var best := 1e9
	for i in range(0, data.pos.size(), 4):
		var d := Vector2(data.pos[i].x - w.x, data.pos[i].z - w.z).length()
		if d < best:
			best = d
	return best


## يجرّب جانبي المسار ومسافتين إضافيتين حتى يجد موضعًا بعيدًا بما يكفي؛ يعيد null إن لم يجد. في التخطيط 0 يعيد الموضع الأصلي كما هو.
func _far_place(s: float, sd: float, lat: float, y: float, yaw: float, scl: float, clearance: float) -> Variant:
	var xf := _place(s, sd * lat, y, yaw, scl)
	if TrackData.layout == 0:
		return xf
	for mult in [1.0, -1.0, 1.5, -1.5, 2.0, -2.0]:
		xf = _place(s, sd * lat * mult, y, yaw, scl)
		if _dist_to_track(xf.origin) >= clearance:
			return xf
	return null

## مادة التلال البعيدة: في بريميوم تلال غابة خضراء داكنة يخففها الضباب بدل الجبال البيضاء الناعمة.
func _far_mat() -> Material:
	if not Toon.premium_enabled:
		return Toon.solid(false)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("1f4429")
	m.roughness = 1.0
	return m


func _cliff_mat() -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("4a4638")
	m.roughness = 1.0
	return m


func _build_far() -> void:
	far_nodes = Node3D.new()
	far_nodes.name = "Far"
	add_child(far_nodes)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var castle_s := [120.0, 330.0, 600.0, 860.0]
	for k in range(0 if Toon.premium_enabled else castle_s.size()):
		var sd := -1.0 if k % 2 == 0 else 1.0
		var s: float = castle_s[k]
		var xf: Variant = _far_place(s, sd, rng.randf_range(95.0, 125.0), rng.randf_range(34.0, 48.0), 0.0, 1.35, 70.0)
		if xf != null:
			_mesh_node("castle", xf, far_nodes, Toon.solid(false), false)
	for k in range(9):
		var s2 := float(k) * 125.0 + 30.0
		var sd2 := -1.0 if k % 2 == 0 else 1.0
		var m1: Variant = _far_place(s2, sd2, rng.randf_range(210.0, 280.0), -40.0, rng.randf() * TAU, rng.randf_range(1.2, 1.9), 170.0)
		if m1 != null:
			_mesh_node("mountain", m1, far_nodes, _far_mat(), false)
		var m2: Variant = _far_place(s2 + 60.0, -sd2, rng.randf_range(230.0, 300.0), -45.0, rng.randf() * TAU, rng.randf_range(1.2, 1.8), 170.0)
		if m2 != null:
			_mesh_node("mountain", m2, far_nodes, _far_mat(), false)
	for k in range(3 if Toon.premium_enabled else 16):
		var s3 := rng.randf_range(0.0, TrackData.LENGTH)
		var sd3 := -1.0 if k % 2 == 0 else 1.0
		_mesh_node("cloud", _place(s3, sd3 * rng.randf_range(30.0, 140.0), rng.randf_range(45.0, 90.0), rng.randf() * TAU, rng.randf_range(0.8, 1.8)), far_nodes, Toon.solid(false), false)
	# جروف وشلالات في منطقة الوادي
	for c in data.canyon:
		var s4: float = c[0] + 15.0
		while s4 < c[1]:
			for sd4 in [-1.0, 1.0]:
				var x4: float = sd4 * rng.randf_range(58.0, 80.0)
				var xf4 := _place(s4, x4, -2.0, (PI * 0.5 + rng.randf_range(-0.15, 0.15)) if Toon.premium_enabled else rng.randf() * TAU, 1.5)
				_mesh_node("cliff", xf4, far_nodes, _cliff_mat() if Toon.premium_enabled else Toon.solid(false), false)
				var fall := _mesh_node("waterfall", Transform3D(Basis(Vector3.UP, atan2(-sd4, 0.0) + (PI * 0.5 if sd4 > 0 else -PI * 0.5)), xf4.origin + Vector3(-sd4 * 17.0, 13.0, 0)), far_nodes, Toon.waterfall(), false)
				var fd := 24.0 if Toon.premium_enabled else 17.0
				fall.look_at_from_position(xf4.origin + data.right(s4) * (-sd4 * fd) + Vector3(0, 12.0, 0), data.center(s4) + Vector3(0, 12.0, 0), Vector3.UP)
				if Toon.premium_enabled:
					fall.scale = Vector3(1.8, 1.0, 1.0)
			s4 += 70.0


func _build_water() -> void:
	water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	water.mesh = pm
	water.material_override = Toon.water()
	water.position = Vector3(0, WATER_Y, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


# ------------------------------------------------------------------ تحديث كل إطار
func update_visibility(s: float, view_dist: float) -> void:
	if valley:
		_visible_by_distance(s, view_dist)
		TrackData.art().follow(self, s)
		return
	var ci := int(s / CHUNK)
	var ahead := int(ceil(view_dist / CHUNK))
	for i in range(chunks.size()):
		chunks[i].visible = i >= ci - 1 and i <= ci + ahead
	if valley:
		TrackData.art().follow(self, s)
	elif art:
		WaterfallArt.follow(self, s)
	if water:
		var c := data.center(s)
		water.position = Vector3(c.x, WATER_Y, c.z)


func _visible_by_distance(s: float, view_dist: float) -> void:
	if _ch_pts.is_empty():
		for i in range(chunks.size()):
			var pts := PackedVector3Array()
			for k in range(5):
				pts.append(data.center(lerpf(_ranges[i].x, _ranges[i].y, k * 0.25)))
			_ch_pts.append(pts)
	var c := data.center(s)
	var f := data.forward(s)
	var vd := minf(view_dist, 125.0 if TrackData.is_volcano() else 175.0 if Settings.quality == Settings.Quality.HIGH else 152.0 if Settings.quality != Settings.Quality.LOW else 92.0 if not Settings.slow else 78.0)
	var pr := data.prog(s)
	for i in range(chunks.size()):
		var on := false
		if TrackData.is_volcano():      # الحلقة نفسها ثلاث مرات: نسخة واحدة فقط من كل موضع (اللفة التي سيمر بها اللاعب)
			var ps0 := data.prog(_ranges[i].x)
			var ps1 := data.prog(_ranges[i].y - 0.1)
			if ps1 < pr - 62.0 or ps0 > pr - 62.0 + VolcTrack.L - 56.0:
				chunks[i].visible = false
				continue
		for p in _ch_pts[i]:
			var r: Vector3 = p - c
			var l := r.length()
			if l < 45.0 or (l < vd and r.dot(f) > -30.0):
				on = true
				break
		chunks[i].visible = on
	for t in tiles:
		var r2: Vector2 = t.c - Vector2(c.x, c.z)
		var l2 := r2.length()
		(t.n as Node3D).visible = l2 < 60.0 or (l2 < vd + (30.0 if vd > 100.0 else 12.0) and r2.dot(Vector2(f.x, f.z)) > -50.0)


func _update_volcano(t: float) -> void:
	for f in flood_nodes:
		var n: Node3D = f.n
		if not n.is_visible_in_tree():
			continue
		var h := -1.0
		if int(f.lap) == 1:
			h = VolcTrack.flood_h(data.floods[0], t)
		elif int(f.lap) == 2:
			h = -0.55 + 0.06 * sin(t * 1.7)
		else:
			h = -9.0
		n.position.y = h + 0.10
	for m in meteors:
		var root: Node3D = m.root
		if not root.is_visible_in_tree():
			continue
		var dt := VolcTrack.meteor_dt(m.o, t)
		var warn := clampf(1.0 - dt / 1.35, 0.0, 1.0) if dt > 0.0 else clampf(1.0 + dt / 0.5, 0.0, 1.0)
		(m.ring as Node3D).visible = warn > 0.0
		(m.ring as Node3D).scale = Vector3.ONE * (lerpf(1.5, 1.0, warn) if dt > 0.0 else 1.0 + 0.4 * (1.0 - warn))
		(m.ring as Node3D).rotation.z = t * 2.0
		var rock: Node3D = m.rock
		var h2 := maxf(dt, 0.0) * 34.0
		rock.visible = dt < 1.1 and dt > -0.45
		rock.position = Vector3(h2 * 0.18, h2 + (0.8 if dt > 0.0 else 0.8 + dt * 3.0), -h2 * 0.25)
		rock.rotation = Vector3(t * 5.0, t * 3.0, 0)
		var tr: Node3D = m.trail
		tr.visible = rock.visible and dt > 0.02
		tr.position = rock.position + Vector3(0.6, 4.2, -0.9)
		if dt <= 0.0 and dt > -0.3 and not m.boom:
			m.boom = true
			meteor_hit.emit(root.global_position, float(m.o.s))
		elif dt > 0.2:
			m.boom = false


var tick_dt := 0.0166
var _tick_t := 0.0


func update_hammers(t: float) -> void:
	tick_dt = clampf(t - _tick_t, 0.0, 0.05)
	_tick_t = t
	if TrackData.is_volcano():
		_update_volcano(t)
	if TrackData.is_city():
		CityArt.tick(self, t)
	elif TrackData.is_desert():
		DesertArt.tick(self, t)
	elif TrackData.is_forest():
		ForestArt.tick(self, t)
	for rr in roller_nodes:
		var ro: Dictionary = rr.o
		var rnode := rr.node as Node3D
		if is_instance_valid(rnode) and (rnode.get_parent() as Node3D).is_visible_in_tree():      # البعيد المخفي لا يُحسب
			if ro.type == "ball":      # تنحدر على طول الطريق وتتدحرج للأمام
				var bs := TrackData.ball_s(ro, t)
				rnode.transform = _frame_xf(bs, ro.x, 0.0)
				(rr.ball as Node3D).rotation.x = -bs / 1.4
				var ed := minf(bs - float(ro.a), float(ro.b) - bs)
				rnode.scale = Vector3.ONE * clampf(ed / 5.0, 0.05, 1.0)
				continue
			if rr.has("ball"):
				var rxx: float = ro.cx + ro.amp * sin(ro.omega * t + ro.phase)
				if not rr.has("f0"):      # مقطع الطريق ثابت: إزاحة جانبية فقط
					rr["f0"] = _frame_xf(ro.s, 0.0, 0.0)
					rr["rt"] = data.right(ro.s)
				var f0: Transform3D = rr.f0
				rnode.transform = Transform3D(f0.basis, f0.origin + (rr.rt as Vector3) * rxx)
				(rr.ball as Node3D).rotation.z = -rxx / 1.0
				continue
			var rxx: float = ro.cx + ro.amp * sin(ro.omega * t + ro.phase)
			rnode.transform = _frame_xf(ro.s, rxx, -0.18)
			var fr := posmod(int(floorf(rxx / (TAU * 1.15) * 8.0)), 8)
			(rr.mi as MeshInstance3D).material_override = WaterfallArt.sprite_mat("roller%d" % fr, false)
	for h in hammer_pivots:
		var o: Dictionary = h.o
		if not (h.node as Node3D).is_visible_in_tree():
			continue
		var th: float = o.amp * sin(o.omega * t + o.phase)
		(h.node as Node3D).rotation.z = th
