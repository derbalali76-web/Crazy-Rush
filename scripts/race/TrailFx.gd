class_name TrailFx
extends Node3D
## أثر الركض: شريط مضيء على الأرض يتبع القدمين + حبيبات بشكل الأثر. شبكة واحدة تُحدَّث في مكانها.

const N := 18                 # نقاط الشريط
const GAP := 0.30             # متر بين كل نقطتين
var kind := 0
var width := 0.42
var _pts := PackedVector3Array()
var _side := PackedVector3Array()
var _im: ImmediateMesh
var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _p: CPUParticles3D
var _t := 0.0
var _pow := 0.0


static func make(kind_: int, light := false) -> TrailFx:
	if kind_ <= 0 or kind_ >= Extras.TRAILS.size():
		return null
	var t := TrailFx.new()
	t.kind = kind_
	t._build(light)
	return t


static func pmat(p: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = load("res://assets/ui/trails/p_%s.webp" % p)
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build(light: bool) -> void:
	var d: Dictionary = Extras.TRAILS[kind]
	top_level = true
	_im = ImmediateMesh.new()
	_mi = MeshInstance3D.new()
	_mi.mesh = _im
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.extra_cull_margin = 8.0
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/trail.gdshader")
	_mat.set_shader_parameter("col_a", d.a)
	_mat.set_shader_parameter("col_b", d.b)
	_mat.set_shader_parameter("mode", int(d.mode))
	_mi.material_override = _mat
	add_child(_mi)
	_p = CPUParticles3D.new()
	_p.amount = 8 if light else 20
	_p.lifetime = 0.9
	_p.local_coords = false
	_p.emitting = false
	_p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_p.emission_box_extents = Vector3(0.28, 0.10, 0.28)
	_p.direction = Vector3(0, 1, 0)
	_p.spread = 60.0
	_p.initial_velocity_min = 0.4
	_p.initial_velocity_max = 1.3
	_p.gravity = Vector3(0, 0.9 if d.p in ["bubble", "flame", "heart"] else -1.2, 0)
	_p.angle_min = -30.0 if d.p != "bubble" else 0.0
	_p.angle_max = 30.0 if d.p != "bubble" else 0.0
	_p.angular_velocity_max = 0.0 if d.p in ["bubble", "heart", "flame"] else 160.0
	_p.scale_amount_min = 0.55
	_p.scale_amount_max = 1.15
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.25))
	cv.add_point(Vector2(0.2, 1.0))
	cv.add_point(Vector2(1, 0.0))
	_p.scale_amount_curve = cv
	var q := QuadMesh.new()
	q.size = Vector2(0.26, 0.26)
	q.material = pmat(str(d.p))
	_p.mesh = q
	if kind == 6:      # قوس قزح: نجوم بكل الألوان
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
		g.colors = PackedColorArray([Color("ff5a5a"), Color("ffb03a"), Color("fff04a"), Color("5aff7a"), Color("5ab0ff"), Color("d07aff")])
		_p.color_initial_ramp = g
	elif d.p == "star":
		_p.color = Color(1.0, 0.86, 0.25)
	add_child(_p)


func reset() -> void:
	_pts.clear()
	_side.clear()
	_pow = 0.0
	if _im:
		_im.clear_surfaces()


## pos القدمان، right يمين المتسابق، on يركض على الأرض، boost اندفاع.
func tick(delta: float, pos: Vector3, right: Vector3, on: bool, boost := false) -> void:
	_t += delta
	if not _pts.is_empty() and _pts[0].distance_to(pos) > 6.0:      # عودة من حفرة أو انتقال
		reset()
	_pow = move_toward(_pow, (1.0 if boost else 0.8) if on else 0.0, delta * 4.0)
	var head := pos + Vector3(0, 0.07, 0)
	if _pts.size() < 2:
		_pts = PackedVector3Array([head, head])
		_side = PackedVector3Array([right, right])
	_pts[0] = head
	_side[0] = right
	if _pts[1].distance_to(head) > GAP:
		_pts.insert(1, head)
		_side.insert(1, right)
		if _pts.size() > N:
			_pts.resize(N)
			_side.resize(N)
	_p.global_position = pos + Vector3(0, 0.22, 0)
	_p.emitting = on and _pow > 0.1
	_p.speed_scale = 1.35 if boost else 1.0
	_draw_strip(1.25 if boost else 1.0)


## للعرض في المتجر: المتسابق ثابت والأرض تجري تحته.
func scroll(offset: Vector3) -> void:
	for i in range(1, _pts.size()):
		_pts[i] += offset


func _draw_strip(k: float) -> void:
	_im.clear_surfaces()
	_mi.visible = _pow > 0.02 and _pts.size() > 2
	if not _mi.visible:
		return
	_mat.set_shader_parameter("power", _pow)
	_mat.set_shader_parameter("flow", _t)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _pts.size()
	for i in range(n):
		var v := float(i) / float(N - 1)
		_im.surface_set_uv(Vector2(0, v))
		_im.surface_add_vertex(_pts[i] - _side[i] * width * k)
		_im.surface_set_uv(Vector2(1, v))
		_im.surface_add_vertex(_pts[i] + _side[i] * width * k)
	_im.surface_end()
