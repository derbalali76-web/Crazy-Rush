class_name Shatter
extends Node3D
## الصندوق يتكسّر إلى ألواحه وشظاياه: تنطلق مع اتجاه الضربة، ترتد على الأرض، ثم تختفي. كلها نسخ في شبكتين، أي أمرا رسم.

const MAX := 40
const LIFE := 1.5

var _mm: Array[MultiMesh] = []
var _p: Array = []            # قطع حية: {m, i, x, v, ax, w, t, s, y}
var _free := [[], []]
var _dust: Array[CPUParticles3D] = []
var _di := 0
var wood := true


func _ready() -> void:
	var cols := _colors()
	var plank := MeshBuilder.new()
	plank.add_rbox(Vector3(0.30, 1.12, 0.10), 0.03, Color.WHITE, Transform3D.IDENTITY, 1)
	var chip := MeshBuilder.new()
	if wood:      # شظية رفيعة
		chip.add_rbox(Vector3(0.15, 0.50, 0.09), 0.025, Color.WHITE, Transform3D.IDENTITY, 1)
	else:
		chip.add_rbox(Vector3(0.30, 0.26, 0.24), 0.05, Color.WHITE, Transform3D.IDENTITY, 1)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.emission_enabled = true
	mat.emission = cols[0]
	mat.emission_energy_multiplier = 0.28 if wood else 0.35
	for mesh in [plank.build(), chip.build()]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = MAX
		var k := _mm.size()
		for i in range(MAX):
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			mm.set_instance_color(i, cols[i % cols.size()])
			_free[k].append(i)
		_mm.append(mm)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-2000, -300, -2000), Vector3(4000, 800, 4000))
		add_child(mi)
	for i in range(2):
		var d := CPUParticles3D.new()
		d.emitting = false
		d.one_shot = true
		d.explosiveness = 0.95
		d.local_coords = false
		d.amount = 10
		d.lifetime = 0.55
		d.direction = Vector3.UP
		d.spread = 75.0
		d.initial_velocity_min = 1.0
		d.initial_velocity_max = 3.2
		d.gravity = Vector3(0, -1.5, 0)
		d.scale_amount_min = 0.7
		d.scale_amount_max = 1.5
		var g := Gradient.new()
		var dc: Color = cols[0].lerp(Color(1, 0.95, 0.86), 0.6)
		g.set_color(0, Color(dc, 0.55))
		g.set_color(1, Color(dc, 0.0))
		d.color_ramp = g
		var q := AbilityFx.quad("dot", false)
		q.size = Vector2(0.8, 0.8)
		d.mesh = q
		add_child(d)
		_dust.append(d)


func _colors() -> Array:
	if TrackData.is_snow():
		wood = false
		return [Color("9fe0ff"), Color("d8f4ff"), Color("6cc4f4")]
	if TrackData.is_city():
		wood = false
		return [Color("7a8cff"), Color("3a3f7a"), Color("ff6ad0")]
	if TrackData.is_volcano():
		return [Color("c07a50"), Color("96583a"), Color("dc9a68")]
	return [Color("e08a3c"), Color("b8642a"), Color("f2b066")]


## foot: موضع الصندوق على الأرض بميلها. push: سرعة من كسره.
func burst(foot: Transform3D, push: Vector3) -> void:
	var up := foot.basis.y.normalized()
	var n := 8 if Settings.quality == Settings.Quality.LOW else 12
	var core := foot.origin + up * 0.62
	if wood:
		for i in range(n):      # ألواح الوجوه الأربعة كما كانت مصفوفة
			var a := TAU * float(i % 4) / 4.0
			var out := foot.basis.orthonormalized() * Vector3(sin(a), 0, cos(a))
			var side := up.cross(out)
			var at := core + out * 0.56 + side * (float(i / 4) - (n / 4 - 1) * 0.5) * 0.36
			_add(0, Transform3D(Basis(side, up, out).orthonormalized(), at), push * randf_range(0.45, 0.95) + out * randf_range(1.5, 4.0) + up * randf_range(3.5, 7.5), foot.origin)
	for i in range(n if wood else n + 6):
		var dir := Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)).normalized()
		_add(1, Transform3D(Basis(dir, randf() * TAU), core + dir * 0.45), push * randf_range(0.35, 1.1) + dir * randf_range(2.0, 5.0) + up * randf_range(2.5, 6.5), foot.origin)
	var d := _dust[_di % 2]
	_di += 1
	d.global_position = core
	d.restart()
	d.emitting = true


func _add(m: int, x: Transform3D, v: Vector3, foot: Vector3) -> void:
	if _free[m].is_empty():
		return
	_p.append({"m": m, "i": _free[m].pop_back(), "x": x, "v": v, "ax": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), "w": randf_range(5.0, 13.0), "t": LIFE * randf_range(0.75, 1.0), "y": foot.y + 0.06, "s": randf_range(0.8, 1.1)})


func step(delta: float) -> void:
	for k in range(_p.size() - 1, -1, -1):
		var d: Dictionary = _p[k]
		d.t -= delta
		if d.t <= 0.0:
			_mm[d.m].set_instance_transform(d.i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			_free[d.m].append(d.i)
			_p.remove_at(k)
			continue
		d.v.y -= 17.0 * delta
		d.x.origin += d.v * delta
		if d.x.origin.y < d.y and d.v.y < 0.0:      # ارتداد يخمد
			d.x.origin.y = d.y
			d.v = Vector3(d.v.x * 0.62, -d.v.y * 0.38, d.v.z * 0.62)
			d.w *= 0.55
		d.x.basis = Basis(d.ax, d.w * delta) * d.x.basis
		_mm[d.m].set_instance_transform(d.i, Transform3D(d.x.basis.scaled(Vector3.ONE * d.s * clampf(d.t * 3.0, 0.0, 1.0)), d.x.origin))
