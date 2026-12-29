class_name Prewarm
extends RefCounted
## يرسم كل خامة في السباق مرة خلف شاشة التحميل بمجسم مجهري أمام الكاميرا: الشيدر يُجمَّع هنا لا في منتصف السباق (تجمّد الهواتف الضعيفة).

static func build(root: Node, cam: Camera3D) -> Node3D:
	var mats: Array = []      # نسخ الشفافية القريبة من الكاميرا (Fade)
	var best := {}      # مفتاح الخامة -> [مجسم، سطح، خامة، متعدد]
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var multi := false
		if n is MeshInstance3D:
			mesh = n.mesh
			if n.skeleton != NodePath() and n.skin != null:
				continue
		elif n is MultiMeshInstance3D and n.multimesh:
			mesh = n.multimesh.mesh
			multi = true
		elif n is CPUParticles3D:
			mesh = n.mesh
			multi = true
		if mesh == null:
			continue
		if Fade.ground(n.material_override):
			mats.append([Fade.variant(n.material_override, false, true), mesh, multi, n])
		if n.has_meta("fade"):
			mats.append([n.get_meta("fade"), mesh, multi, n])
		for k in range(mesh.get_surface_count()):
			var m: Material = n.material_override
			if m == null and n is MeshInstance3D:
				m = n.get_surface_override_material(k)
			if m == null:
				m = mesh.surface_get_material(k)
			if m == null:
				continue
			var src: Object = (m as ShaderMaterial).shader if m is ShaderMaterial else m      # خامات الشيدر الواحد تكفيها واحدة
			if src == null:
				continue
			var key := "%d%s" % [src.get_instance_id(), "m" if multi else ""]
			var size: int = (mesh as ArrayMesh).surface_get_array_len(k) if mesh is ArrayMesh else 100
			if not best.has(key) or size < int(best[key][4]):
				best[key] = [mesh, m, multi, n, size]
	for e in mats:
		var fk := "%d%s" % [(e[0] as ShaderMaterial).shader.get_instance_id(), "m" if e[2] else ""]
		if not best.has(fk):
			best[fk] = [e[1], e[0], e[2], e[3], 0]
	var holder := Node3D.new()
	cam.add_child(holder)
	holder.position = Vector3(0, 0, -4.0)
	var i := 0
	for key in best:
		var e: Array = best[key]
		var g: GeometryInstance3D
		if e[2]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			if e[3] is MultiMeshInstance3D:
				mm.use_colors = e[3].multimesh.use_colors
				mm.use_custom_data = e[3].multimesh.use_custom_data
			else:
				mm.use_colors = true
				mm.use_custom_data = true
			mm.mesh = e[0]
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D())
			g = MultiMeshInstance3D.new()
			g.multimesh = mm
		else:
			g = MeshInstance3D.new()
			g.mesh = e[0]
		g.material_override = e[1]
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.ignore_occlusion_culling = true
		g.extra_cull_margin = 100.0
		g.scale = Vector3.ONE * 0.0005
		g.position = Vector3((i % 12) * 0.05 - 0.3, (i / 12) * 0.05 - 0.2, 0)
		holder.add_child(g)
		i += 1
	return holder
