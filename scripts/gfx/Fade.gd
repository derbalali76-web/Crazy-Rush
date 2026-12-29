class_name Fade
extends Node
## ما يقترب من الكاميرا يشف (discard منقّط)، لكن وجود discard في شيدر يمنع معالج الهاتف من تخطي المخفي: كانت الغابة تُلوَّن طبقة فوق طبقة.
## قياس هاتف علي (Adreno 710): الحلبة وحدها أكثر من نصف زمن الإطار. لذلك تُرسم العناصر بنسخة صلبة من الشيدر، وما يمس الكاميرا وحده ينتقل إلى نسخة الشفافية.

const MARGIN := 2.6          # ما تقطعه الكاميرا بين تحديثين
static var _solid := {}      # خامة -> [WeakRef للخامة الأصل، الصلبة، الشيدر الذي بُنيت منه]
static var _sh := {}         # شيدر -> نسخته الصلبة

var _groups: Array = []      # [عقدة الشريحة، [عناصرها]]
var _gi := 0
var _hot: Array = []         # مجموعات قريبة تُفحص نسخها واحدة واحدة
var _last := Vector3.INF
var _n := 0


class Item:
	var g: GeometryInstance3D
	var fade: Material
	var solid: Material
	var r := 3.7
	var box: AABB            # بإحداثيات العقدة
	var still := false       # مجموعة ثابتة: تُفصل نسخها
	var xf: Array = []
	var inv: Array = []
	var fwd: Array = []
	var twin: MultiMeshInstance3D
	var out := PackedByteArray()
	var on := false


static func can(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("float fd =") and (m as ShaderMaterial).shader.code.contains("discard;")


static func solid_of(m: ShaderMaterial) -> ShaderMaterial:
	var id := m.get_instance_id()
	var e: Array = _solid.get(id, [])
	if e.is_empty() or e[0].get_ref() != m:
		e = [weakref(m), m.duplicate(), null]
		_solid[id] = e
	if e[2] != m.shader:
		if not _sh.has(m.shader):
			var s := Shader.new()
			var out := PackedStringArray()
			for l in m.shader.code.split("\n"):
				if not l.contains("discard;"):
					out.append(l)
			s.code = "\n".join(out)
			_sh[m.shader] = s
		e[1].shader = _sh[m.shader]
		e[2] = m.shader
	return e[1]


func _ready() -> void:
	process_priority = 900      # بعد الكاميرا


## بعد بناء الحلبة وقبل تسخين الشيدرات.
func setup(view: TrackView) -> void:
	for root in view.get_children():
		if not root is Node3D:
			continue
		var items: Array = []
		var all: Array = root.find_children("*", "GeometryInstance3D", true, false)
		if root is GeometryInstance3D:
			all.append(root)
		for g in all:
			if not can(g.material_override):
				continue
			if root.name == "Far":      # خلفية بعيدة لا تمس الكاميرا أبدًا
				g.material_override = solid_of(g.material_override)
				continue
			var it := Item.new()
			it.g = g
			it.fade = g.material_override
			it.solid = solid_of(it.fade)
			var f0 = it.fade.get_shader_parameter("fade0")
			var fw = it.fade.get_shader_parameter("fade_w")
			it.r = (float(f0) if f0 != null else 1.8) + (float(fw) if fw != null else 2.4)
			it.box = g.get_aabb()
			it.still = g.has_meta("still") and g.multimesh.instance_count > 1
			g.material_override = it.solid
			g.set_meta("fade", it.fade)      # Prewarm يجهّز النسختين
			items.append(it)
		if not items.is_empty():
			_groups.append([root, items, false])


func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _groups.is_empty():
		return
	update(cam.get_camera_transform().origin)


func update(c: Vector3) -> void:
	_n += 1
	if c.distance_squared_to(_last) > 36.0:      # قفزة كاميرا (بداية، إعادة، بوابة): الكل الآن
		for gr in _groups:
			_near(gr, c)
		for it in _hot:
			_split(it, c)
	else:
		for k in range(_groups.size()):      # شريحة ظاهرة واحدة في كل إطار
			_gi = (_gi + 1) % _groups.size()
			if (_groups[_gi][0] as Node3D).visible or _groups[_gi][2]:      # أو اختفت وفيها ما لم يُعَد بعد
				_near(_groups[_gi], c)
				break
		for i in range(_hot.size()):
			if (i + _n) % 3 == 0:
				_split(_hot[i], c)
	_last = c


static func _dist(b: AABB, x: Transform3D, inv: Transform3D, c: Vector3) -> float:
	return (x * (inv * c).clamp(b.position, b.end)).distance_to(c)


func _near(gr: Array, c: Vector3) -> void:
	var vis: bool = (gr[0] as Node3D).visible
	gr[2] = false
	for it: Item in gr[1]:
		if not is_instance_valid(it.g):
			continue
		var x := it.g.global_transform
		var on := vis and _dist(it.box, x, x.affine_inverse(), c) < it.r + 9.0
		if on:
			gr[2] = true
		if on == it.on:
			continue
		it.on = on
		if not it.still:
			it.g.material_override = it.fade if on else it.solid
		elif on:
			_hot.append(it)
		else:
			_split(it, Vector3.INF)
			_hot.erase(it)


## نسخ المجموعة التي تكاد تمس الكاميرا تنتقل إلى توأم بخامة الشفافية، والباقي يبقى صلبًا.
func _split(it: Item, c: Vector3) -> void:
	if not is_instance_valid(it.g):
		return
	var mm: MultiMesh = it.g.multimesh
	if it.xf.is_empty():
		for i in range(mm.instance_count):
			var t := mm.get_instance_transform(i)
			it.xf.append(t)
			it.fwd.append(it.g.global_transform * t)
			it.inv.append((it.fwd[i] as Transform3D).affine_inverse())
		it.out.resize(mm.instance_count)
	var mb := mm.mesh.get_aabb()
	var far := c == Vector3.INF
	var changed := false
	for i in range(it.xf.size()):
		var near := 0
		if not far:
			near = int(_dist(mb, it.fwd[i], it.inv[i], c) < it.r + MARGIN)
		if near != it.out[i]:
			it.out[i] = near
			changed = true
			mm.set_instance_transform(i, it.xf[i] if near == 0 else Transform3D(Basis.from_scale(Vector3.ZERO), (it.xf[i] as Transform3D).origin))
	if not changed:
		return
	if it.twin == null:
		it.g.custom_aabb = it.box      # مسافة الظهور ومستوى التبسيط لا يتغيران بنقل النسخ
		var tm := MultiMesh.new()
		tm.transform_format = MultiMesh.TRANSFORM_3D
		tm.use_colors = mm.use_colors
		tm.mesh = mm.mesh
		tm.instance_count = mm.instance_count
		it.twin = MultiMeshInstance3D.new()
		it.twin.multimesh = tm
		it.twin.material_override = it.fade
		it.twin.custom_aabb = it.box
		it.twin.cast_shadow = it.g.cast_shadow
		it.twin.transform = it.g.transform
		it.twin.lod_bias = it.g.lod_bias
		it.g.get_parent().add_child(it.twin)
	it.twin.visibility_range_begin = it.g.visibility_range_begin
	it.twin.visibility_range_end = it.g.visibility_range_end
	var k := 0
	for i in range(it.out.size()):
		if it.out[i] == 1:
			it.twin.multimesh.set_instance_transform(k, it.xf[i])
			if mm.use_colors:
				it.twin.multimesh.set_instance_color(k, mm.get_instance_color(i))
			k += 1
	it.twin.multimesh.visible_instance_count = k
	it.twin.visible = k > 0
