extends SceneTree
## يعيد حفظ مجسمات الشخصيات بأرقام مقرّبة تنضغط أكثر ومستويات تفصيل. godot --headless -s tools/slim_chars.gd -- OUT_DIR [أسماء]
const P := 1.0 / 2048.0      # نصف مليمتر


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var names := args.slice(1)
	if names.is_empty():
		for f in DirAccess.get_files_at("res://assets/characters/mesh"):
			if f.ends_with(".res"):
				names.append(f.get_basename())
	for n in names:
		var src: ArrayMesh = load("res://assets/characters/mesh/%s.res" % n)
		var a := src.surface_get_arrays(0)
		var im := ImporterMesh.new()
		var im2 := a.duplicate()
		for i in range(im2.size()):
			if i in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2]:
				im2[i] = null
		var ps: PackedVector3Array = im2[Mesh.ARRAY_VERTEX]
		for i in range(ps.size()):
			ps[i] = ps[i].snappedf(P)
		im2[Mesh.ARRAY_VERTEX] = ps
		var ns: PackedVector3Array = im2[Mesh.ARRAY_NORMAL]
		for i in range(ns.size()):
			ns[i] = ns[i].snappedf(1.0 / 64.0).normalized()
		im2[Mesh.ARRAY_NORMAL] = ns
		var us: PackedVector2Array = im2[Mesh.ARRAY_TEX_UV]
		for i in range(us.size()):
			us[i] = us[i].snappedf(1.0 / 2048.0)
		im2[Mesh.ARRAY_TEX_UV] = us
		if im2[Mesh.ARRAY_WEIGHTS] != null:
			var ws: PackedFloat32Array = im2[Mesh.ARRAY_WEIGHTS]
			for i in range(0, ws.size(), 4):
				var s := 0.0
				for q in range(1, 4):
					ws[i + q] = snappedf(ws[i + q], 1.0 / 16.0)
					s += ws[i + q]
				ws[i] = 1.0 - s
			im2[Mesh.ARRAY_WEIGHTS] = ws
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, im2, [], {}, null, "", 0)
		im.generate_lods(60.0, 25.0, [])
		if im.get_surface_lod_count(0) > 0 and not n.begins_with("prop_"):      # الأساس = أول تبسيط (فرق سنتيمتر): نصف الرؤوس التي يحرّكها الهاتف
			im2 = _compact(im2, im.get_surface_lod_indices(0, 0))
			im = ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, im2, [], {}, null, "", 0)
			im.generate_lods(60.0, 25.0, [])
		var m := im.get_mesh()
		var p := "%s/%s.res" % [out, n]
		ResourceSaver.save(m, p, ResourceSaver.FLAG_COMPRESS)
		print("SLIM %s v %d -> %d t %d %d KB" % [n, a[0].size(), im2[0].size(), im2[Mesh.ARRAY_INDEX].size() / 3, FileAccess.get_file_as_bytes(p).size() / 1024])
	quit()


func _compact(a: Array, idx: PackedInt32Array) -> Array:
	var map := {}
	var order := PackedInt32Array()
	var ni := PackedInt32Array(); ni.resize(idx.size())
	for i in range(idx.size()):
		var v := idx[i]
		if not map.has(v):
			map[v] = order.size()
			order.append(v)
		ni[i] = map[v]
	var out := []; out.resize(Mesh.ARRAY_MAX)
	for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if a[ch] == null:
			continue
		var src = a[ch]
		var w: int = src.size() / (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var dst = src.duplicate()
		dst.resize(order.size() * w)
		for i in range(order.size()):
			for q in range(w):
				dst[i * w + q] = src[order[i] * w + q]
		out[ch] = dst
	out[Mesh.ARRAY_INDEX] = ni
	return out
