class_name RaceFx
extends Node3D
## مؤثرات قصيرة: نجمة ارتطام اللكمة، حلقات القدرات، فخ لولو، وحلقة حالة تحت كل متسابق. كلها مُجمّعة مسبقًا (بلا إنشاء أثناء السباق).

const COLORS := {
	"fox": Color("59e6ff"), "bombo": Color("ff5a3c"), "ziko": Color("8a7bff"), "robo": Color("4ad0ff"), "lulu": Color("d45cff"), "dino": Color("ff9a2e"),
	"bibo": Color("ff8fd0"), "batboot": Color("ffc83a"), "kung": Color("ffd94a"), "sosu": Color("ff6a1e"), "zain": Color("5ab0ff"), "arthur": Color("a8ecff"),
}
const SLOW_COLOR := Color("9fe6ff")

var _hits: Array = []
var _hit_i := 0
var _rings: Array = []
var _ring_i := 0
var _traps: Array = []
var _status: Array = []
var _shields: Array = []


func _mesh(m: Mesh, mat: Material, parent: Node) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


func _ready() -> void:
	var burst := FxShapes.star_mesh(11, 0.58)
	for i in range(3):
		var h := Node3D.new()
		h.visible = false
		add_child(h)
		var layers := [[Color("d8261c"), 1.18, 1], [Color("ffb81f"), 1.0, 2], [Color("fffbe0"), 0.58, 3]]
		for l in layers:
			var m := FxShapes.mat(l[0])
			m.render_priority = l[2]
			var n := _mesh(burst, m, h)
			n.scale = Vector3.ONE * float(l[1])
			n.position.z = 0.01 * int(l[2])
		var lb := Label3D.new()
		lb.text = Loc.t("بوم!")
		lb.font = UiKit.font()
		lb.font_size = 110
		lb.pixel_size = 0.0062
		lb.outline_size = 34
		lb.modulate = Color.WHITE
		lb.outline_modulate = Color("8c1410")
		lb.no_depth_test = true
		lb.render_priority = 6
		lb.outline_render_priority = 5
		lb.position = Vector3(0, 1.15, 0.05)
		h.add_child(lb)
		_hits.append({"node": h, "label": lb, "t": -1.0, "size": 1.0})
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 36
	torus.ring_segments = 4
	for i in range(5):
		var n := _mesh(torus, FxShapes.mat(Color.WHITE), self)
		n.visible = false
		_rings.append({"node": n, "t": -1.0, "r": 4.0})
	for i in range(RaceLogic.RACERS):
		var n := _mesh(torus, FxShapes.mat(Color.WHITE), self)
		n.visible = false
		_status.append(n)
		var sp := SphereMesh.new()
		sp.radius = 1.05
		sp.height = 2.1
		sp.radial_segments = 20
		sp.rings = 10
		var sm := FxShapes.mat(Color(1.0, 0.84, 0.25, 0.36))
		sm.cull_mode = BaseMaterial3D.CULL_BACK
		var sh := _mesh(sp, sm, self)
		sh.visible = false
		var rim := _mesh(torus, FxShapes.mat(Color(1.0, 0.93, 0.45, 0.95)), sh)      # حافة واضحة تواجه الكاميرا: تُرى ليلًا وعلى الثلج
		rim.scale = Vector3(1.08, 0.3, 1.08)
		_shields.append(sh)
	var disc := CylinderMesh.new()
	disc.top_radius = RaceLogic.TRAP_X
	disc.bottom_radius = RaceLogic.TRAP_X
	disc.height = 0.03
	disc.radial_segments = 28
	disc.rings = 0
	for i in range(4):
		var t := Node3D.new()
		t.visible = false
		add_child(t)
		_mesh(disc, FxShapes.mat(Color(0.62, 0.20, 0.95, 0.72)), t)
		var st := _mesh(FxShapes.star_mesh(5, 0.45), FxShapes.mat(Color(1.0, 0.75, 1.0, 0.95)), t)
		st.rotation.x = -PI * 0.5
		st.position.y = 0.05
		_traps.append(t)


## تتبع النجمة الضحية (follow) وتُرسم خلف القبضة كي لا تغطي اللكمة.
func impact(follow: Node3D, offset: Vector3, big := false, word := true) -> void:
	var h: Dictionary = _hits[_hit_i % _hits.size()]
	_hit_i += 1
	h.t = 0.0
	h.size = (1.35 if big else 1.0) * (1.0 if word else 0.7)
	h.label.visible = word
	h.follow = follow
	h.off = offset
	h.roll = randf_range(-0.3, 0.3)


## آخر انفجار أصغر (لقطة قريبة).
func shrink(k: float) -> void:
	_hits[(_hit_i - 1) % _hits.size()].size *= k


func ring(xf: Transform3D, color: Color, radius: float) -> void:
	var r: Dictionary = _rings[_ring_i % _rings.size()]
	_ring_i += 1
	r.t = 0.0
	r.r = radius
	r.xf = xf
	(r.node.material_override as StandardMaterial3D).albedo_color = color


func update(delta: float, logic: RaceLogic, data: TrackData, cam: Camera3D) -> void:
	for h in _hits:
		if h.t < 0.0:
			continue
		h.t += delta
		var n: Node3D = h.node
		var u: float = h.t / 0.42
		n.visible = u < 1.0
		if u >= 1.0:
			h.t = -1.0
			continue
		# انفجار سريع ثم ثبات ثم انكماش
		var k := minf(u / 0.16, 1.0) * (1.0 + 0.25 * maxf(1.0 - absf(u - 0.2) / 0.12, 0.0)) * clampf((1.0 - u) / 0.25, 0.0, 1.0)
		if is_instance_valid(h.follow):
			var c: Vector3 = (h.follow as Node3D).global_position + h.off
			n.global_position = c + (c - cam.global_position).normalized() * 0.55
		var roll: float = h.roll
		n.global_basis = (cam.global_basis * Basis(Vector3(0, 0, 1), roll)).scaled(Vector3.ONE * maxf(k * float(h.size), 0.01))
	for r in _rings:
		if r.t < 0.0:
			continue
		r.t += delta
		var u2: float = r.t / 0.55
		var rn: MeshInstance3D = r.node
		rn.visible = u2 < 1.0
		if u2 >= 1.0:
			r.t = -1.0
			continue
		var e := 1.0 - pow(1.0 - u2, 2.2)
		var rad: float = lerpf(0.5, r.r, e)
		rn.global_transform = (r.xf as Transform3D) * Transform3D(Basis.from_scale(Vector3(rad, 1.5, rad)), Vector3(0, 0.12, 0))
		(rn.material_override as StandardMaterial3D).albedo_color.a = 0.9 * (1.0 - u2)
	for i in range(RaceLogic.RACERS):
		var a := logic.runners[i]
		var st: MeshInstance3D = _status[i]
		var c := Color.TRANSPARENT
		if a.t_slow > 0.0:
			c = SLOW_COLOR
		elif a.t_slip > 0.0:
			c = COLORS["lulu"]
		elif a.t_dash > 0.0 and a.state != Runner.State.FALLING:
			c = COLORS.get(a.ability, Color.WHITE)
		st.visible = c.a > 0.0 and data.solid_at(a.s, a.x)
		if st.visible:
			c.a = 0.85
			(st.material_override as StandardMaterial3D).albedo_color = c
			st.global_transform = Transform3D(data.frame(a.s).basis * Basis.from_scale(Vector3(0.95, 0.8, 0.95)), data.world(a.s, a.x, data.deck_h(a.s, a.x) + 0.08))
		_shields[i].visible = a.guarding()
		if a.guarding():
			_shields[i].global_position = data.world(a.s, a.x, a.y + 0.9)
			if cam != null:
				_shields[i].global_basis = cam.global_basis * Basis(Vector3.RIGHT, PI * 0.5)
	var tl := logic.traps.filter(func(q): return not q.has("k"))
	for i in range(_traps.size()):
		var tn: Node3D = _traps[i]
		tn.visible = i < tl.size()
		if tn.visible:
			var tr: Dictionary = tl[i]
			tn.global_transform = Transform3D(data.frame(tr.s).basis * Basis.from_scale(Vector3.ONE * clampf((RaceLogic.TRAP_LIFE - float(tr.t)) * 5.0, 0.05, 1.0)), data.world(tr.s, tr.x, data.deck_h(tr.s, tr.x) + 0.06))
