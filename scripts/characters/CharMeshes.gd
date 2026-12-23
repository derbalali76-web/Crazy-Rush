class_name CharMeshes
extends RefCounted
## مجسمات الشخصيات وأزيائها: شبكة .res ونسيج لكل زي فوق هيكل واحد مشترك (rig.glb). تُولَّد بـ tools/blender/chars.

const RIG := "res://assets/characters/rig.glb"
const DIR := "res://assets/characters/mesh/"
const SHADER := "res://shaders/hero.gdshader"
static var _mats := {}


static func path(id: String, costume := 0) -> String:
	return "%s%s_%d" % [DIR, id, costume]


static func has(id: String, costume := 0) -> bool:
	return ResourceLoader.exists(path(id, costume) + ".res")


static func mesh(id: String, costume := 0) -> Mesh:
	if not has(id, costume):
		costume = 0
		if not has(id, 0):
			return null
	return load(path(id, costume) + ".res")


## قطعة جوائز (chest / lid / gem / coin / star) بنفس خامة الأبطال.
static func prop(n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = load("%sprop_%s.res" % [DIR, n])
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("tex", load("%sprop_%s.webp" % [DIR, n]))
	mi.material_override = m
	return mi


static func texture(id: String, costume := 0) -> Texture2D:
	return load(path(id, costume if has(id, costume) else 0) + ".webp")


static func material(id: String, costume := 0, outline := true) -> ShaderMaterial:
	var key := "%s_%d_%d" % [id, costume, int(outline)]
	if _mats.has(key) and _mats[key].get_ref() != null:
		return _mats[key].get_ref()
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("tex", texture(id, costume))
	if outline:
		var o := ShaderMaterial.new()
		o.shader = load("res://shaders/hero_outline.gdshader")
		o.set_shader_parameter("tex", texture(id, costume))
		m.next_pass = o
	_mats[key] = weakref(m)
	return m
