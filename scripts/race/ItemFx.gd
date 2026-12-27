class_name ItemFx
extends Node3D
## رسم أدوات السباق: الصناديق، المقذوفات، البرك، الفقاعات، السحب، والشرر. كل العقد تُنشأ مسبقًا.

const POOL := 5
static var _bm: ShaderMaterial
var _boxes: MultiMesh
var _box_p: Array = []
var _halo: MultiMesh
var _pools := {}               # الأداة -> عقدها: أدوات هذه الحلبة وحدها
var _bubble: Array = []
var _cloud: Array = []
var _flash: Array = []
var _chili: Array = []
var _pops: Array = []
var _pop_i := 0
var _strikes: Array = []
var _t := 0.0


static func bubble_mat() -> ShaderMaterial:
	if _bm == null:
		_bm = ShaderMaterial.new()
		_bm.shader = load("res://shaders/bubble.gdshader")
	return _bm


func setup(logic: RaceLogic) -> void:
	_boxes = MultiMesh.new()
	_boxes.transform_format = MultiMesh.TRANSFORM_3D
	_boxes.mesh = ValleyKit.mesh("prize")
	_boxes.instance_count = logic.items.boxes.size()
	for i in range(_boxes.instance_count):
		_boxes.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var bi := MultiMeshInstance3D.new()
	bi.multimesh = _boxes
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/prize.gdshader")
	bi.material_override = pm
	bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	bi.custom_aabb = AABB(Vector3(-2000, -300, -2000), Vector3(4000, 800, 4000))
	add_child(bi)
	# هالة خفيفة خلف كل علبة
	_halo = MultiMesh.new()
	_halo.transform_format = MultiMesh.TRANSFORM_3D
	var hq := QuadMesh.new()
	hq.size = Vector2.ONE
	_halo.mesh = hq
	_halo.instance_count = _boxes.instance_count
	_halo.visible_instance_count = 0
	var hi := MultiMeshInstance3D.new()
	hi.multimesh = _halo
	hi.material_override = SnowArt._glow_mat("prize", Color(1.0, 0.80, 0.42, 0.42), true)
	hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hi.custom_aabb = bi.custom_aabb
	add_child(hi)
	for k in ItemLogic.kit():
		_pools[k] = []
		for i in range(8 if k in ItemLogic.TRAPS else POOL):
			_pools[k].append(_make(k))
	for i in range(POOL):
		_pops.append(_particles("soft", 26, 0.6, 6.0))
	var sp := SphereMesh.new()
	sp.radius = 1.15
	sp.height = 2.3
	sp.radial_segments = 24
	sp.rings = 12
	for i in range(RaceLogic.RACERS):
		var b := MeshInstance3D.new()
		b.mesh = sp
		b.material_override = bubble_mat()
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		add_child(b)
		_bubble.append(b)
		_cloud.append(_kit("stormcloud", 1.0))
		_strikes.append(-1.0)
		var f := _particles("soft", 30, 0.45, 4.0)
		f.one_shot = false
		f.explosiveness = 0.0
		f.emitting = false
		f.color_ramp = _ramp([Color(1, 0.95, 0.5, 0.95), Color(1, 0.45, 0.05, 0.8), Color(0.8, 0.1, 0.0, 0.0)])
		(f.mesh as QuadMesh).size = Vector2(0.6, 0.6)
		_chili.append(f)


## مجسم كل أداة: [الاسم، الحجم، المادة]. ما يبدأ بنجمة كرة تُبنى بالكود بلا ملف.
const MODEL := {
	"coconut": ["coconut", 1.15, "clean"], "balloon": ["wballoon", 1.1, "clean"], "mush": ["bmush", 1.05, "clean"], "twister": ["twister", 1.6, "clean"],
	"melon": ["melon", 1.15, "clean"], "tyre": ["tyre", 1.05, "clean"], "gum": ["gum", 1.4, "clean"], "ice": ["icepatch", 1.4, "clean"],
	"snowball": ["*snow", 1.0, "clean"], "lava": ["*lava", 0.95, "clean"], "ash": ["ashpuff", 1.15, "clean"],
}


func _make(k: String) -> Node3D:
	if k == "bees":
		var g := Node3D.new()
		g.visible = false
		add_child(g)
		for i in range(6):
			ValleyKit.node("bee", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.62), Vector3.ZERO), g, "clean", false)
		return g
	return _kit(MODEL[k][0], MODEL[k][1], MODEL[k][2])


static func model(n: String, scl: float, kind: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = ValleyKit.boulder(1.0, Color("dcecff"), Color.WHITE) if n == "*snow" else ValleyKit.boulder(1.0, Color("8a3a26"), Color("ffa024"), Color(1.0, 0.86, 0.25, 1.0)) if n == "*lava" else ValleyKit.mesh(n)
	m.material_override = ValleyKit.mat(kind)
	m.scale = Vector3.ONE * scl
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if n in ["gum", "icepatch"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return m


func _kit(n: String, scl: float, kind := "clean") -> Node3D:
	var h := Node3D.new()
	h.visible = false
	add_child(h)
	h.add_child(model(n, scl, kind))
	return h


static func _ramp(cs: Array) -> Gradient:
	var g := Gradient.new()
	var off := PackedFloat32Array()
	for i in range(cs.size()):
		off.append(float(i) / (cs.size() - 1))
	g.offsets = off
	g.colors = PackedColorArray(cs)
	return g


func _particles(tex: String, n: int, life: float, v: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = v * 0.4
	p.initial_velocity_max = v
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var q := AbilityFx.quad(tex, false)
	q.size = Vector2(0.5, 0.5)
	p.mesh = q
	add_child(p)
	return p


func pop(pos: Vector3, c: Color) -> void:
	var p: CPUParticles3D = _pops[_pop_i % _pops.size()]
	_pop_i += 1
	p.color_ramp = _ramp([Color(1, 1, 1, 1), Color(c.r, c.g, c.b, 0.9), Color(c.r, c.g, c.b, 0.0)])
	p.global_position = pos
	p.restart()
	p.emitting = true


func strike(i: int) -> void:
	_strikes[i] = 0.55


func update(delta: float, logic: RaceLogic, data: TrackData, focus_s: float) -> void:
	_t += delta
	var it := logic.items
	var nb := 0
	var cam := get_viewport().get_camera_3d()
	if _box_p.size() != it.boxes.size():      # المواضع ثابتة: تُحسب مرة واحدة
		_box_p.clear()
		for b in it.boxes:
			_box_p.append([data.prog(b.s), data.world(b.s, b.x, data.deck_h(b.s, b.x) + (0.95 if float(b.y) < 0.0 else float(b.y)))])
	var fp := data.prog(focus_s)
	for i in range(it.boxes.size()):
		var gap: float = _box_p[i][0] - fp
		if gap > 90.0 or gap < -10.0:
			continue
		var b: Dictionary = it.boxes[i]
		var on := clampf(1.0 - float(b.off) * 4.0, 0.0, 1.0)
		if on <= 0.0:
			continue
		var p: Vector3 = _box_p[i][1]
		p.y += sin(_t * 2.6 + i) * 0.12
		_boxes.set_instance_transform(nb, Transform3D((Basis(Vector3.UP, _t * 1.3 + i * 0.7) * Basis(Vector3.RIGHT, sin(_t * 1.9 + i) * 0.10)).scaled(Vector3.ONE * on * 1.06), p))
		_halo.set_instance_transform(nb, Transform3D(Basis.from_scale(Vector3.ONE * on * 1.75), p))
		nb += 1
	_boxes.visible_instance_count = nb
	_halo.visible_instance_count = nb
	var n := {}
	for k in _pools:
		n[k] = 0
	for q in it.shots:
		var k: String = q.k
		if not _pools.has(k) or n[k] >= _pools[k].size():
			continue
		var nd: Node3D = _pools[k][n[k]]
		n[k] += 1
		nd.visible = true
		var pos := data.world(q.s, q.x, data.deck_h(q.s, q.x) + float(q.h))
		var fr := data.frame(q.s).basis
		match k:
			"coconut":
				nd.global_transform = Transform3D(fr * Basis(Vector3.RIGHT, -_t * 22.0), pos + Vector3.UP * (0.12 + absf(sin(_t * 9.0)) * 0.35))
			"melon", "lava":
				nd.global_transform = Transform3D(fr * Basis(Vector3.RIGHT, -_t * (18.0 if k == "melon" else 9.0)), pos + Vector3.UP * 0.25)
			"tyre":
				nd.global_transform = Transform3D(fr * Basis(Vector3.UP, -signf(float(q.get("vx", 1.0))) * 0.30) * Basis(Vector3.RIGHT, -_t * 20.0), pos + Vector3.UP * (0.38 + absf(sin(_t * 11.0)) * 0.22))
			"snowball":
				var br := ItemLogic.ball_r(q)
				nd.global_transform = Transform3D((fr * Basis(Vector3.RIGHT, -_t * 13.0)).scaled(Vector3.ONE * br), pos + Vector3.UP * (br - 0.5))
			"twister":
				nd.global_transform = Transform3D((fr * Basis(Vector3.FORWARD, sin(_t * 8.0) * 0.12) * Basis(Vector3.UP, _t * 15.0)).scaled(Vector3.ONE * clampf(float(q.get("age", 1.0)) * 5.0, 0.1, 1.0)), pos - Vector3.UP * 0.45)
			"ash":
				nd.global_transform = Transform3D((fr * Basis(Vector3.UP, _t * 2.0)).scaled(Vector3.ONE * (1.0 + 0.10 * sin(_t * 14.0))), pos)
			"balloon":
				nd.global_transform = Transform3D(fr * Basis(Vector3.RIGHT, -_t * 7.0), pos)
			"bees":
				nd.global_transform = Transform3D(fr, pos)
				for c in range(nd.get_child_count()):
					var a := _t * (5.0 + c * 0.7) + c * 1.05
					(nd.get_child(c) as Node3D).position = Vector3(cos(a) * (0.5 + 0.1 * c), sin(a * 1.3 + c) * 0.4, sin(a) * 0.7)
	for tr in logic.traps:
		var k := str(tr.get("k", ""))
		if not _pools.has(k) or n[k] >= _pools[k].size():
			continue
		var sn: Node3D = _pools[k][n[k]]
		n[k] += 1
		sn.visible = true
		var grow := clampf((ItemLogic.TRAP_T - float(tr.t)) * 5.0, 0.05, 1.0) * clampf(float(tr.t) * 2.0, 0.05, 1.0)
		var sq := 1.0
		if k == "mush":      # يتنفس كأنه نابض، وينضغط حين يُداس
			sq = 1.0 + 0.07 * sin(_t * 5.0 + float(tr.s))
			for v in logic.runners:
				if absf(v.s - float(tr.s)) < 2.0 and absf(v.x - float(tr.x)) < 1.5 and v.vy > 3.0:
					sq = 1.35
		sn.global_transform = Transform3D(data.frame(tr.s).basis.scaled_local(Vector3(grow / sqrt(sq), grow * sq, grow / sqrt(sq))), data.world(tr.s, tr.x, data.deck_h(tr.s, tr.x) + 0.05))
	for k in _pools:
		for i in range(n[k], _pools[k].size()):
			(_pools[k][i] as Node3D).visible = false
	for i in range(RaceLogic.RACERS):
		var a := logic.runners[i]
		var ap := data.world(a.s, a.x, a.y)
		var bb: MeshInstance3D = _bubble[i]
		bb.visible = a.rescue or a.t_bubble > 0.0 and (a.t_bubble > 1.2 or fmod(a.t_bubble, 0.24) > 0.10)
		bb.global_position = ap + Vector3.UP * 0.95
		if bb.visible and not a.rescue and cam and cam.global_position.distance_to(bb.global_position) < 3.2:
			bb.visible = false      # لا تحجب الشاشة
		var f: CPUParticles3D = _chili[i]
		f.emitting = a.t_chili > 0.0
		f.global_position = ap + Vector3.UP * 0.5 - data.forward(a.s) * 0.4
		var wait := 0.0
		for st in it.storms:
			if int(st.target) == i:
				wait = 1.0
		_strikes[i] = float(_strikes[i]) - delta
		var cl: Node3D = _cloud[i]
		cl.visible = wait > 0.0 or float(_strikes[i]) > 0.0
		if cl.visible:
			cl.global_transform = Transform3D(data.frame(a.s).basis.scaled(Vector3.ONE * (1.25 if float(_strikes[i]) > 0.35 else 1.0)), ap + Vector3.UP * (3.1 - (0.7 if float(_strikes[i]) > 0.35 else 0.0)))
