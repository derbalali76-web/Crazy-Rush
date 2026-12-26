extends SceneTree
## يحوّل /tmp/chars/*.bin إلى شبكات .res مضغوطة مع مستويات تفصيل. godot --headless -s tools/pack_chars.gd -- fox_0 bombo_0
const Q := 1.0 / 4096.0      # تقريب يجعل الملف ينضغط إلى نصفه تقريبًا دون فرق مرئي


func _init() -> void:
	var names := OS.get_cmdline_user_args()
	if names.is_empty():
		for f in DirAccess.get_files_at("/tmp/chars"):
			if f.ends_with(".bin"):
				names.append(f.get_basename())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/characters/mesh"))
	# ترتيب عظام المولّد -> ترتيب ربط الجلد في rig.glb
	var order: PackedStringArray = FileAccess.get_file_as_string("/tmp/chars/bones.txt").strip_edges().split(",")
	var rig: Node = (load("res://assets/characters/rig.glb") as PackedScene).instantiate()
	var remap := PackedInt32Array(); remap.resize(order.size())
	for c in rig.find_children("*", "MeshInstance3D", true, false):
		var sk: Skin = c.skin
		var skel: Skeleton3D = c.get_node(c.skeleton)
		for i in range(sk.get_bind_count()):
			var bn := String(sk.get_bind_name(i))
			if bn == "":
				bn = skel.get_bone_name(sk.get_bind_bone(i))
			var k := order.find(bn.replace("_", "."))
			if k < 0:
				k = order.find(bn)
			if k < 0:
				print("PACK missing ", bn)
			else:
				remap[k] = i
	for n in names:
		var b := FileAccess.get_file_as_bytes("/tmp/chars/%s.bin" % n)
		var nv := b.decode_s32(0)
		var ni := b.decode_s32(4)
		var at := [8]
		var cut := func(k: int) -> PackedByteArray:
			var r := b.slice(at[0], at[0] + k)
			at[0] += k
			return r
		var pos := _v3((cut.call(nv * 12) as PackedByteArray).to_float32_array())
		var nor := _v3((cut.call(nv * 12) as PackedByteArray).to_float32_array())
		var u := (cut.call(nv * 8) as PackedByteArray).to_float32_array()
		var uv := PackedVector2Array(); uv.resize(nv)
		for i in range(nv): uv[i] = Vector2(snappedf(u[i * 2], Q), snappedf(u[i * 2 + 1], Q))
		var bi := (cut.call(nv * 16) as PackedByteArray).to_int32_array()
		for i in range(bi.size()): bi[i] = remap[bi[i]]
		var bw := (cut.call(nv * 16) as PackedByteArray).to_float32_array()
		for i in range(0, bw.size(), 4):      # الأوزان مجموعها واحد دائمًا، وإلا تشقق السطح
			var s := 0.0
			for q in range(1, 4):
				bw[i + q] = snappedf(bw[i + q], 1.0 / 32.0)
				s += bw[i + q]
			bw[i] = 1.0 - s
		var idx := (cut.call(ni * 4) as PackedByteArray).to_int32_array()
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pos; a[Mesh.ARRAY_NORMAL] = nor; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = idx
		if not n.begins_with("prop_"):
			a[Mesh.ARRAY_BONES] = bi; a[Mesh.ARRAY_WEIGHTS] = bw
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", 0)
		im.generate_lods(60.0, 25.0, [])
		var m := im.get_mesh()
		var p := "res://assets/characters/mesh/%s.res" % n
		ResourceSaver.save(m, p, ResourceSaver.FLAG_COMPRESS)
		print("PACK ", n, " v=", nv, " t=", ni / 3, " lods=", im.get_surface_lod_count(0), " ", FileAccess.get_file_as_bytes(p).size() / 1024, " KB")
	quit()


func _v3(f: PackedFloat32Array) -> PackedVector3Array:
	var r := PackedVector3Array(); r.resize(f.size() / 3)
	for i in range(r.size()): r[i] = Vector3(snappedf(f[i * 3], Q), snappedf(f[i * 3 + 1], Q), snappedf(f[i * 3 + 2], Q))
	return r
