class_name Fade
extends Node
## ما يقترب من الكاميرا يشف (discard منقّط)، لكن وجود discard في شيدر يمنع معالج الهاتف من تخطي المخفي: كانت الغابة تُلوَّن طبقة فوق طبقة.
## قياس هاتف علي (Adreno 710): الحلبة وحدها أكثر من نصف زمن الإطار. لذلك تُرسم العناصر بنسخة صلبة من الشيدر، وما يمس الكاميرا وحده ينتقل إلى نسخة الشفافية.

const MARGIN := 2.6          # ما تقطعه الكاميرا بين تحديثين
static var _mats := {}       # "خامة+نوع" -> [WeakRef للخامة الأصل، النسخة، الشيدر الذي بُنيت منه]
static var _sh := {}         # "شيدر+نوع" -> نسخته
static var vlit := true

var _groups: Array = []      # [عقدة الشريحة، [عناصرها]]
var _gi := 0
var _grounds: Array = []     # [عقدة، الخامة، نسخة المرور الواحد، بعيدة؟، حدودها]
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


static func ground(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("diffuse_lambert_wrap, specular_disabled;") and (m as ShaderMaterial).shader.code.contains("void vertex() { wp = ")


## أرض أبعد من مدى الظل: مرور واحد أيضًا، بإضاءة لامبرت الملتفة نفسها.
static func _ground_one(code: String) -> String:
	code = code.replace("specular_disabled;", "specular_disabled, unshaded;")
	code = code.replace("void vertex() { wp = ", """global uniform vec3 sun_dir;
global uniform vec3 sun_col;
global uniform vec3 amb_col;
global uniform vec3 amb_v;
global uniform vec3 refl;
varying vec3 v_sun;
void vertex() { v_sun = pow(sun_col * max(dot(normalize(MODEL_NORMAL_MATRIX * NORMAL), sun_dir) + 1.0, 0.0) * 0.25 + amb_v, vec3(0.4545)); wp = """)
	var at := code.rfind("}")
	return code.left(at) + "	ALBEDO = ALBEDO * v_sun + pow(pow(ALBEDO, vec3(2.2)) * amb_col + pow(EMISSION, vec3(2.2)) + refl, vec3(0.4545));\n}\n"


## قيمة تتغير أثناء السباق تصل إلى نسخ الخامة أيضًا.
static func sync(m: ShaderMaterial, k: String, v: Variant) -> void:
	m.set_shader_parameter(k, v)
	for a in ["00", "01", "10", "11"]:
		var e: Array = _mats.get("%d%s" % [m.get_instance_id(), a], [])
		if not e.is_empty():
			e[1].set_shader_parameter(k, v)


## solid: بلا discard. lit: مرور رسم واحد بدل اثنين، بلا ظل ساقط على العنصر نفسه (ظله على الأرض يبقى). ألواح الجسور وحدها تستقبل الظل.
static func variant(m: ShaderMaterial, solid: bool, one: bool) -> ShaderMaterial:
	one = one and vlit and (m.shader.code.contains("#ifdef VLIT") or ground(m))
	if not solid and not one:
		return m
	var id := "%d%d%d" % [m.get_instance_id(), int(solid), int(one)]
	var e: Array = _mats.get(id, [])
	if e.is_empty() or e[0].get_ref() != m:
		e = [weakref(m), m.duplicate(), null]
		_mats[id] = e
	if e[2] != m.shader:
		var sk := "%d%d%d" % [m.shader.get_instance_id(), int(solid), int(one)]
		if not _sh.has(sk):
			var s := Shader.new()
			var out := PackedStringArray()
			for l in m.shader.code.split("\n"):
				if not (solid and l.contains("discard;")):
					out.append(l)
			var code := "\n".join(out)
			if one and ground(m):
				code = _ground_one(code)
			elif one:
				code = code.replace("specular_disabled;", "specular_disabled, unshaded;\n#define VLIT")
			s.code = code
			_sh[sk] = [s, m.shader]      # الأصل محفوظ: رقمه لا يُعاد استعماله
		e[1].shader = _sh[sk][0]
		e[2] = m.shader
	return e[1]


var env: Environment
var sun: DirectionalLight3D
var _lk := []
static var REFL := 0.009      # عُويرت على صور المحرك


## متوسط لون السماء (خطي).
func _sky() -> Color:
	var pm := env.sky.sky_material as PanoramaSkyMaterial if env.sky else null
	if pm == null or pm.panorama == null:
		return Color(0.35, 0.5, 0.7)
	var im := pm.panorama.get_image()
	if im == null:
		return Color(0.35, 0.5, 0.7)
	if im.is_compressed():
		im.decompress()
	im.resize(8, 4, Image.INTERPOLATE_BILINEAR)
	var c := Color(0, 0, 0)
	for y in 4:
		for x in 8:
			c += im.get_pixel(x, y).srgb_to_linear() / 32.0
	return c


## ضوء النسخة ذات المرور الواحد يتبع الشمس والمحيط (يتغيران في اللفات وعند تغيير الجودة).
func light() -> void:
	if env == null or sun == null:
		return
	var k := [sun.light_color, sun.light_energy, sun.shadow_enabled, sun.rotation, env.ambient_light_color, env.ambient_light_energy]
	if k == _lk:
		return
	_lk = k
	var c := sun.light_color.srgb_to_linear() * sun.light_energy
	var a := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy
	var av := Vector3(a.r, a.g, a.b)
	RenderingServer.global_shader_parameter_set("sun_dir", Basis.from_euler(sun.rotation).z)
	RenderingServer.global_shader_parameter_set("sun_col", Vector3(c.r, c.g, c.b))
	# بلا ظلال يرسم المحرك كل شيء في مرور واحد: الجمع قبل الترميز
	RenderingServer.global_shader_parameter_set("amb_col", av if sun.shadow_enabled else Vector3.ZERO)
	var rf := _sky() * REFL * (1.0 if sun.shadow_enabled else 0.3)
	RenderingServer.global_shader_parameter_set("refl", Vector3(rf.r, rf.g, rf.b))
	RenderingServer.global_shader_parameter_set("amb_v", Vector3.ZERO if sun.shadow_enabled else av)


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
			if ground(g.material_override):
				_grounds.append([g, g.material_override, variant(g.material_override, false, true), false, g.global_transform * g.get_aabb()])
				continue
			if not can(g.material_override):
				continue
			if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				g.material_override = variant(g.material_override, true, true)
				continue
			if root.name == "Far":      # خلفية بعيدة لا تمس الكاميرا أبدًا
				g.material_override = variant(g.material_override, true, true)
				continue
			var it := Item.new()
			it.g = g
			var src: ShaderMaterial = g.material_override
			var one: bool = not g.has_meta("deck")
			it.fade = variant(src, false, one)
			it.solid = variant(src, true, one)
			var f0 = src.get_shader_parameter("fade0")
			var fw = src.get_shader_parameter("fade_w")
			it.r = (float(f0) if f0 != null else 1.8) + (float(fw) if fw != null else 2.4)
			it.box = g.get_aabb()
			it.still = g.has_meta("still") and g.multimesh.instance_count > 1
			g.material_override = it.solid
			g.set_meta("fade", it.fade)      # Prewarm يجهّز النسختين
			items.append(it)
		if not items.is_empty():
			_groups.append([root, items, false])


func _process(_d: float) -> void:
	light()
	var cam := get_viewport().get_camera_3d()
	if cam == null or _groups.is_empty():
		return
	update(cam.get_camera_transform().origin)


func update(c: Vector3) -> void:
	_n += 1
	if _n % 8 == 1 and sun != null and sun.shadow_enabled:
		for e in _grounds:
			var b: AABB = e[4]
			var far := c.distance_to(c.clamp(b.position, b.end)) > 47.0
			if far != e[3] and is_instance_valid(e[0]):
				e[3] = far
				e[0].material_override = e[2] if far else e[1]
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
