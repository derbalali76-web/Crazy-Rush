class_name Lite
extends RefCounted
## نسخة خفيفة من شيدرات الأرض والعناصر: قراءات نسيج أقل لكل بكسل (‎#ifdef LITE داخل الشيدر). قورنت بالكاملة على 2700×1224 فلم يظهر فرق، فصارت لكل الجودات.
## المنخفضة تترك أيضًا الترشيح المتباين (anisotropic).
## الخامة نفسها تبقى، ويتبدّل شيدرها حين تتبدّل الجودة.

static var on := false
static var _shaders := {}
static var _mats := []            # [WeakRef, path]


static func use(m: ShaderMaterial, path: String) -> void:
	_mats.append([weakref(m), path])
	m.shader = _pick(path)


static func _pick(path: String) -> Shader:
	var key := path + ("|low" if on else "")
	if not _shaders.has(key):
		var s := Shader.new()
		var code: String = (load(path) as Shader).code
		var at := code.find("shader_type spatial;") + 20
		code = code.left(at) + "\n#define LITE\n" + code.substr(at)
		s.code = code.replace("filter_linear_mipmap_anisotropic", "filter_linear_mipmap") if on else code
		_shaders[key] = s
	return _shaders[key]


## قبل بناء كل سباق.
static func refresh(low: bool) -> void:
	if low == on:
		return
	on = low
	for e in _mats:
		var m: ShaderMaterial = e[0].get_ref()
		if m:
			m.shader = _pick(e[1])
