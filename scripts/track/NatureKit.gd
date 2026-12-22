class_name NatureKit
extends RefCounted
## نباتات وصخور ثلاثية الأبعاد حقيقية (Quaternius Ultimate Stylized Nature، CC0) بدل اللوحات المسطحة.
## تُرسم بإضاءة وظلال حقيقية عبر MultiMesh لكل شريحة. enabled=false يعيد النسخة المسطحة (اختبار A/B).

static var enabled := true

const D := "res://assets/nature3d/"
## نوع اللوحة القديمة -> [نماذج بديلة، مقياس أساسي، يلقي ظلًا]
const MAP := {
	"oak": [["MapleTree_1@Green", "MapleTree_2@Green"], 1.35, true],
	"pine": [["PineTree_1", "PineTree_2", "PineTree_2"], 1.7, true],
	"oak_far": [["MapleTree_1@Green", "MapleTree_2@Green"], 1.35, false],
	"pine_far": [["PineTree_1", "PineTree_2"], 1.7, false],
	"pink_tree": [["MapleTree_1@Pink", "MapleTree_2@Pink"], 1.25, true],
	"bush": [["Bush", "Bush_Flowers", "Bush_Large", "Bush_Large_Flowers", "Bush_Small_Flowers"], 2.1, false],
	"boulder1": [["Rock_5", "Rock_2"], 2.6, true],
	"boulder2": [["Rock_3", "Rock_1"], 2.6, true],
	"boulder3": [["Rock_4", "Rock_5"], 2.2, true],
	"rock": [["Rock_1", "Rock_2", "Rock_3"], 2.4, true],
	"grass_tall": [["Grass_Large"], 2.6, false],
	"grass_short": [["Grass_Small", "Grass_Large"], 2.2, false],
	"plant": [["Plant_1", "Plant_Flowers"], 1.6, false],
	"fern": [["Plant_2", "Plant_1"], 1.7, false],
	"flower_pink": [["Flower_1_Clump", "Flower_2_Clump"], 2.4, false],
	"flower_white": [["Flower_3_Clump", "Flower_4_Clump"], 2.4, false],
}
const TEX := {
	"NormalTree_Bark": "NormalTree_Bark", "NormalTree_Leaves": "NormalTree_Leaves",
	"PineTree_Bark": "PineTree_Bark", "PineTree_Leaves": "PineTree_Leaves",
	"MapleTree_Bark": "MapleTree_Bark", "MapleTree_Leaves": "MapleTree_Leaves",
	"Bush_Leaves": "Bush_Leaves", "Flowers": "Flowers", "Grass": "Grass", "Rock": "Rocks_Violet",
}
## تلوين إضافي لكل خامة كي تتناسق مع ألوان الحلبة المشبعة
const TINT := {
	"PineTree_Leaves": Color(0.62, 0.85, 0.42), "NormalTree_Leaves": Color(0.72, 0.88, 0.58),
	"Grass": Color(0.85, 1.05, 0.7), "Bush_Leaves": Color(0.95, 1.08, 0.85),
	"MapleTree_Leaves_Green": Color(0.78, 0.9, 0.7), "MapleTree_Bark": Color(1.0, 0.78, 0.58),
}

## خامات الأوراق: [لون القاعدة، لون القمة، الارتفاع بالمتر، الاهتزاز]
const LEAF := {
	"Bush_Leaves": [Color(0.44, 0.60, 0.36), Color(0.88, 0.98, 0.52), 1.5, 0.03],
	"Grass": [Color(0.40, 0.58, 0.34), Color(0.92, 1.0, 0.56), 1.0, 0.07],
	"PineTree_Leaves": [Color(0.34, 0.50, 0.40), Color(0.72, 0.92, 0.50), 9.0, 0.10],
	"NormalTree_Leaves": [Color(0.40, 0.54, 0.36), Color(0.82, 0.95, 0.56), 7.0, 0.10],
	"MapleTree_Leaves_Green": [Color(0.40, 0.52, 0.36), Color(0.92, 1.0, 0.60), 7.5, 0.10],
}

## مسافة الإخفاء لكل نوع (0 = دائم)
const VIS := {"grass_tall": 45.0, "grass_short": 40.0, "flower_pink": 45.0, "flower_white": 45.0, "plant": 60.0, "fern": 60.0, "bush": 80.0, "rock": 110.0, "boulder1": 130.0, "boulder2": 130.0, "boulder3": 130.0}

## ميزانية المثلثات للنماذج الثقيلة (تبسيط تلقائي عند التحميل)
const BUDGET := {"MapleTree_1": 2200, "MapleTree_2": 2200, "PineTree_1": 1800, "PineTree_2": 1800, "PineTree_3": 1800, "Flower_1_Clump": 600, "Flower_2_Clump": 600}

static var _meshes := {}     # name -> [Mesh, Transform3D]
static var _mats := {}


static func handles(kind: String) -> bool:
	return enabled and MAP.has(kind)


static func _load(n: String) -> Array:
	if _meshes.has(n):
		return _meshes[n]
	var file := n.get_slice("@", 0)
	var variant := n.get_slice("@", 1) if n.contains("@") else ""
	var ps: PackedScene = load(D + file + ".fbx")
	var root := ps.instantiate()
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	# مثل قوالب الحزمة: نلغي دوران محور FBX ونبقي المقياس فقط
	var xf := Transform3D(Basis.from_scale(mi.transform.basis.get_scale()), Vector3.ZERO)
	var src: Mesh = mi.mesh
	var mesh := ArrayMesh.new()
	var target: float = float(BUDGET.get(file, 0))
	for i in src.get_surface_count():
		var arrs: Array = src.surface_get_arrays(i)
		if target > 0.0:
			arrs = _simplify(arrs, target / float(_tri_count(src)))
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
		var mn: String = src.surface_get_material(i).resource_name if src.surface_get_material(i) else "Rock"
		mesh.surface_set_material(i, _mat(mn + ("_" + variant if variant != "" and mn.ends_with("Leaves") else "")))
	root.free()
	_meshes[n] = [mesh, xf]
	return _meshes[n]


static func _mat(mn: String) -> Material:
	if _mats.has(mn):
		return _mats[mn]
	if LEAF.has(mn):
		var lf: Array = LEAF[mn]
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/leaves.gdshader")
		sm.set_shader_parameter("tex", load(D + "tex/" + String(TEX.get(mn, mn)) + ".png"))
		sm.set_shader_parameter("low", lf[0])
		sm.set_shader_parameter("high", lf[1])
		sm.set_shader_parameter("height", lf[2])
		sm.set_shader_parameter("sway", lf[3])
		_mats[mn] = sm
		return sm
	var m := StandardMaterial3D.new()
	var tn: String = TEX.get(mn, mn if ResourceLoader.exists(D + "tex/" + mn + ".png") else "Rocks_Violet")
	m.albedo_texture = load(D + "tex/" + tn + ".png")
	m.albedo_color = TINT.get(mn, Color.WHITE)
	m.roughness = 1.0
	m.metallic_specular = 0.2
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var leafy := mn.contains("Leaves") or mn == "Flowers" or mn == "Grass"
	if leafy:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# إضاءة خلفية خفيفة للأوراق: تبدو أنعم وأقرب للأسلوب الكرتوني
	if leafy:
		m.backlight_enabled = true
		m.backlight = Color(0.25, 0.32, 0.12)
	WaterfallArt._near_fade(m)
	_mats[mn] = m
	return m


## يحوّل تحويلات اللوحات (أصل على الأرض + مقياس) إلى نسخ مجسمة بدوران عشوائي.
static func emit(kind: String, xfs: Array, node: Node3D, shadows: bool) -> void:
	var spec: Array = MAP[kind]
	var names: Array = spec[0]
	var base: float = spec[1]
	var groups := {}
	for xf in xfs:
		var o: Vector3 = (xf as Transform3D).origin
		var h := fposmod(sin(o.x * 12.9898 + o.z * 78.233) * 43758.5453, 1.0)
		var nm: String = names[int(h * names.size()) % names.size()]
		var sc: float = (xf as Transform3D).basis.get_scale().x * base * (0.88 + 0.24 * fposmod(h * 7.13, 1.0))
		var yaw := h * TAU * 3.0
		var t := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), o + Vector3(0, 0.04, 0))
		if not groups.has(nm):
			groups[nm] = []
		groups[nm].append(t)
	for nm in groups.keys():
		var md := _load(nm)
		var lxf: Transform3D = md[1]
		var arr: Array = groups[nm]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = md[0]
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, (arr[i] as Transform3D) * lxf)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (shadows and bool(spec[2])) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# الصغير يختفي بعيدًا (لا يُرى أصلًا ويكلف مثلثات)
		inst.visibility_range_end = float(VIS.get(kind, 0.0))
		inst.visibility_range_end_margin = 8.0
		inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		node.add_child(inst)


static func _tri_count(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		var a: Array = m.surface_get_arrays(i)
		n += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


## تبسيط بمولّد LOD في Godot: نأخذ أول مستوى يقل عن النسبة المطلوبة من المثلثات.
static func _simplify(arrs: Array, ratio: float) -> Array:
	if ratio >= 0.98:
		return arrs
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrs)
	im.generate_lods(25.0, 60.0, [])
	var base := (arrs[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	var best: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		var idx: PackedInt32Array = im.get_surface_lod_indices(0, l)
		best = idx
		if float(idx.size()) <= float(base) * ratio:
			break
	var out := arrs.duplicate()
	out[Mesh.ARRAY_INDEX] = best
	return out
