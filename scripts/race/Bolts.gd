class_name Bolts
extends Node3D
## برق بعيد فوق البركان: خطوط متكسّرة بفروع تُولَّد مرة واحدة، تومض برفق خلف الجبال. وميض هادئ ومتباعد حتى لا يؤذي العين.

const SHAPES := 4
const DIST := 190.0

var _node: MeshInstance3D
var _halo: MeshInstance3D
var _shapes: Array[Mesh] = []
var _mat: StandardMaterial3D
var _hmat: StandardMaterial3D
var _wait := 3.5
var _t := -1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_mat = _make_mat(Color(1.0, 0.86, 1.0))
	_hmat = _make_mat(Color(0.95, 0.45, 0.85))
	_hmat.albedo_texture = AbilityFx.texture("dot")
	for i in range(SHAPES):
		_shapes.append(_bolt())
	_node = MeshInstance3D.new()
	_node.mesh = _shapes[0]
	_node.material_override = _mat
	_halo = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(190, 120)
	_halo.mesh = q
	_halo.material_override = _hmat
	for m in [_node, _halo]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)


func _make_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.albedo_color = c
	return m


## كسر نقاط المنتصف، ثم شريط يضيق نحو الأسفل.
func _path(a: Vector2, b: Vector2, rough: float, depth: int) -> PackedVector2Array:
	var pts := PackedVector2Array([a, b])
	var amp := a.distance_to(b) * rough
	for k in range(depth):
		var out := PackedVector2Array()
		for i in range(pts.size() - 1):
			var d := (pts[i + 1] - pts[i])
			out.append(pts[i])
			out.append((pts[i] + pts[i + 1]) * 0.5 + Vector2(-d.y, d.x).normalized() * _rng.randf_range(-amp, amp))
		out.append(pts[pts.size() - 1])
		pts = out
		amp *= 0.52
	return pts


func _ribbon(st: SurfaceTool, pts: PackedVector2Array, w0: float, w1: float) -> void:
	for i in range(pts.size() - 1):
		var u0 := float(i) / (pts.size() - 1)
		var u1 := float(i + 1) / (pts.size() - 1)
		var d := (pts[i + 1] - pts[i]).normalized()
		var s := Vector2(-d.y, d.x)
		var a := lerpf(w0, w1, u0)
		var b := lerpf(w0, w1, u1)
		var p := [pts[i] - s * a, pts[i] + s * a, pts[i + 1] - s * b, pts[i + 1] + s * b]
		for k in [0, 1, 2, 1, 3, 2]:
			st.add_vertex(Vector3(p[k].x, p[k].y, 0.0))


func _bolt() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var main := _path(Vector2(0, 100), Vector2(_rng.randf_range(-22, 22), -8), 0.16, 5)
	_ribbon(st, main, 0.95, 0.35)
	for k in range(4):
		var i := _rng.randi_range(5, main.size() - 9)
		var sd := -1.0 if k % 2 == 0 else 1.0
		_ribbon(st, _path(main[i], main[i] + Vector2(sd * _rng.randf_range(12, 30), -_rng.randf_range(14, 34)), 0.17, 3), 0.42, 0.08)
	return st.commit()


func step(delta: float, cam: Camera3D) -> void:
	if _t < 0.0:
		_wait -= delta
		if _wait <= 0.0:
			strike(cam)
		return
	_t += delta
	# لمعة، خفوت، لمعة أضعف، ثم ذيل ناعم
	var a := 1.0 if _t < 0.07 else 0.25 if _t < 0.13 else 0.75 if _t < 0.20 else maxf(0.75 * (1.0 - (_t - 0.20) / 0.35), 0.0)
	_mat.albedo_color.a = a
	_hmat.albedo_color.a = 0.30 * smoothstep(0.0, 0.05, _t) * (a * 0.5 + 0.5 * maxf(1.0 - _t / 0.6, 0.0))
	if _t > 0.6:
		_t = -1.0
		_wait = _rng.randf_range(6.0, 11.0)
		_node.visible = false
		_halo.visible = false


func strike(cam: Camera3D) -> void:
	var f := -cam.global_basis.z
	var yaw := atan2(-f.x, -f.z) + deg_to_rad(_rng.randf_range(10.0, 32.0)) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var dir := -Basis(Vector3.UP, yaw).z
	var at := cam.global_position + dir * DIST
	_node.mesh = _shapes[_rng.randi() % SHAPES]
	_node.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	_halo.global_transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 82.0 + dir * 4.0)
	_node.visible = true
	_halo.visible = true
	_t = 0.0
	_mat.albedo_color.a = 1.0
