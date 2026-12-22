class_name FxShapes
extends RefCounted
## أشكال ومواد بسيطة للمؤثرات (بلا اعتماد على الإعدادات أو الواجهة).


static func mat(c: Color, on_top := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	m.no_depth_test = on_top
	return m


static func star_mesh(points: int, inner: float) -> ArrayMesh:
	var v := PackedVector3Array()
	for i in range(points * 2):
		for k in [i, i + 1]:
			var a := PI * float(k) / points + PI * 0.5
			var r := 1.0 if k % 2 == 0 else inner
			v.append(Vector3(cos(a) * r, sin(a) * r, 0))
		v.append(Vector3.ZERO)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
