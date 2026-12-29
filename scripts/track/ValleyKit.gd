class_name ValleyKit
extends RefCounted
## تحميل عناصر الوادي المجسمة (assets/valley/*.glb) ومادتها المشتركة وتوزيعها عبر MultiMesh.

const D := "res://assets/valley/"
static var _mesh := {}
static var _mats := {}


static func mesh(n: String) -> Mesh:
	if not _mesh.has(n):
		var root := (load(("res://assets/snow/" if n.begins_with("s_") else "res://assets/volcano/" if n.begins_with("v_") else "res://assets/city/" if n.begins_with("c_") else "res://assets/desert/" if n.begins_with("d_") else "res://assets/forest/" if n.begins_with("f_") else D) + n + ".glb") as PackedScene).instantiate()
		_mesh[n] = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		root.free()
	return _mesh[n]


## صخرة متدحرجة مستديرة: كرة ملساء الظل بنتوءات خفيفة وشقوق وطحلب، فلا تبدو مكعبًا يطفو. تُبنى مرة واحدة.
static func boulder(rad: float, base: Color, moss: Color, glow := Color(0, 0, 0, 0)) -> Mesh:
	var key := "boulder%.2f%s" % [rad, base.to_html()]
	if _mesh.has(key):
		return _mesh[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 12
	var cols := 18
	for i in range(rows + 1):
		for j in range(cols + 1):
			var a := PI * i / rows
			var b := TAU * (j % cols) / cols
			var v := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
			var h := _lump(v * 1.4)
			var crack := smoothstep(0.10, 0.0, absf(_lump(v * 1.1 + Vector3(9, 4, 2))))
			var c := base.lightened(clampf(h * 0.5, 0.0, 0.25)).darkened(clampf(-h * 0.5, 0.0, 0.2))
			c = c.lerp(moss, smoothstep(0.16, 0.30, _lump(v * 1.2 + Vector3(3, 8, 5))) * 0.85).darkened(crack * 0.42).lerp(glow, crack * glow.a)
			c.a = 1.0
			st.set_color(c)
			st.set_smooth_group(0)
			st.add_vertex(v * rad * (1.0 + h * 0.10 - crack * 0.05))
	for i in range(rows):
		for j in range(cols):
			var p := i * (cols + 1) + j
			for q in [p, p + 1, p + cols + 1, p + 1, p + cols + 2, p + cols + 1]:
				st.add_index(q)
	st.generate_normals()
	_mesh[key] = st.commit()
	return _mesh[key]


## تموج ناعم بين ‎-0.6 و0.6 (محرك النسخة المخففة بلا FastNoiseLite).
static func _lump(p: Vector3) -> float:
	var q := p * 2.6
	return (sin(q.x * 1.7 + 1.3 * sin(q.y * 1.1 + 0.7)) + sin(q.y * 1.9 + 1.2 * sin(q.z * 1.3 + 2.1)) + sin(q.z * 1.6 + 1.4 * sin(q.x * 1.2 + 4.0))) * 0.2


## ظل ناعم على الأرض تحت ما يتدحرج: يلصقه بالطريق حين تُغلق الظلال الحقيقية.
static func ground_shadow(parent: Node3D, rad: float) -> void:
	if _shade == null:
		_shade = StandardMaterial3D.new()
		_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.42), Color(0, 0, 0, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 64
		gt.height = 64
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		_shade.albedo_texture = gt
	var q := PlaneMesh.new()
	q.size = Vector2(rad, rad) * 2.6
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _shade
	mi.position.y = 0.05
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static var _shade: StandardMaterial3D


## قطعة من حاجز يُنزلق تحته: القوائم التي تقع وسط الطريق تُقصّ فتبقى معلقة، فلا يمر المتسابق المنزلق عبر عمود.
static func beam(n: String, left: bool, right: bool) -> Mesh:
	if left and right:
		return mesh(n)
	var key := "%s#%d%d" % [n, int(left), int(right)]
	if not _mesh.has(key):
		var src := mesh(n)
		var out := ArrayMesh.new()
		for q in range(src.get_surface_count()):
			var a := src.surface_get_arrays(q)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in range(vs.size()):
				if vs[i].y < 1.08 and (vs[i].x < -1.1 and not left or vs[i].x > 1.1 and not right):
					vs[i].y = 1.08 + 0.02 * vs[i].y
			a[Mesh.ARRAY_VERTEX] = vs
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_mesh[key] = out
	return _mesh[key]


static func noise_tex() -> Texture2D:
	return load("res://assets/valley/grain.png")


static func mat(kind := "") -> ShaderMaterial:
	if kind.ends_with("|near"):      # حاجز ينزلق المتسابق تحته: يشف لحظة أن يصير بينه وبين الكاميرا فلا يغطي الشاشة
		if not _mats.has(kind):
			var nm: ShaderMaterial = mat(kind.trim_suffix("|near")).duplicate()
			nm.set_shader_parameter("fade0", 4.0)
			nm.set_shader_parameter("fade_w", 1.4)
			_mats[kind] = nm
		return _mats[kind]
	if kind == "sky_cloud" and not _mats.has(kind):
		var cm := ShaderMaterial.new()
		cm.shader = load("res://shaders/cloud.gdshader")
		_mats[kind] = cm
	if kind.begins_with("city") and not _mats.has(kind):
		var ym := ShaderMaterial.new()
		ym.shader = load("res://shaders/city.gdshader")
		ym.set_shader_parameter("noise_tex", noise_tex())
		ym.set_shader_parameter("emit", 0.10 if kind == "city" else 0.0)
		ym.set_shader_parameter("fade0", 2.9 if kind == "city" else 1.5)      # ما يمر بين الكاميرا والمتسابق يشف
		_mats[kind] = ym
	if kind.begins_with("volc") and not _mats.has(kind):
		var vm := ShaderMaterial.new()
		vm.shader = load("res://shaders/volc.gdshader")
		vm.set_shader_parameter("noise_tex", noise_tex())
		vm.set_shader_parameter("emit", {"volc_far": 0.10, "volc_sign": 0.12, "volc_cave": 0.22}.get(kind, 0.0))
		vm.set_shader_parameter("under", {"volc_far": 0.0, "volc_sign": 0.0, "volc_wood": 0.2}.get(kind, 0.35))
		if kind == "volc_far":      # أبعد من الضباب: يحتفظ بألوانه
			var fs := Shader.new()
			fs.code = (vm.shader as Shader).code.replace("cull_back,", "cull_back, fog_disabled,")
			vm.shader = fs
			vm.set_shader_parameter("tint", Color(0.92, 0.66, 0.92))
		if kind == "volc_cave":
			vm.set_shader_parameter("hot_k", 0.30)
		if kind == "volc_stone":
			vm.set_shader_parameter("tint", Color(1.05, 0.98, 1.45))
		if kind == "volc_wood":
			vm.set_shader_parameter("tint", Color(0.80, 0.62, 0.62))
		_mats[kind] = vm
	if kind.begins_with("snow") and not _mats.has(kind):
		var sm := ShaderMaterial.new()
		Lite.use(sm, "res://shaders/snow.gdshader")
		sm.set_shader_parameter("noise_tex", noise_tex())
		sm.set_shader_parameter("emit", {"snow_glow": 0.50, "snow_ice": 0.22, "snow_flag": 0.55, "snow_far": 0.16}.get(kind, 0.0))
		_mats[kind] = sm
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		Lite.use(m, "res://shaders/valley.gdshader")
		m.set_shader_parameter("noise_tex", noise_tex())
		match kind:
			"far":
				m.set_shader_parameter("grain_scale", 0.03)
				m.set_shader_parameter("grain", 0.22)
			"cloud":
				m.set_shader_parameter("grain", 0.0)
				m.set_shader_parameter("emit", 0.35)
			"lamp":
				m.set_shader_parameter("emit", 1.6)
			"pad":
				m.set_shader_parameter("grain", 0.0)
				m.set_shader_parameter("emit", 0.55)
			"forest", "forest_rock", "forest_leaf", "forest_in", "forest_house", "forest_lamp", "forest_flower", "forest_cap", "forest_glow", "forest_boat":
				m.set_shader_parameter("grain", 0.22 if kind in ["forest", "forest_rock", "forest_in"] else 0.08)
				m.set_shader_parameter("emit", {"forest_in": 0.34, "forest_house": 0.42, "forest_lamp": 0.45, "forest_flower": 0.34, "forest_cap": 0.40, "forest_glow": 0.34, "forest_leaf": 0.10, "forest_boat": 0.18}.get(kind, 0.08))
				m.set_shader_parameter("tint", {"forest_leaf": Color(0.72, 0.98, 0.92), "forest_rock": Color(0.70, 0.88, 1.02)}.get(kind, Color.WHITE))
			"sand":
				m.set_shader_parameter("grain", 0.24)
				m.set_shader_parameter("emit", 0.06)
			"sand_rock":
				m.set_shader_parameter("grain", 0.26)
				m.set_shader_parameter("tint", Color(1.32, 0.86, 0.50))
			"sand_in":
				m.set_shader_parameter("grain", 0.24)
				m.set_shader_parameter("emit", 0.30)
			"sand_leaf":
				m.set_shader_parameter("grain", 0.10)
				m.set_shader_parameter("emit", 0.08)
			"sand_far":
				m.set_shader_parameter("grain", 0.10)
				m.set_shader_parameter("grain_scale", 0.03)
				m.set_shader_parameter("emit", 0.12)
			"clean":
				m.set_shader_parameter("grain", 0.08)
			"cave":
				m.set_shader_parameter("grain", 0.36)
				m.set_shader_parameter("tint", Color(0.80, 0.76, 0.72))
		_mats[kind] = m
	return _mats[kind]


## رايات وأعلام ترفرف: 1 معلقة من أعلى، 2 مثبّتة من جانبها.
const CLOTH := {"banner": 1.0, "v_banner": 1.0, "d_banner": 1.0, "s_banner": 1.0, "s_flag_r": 2.0, "s_flag_b": 2.0}


static func cloth_mat(kind: String, mode: float) -> ShaderMaterial:
	var key := "%s#cloth%d" % [kind, int(mode)]
	if not _mats.has(key):
		var m: ShaderMaterial = mat(kind).duplicate()
		m.set_shader_parameter("cloth", mode)
		_mats[key] = m
	return _mats[key]


## القماش في الملف مثلثات كبيرة لا تنثني: تُقسم حتى تصير الموجة ناعمة.
static func cloth_mesh(n: String) -> Mesh:
	var key := n + "#cloth"
	if _mesh.has(key):
		return _mesh[key]
	var src := mesh(n)
	if src == null or src.get_surface_count() == 0 or src.surface_get_arrays(0).is_empty():
		return src
	var a := src.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	if CLOTH[n] < 1.5:
		ix = _emblem(v, nr, c, ix, Color("ffffff") if n == "s_banner" else Color("ffb019"))
	var out := PackedInt32Array()
	var todo: Array = []
	for i in range(0, ix.size(), 3):
		if c[ix[i]].a < 0.97 and c[ix[i + 1]].a < 0.97 and c[ix[i + 2]].a < 0.97:
			todo.append([ix[i], ix[i + 1], ix[i + 2], 0])
		else:
			out.append_array([ix[i], ix[i + 1], ix[i + 2]])
	while not todo.is_empty():
		var t: Array = todo.pop_back()
		var k := 0
		var best := 0.0
		for e in range(3):
			var l := v[t[e]].distance_to(v[t[(e + 1) % 3]])
			if l > best:
				best = l
				k = e
		if best < 0.32 or t[3] >= 14:
			out.append_array([t[0], t[1], t[2]])
			continue
		var p: int = t[k]
		var q: int = t[(k + 1) % 3]
		var r: int = t[(k + 2) % 3]
		v.append((v[p] + v[q]) * 0.5)
		nr.append((nr[p] + nr[q]).normalized())
		c.append(c[p].lerp(c[q], 0.5))
		var m := v.size() - 1
		todo.append([p, m, r, t[3] + 1])
		todo.append([m, q, r, t[3] + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = out
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.custom_aabb = am.get_aabb().grow(0.45)
	_mesh[key] = am
	return am


## الرسم على الراية كان مقلوب الوجه في الوادي والثلج والصحراء فلا يُرى: نعيد بناءه على الوجهين، بعيدا قليلا عن القماش حتى لا يغوص عند الانثناء.
static func _emblem(v: PackedVector3Array, nr: PackedVector3Array, c: PackedColorArray, ix: PackedInt32Array, col: Color) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in range(0, ix.size(), 3):
		var t := [ix[i], ix[i + 1], ix[i + 2]]
		var lo := Vector3(9, 9, 9)
		var hi := -lo
		for k in t:
			lo = lo.min(v[k])
			hi = hi.max(v[k])
		if lo.x < 0.13 or hi.x > 1.9 or hi.y > 5.35 or lo.y < 2.0:
			out.append_array(t)      # السارية وعارضتها
			continue
		if hi.y - lo.y > 1.6 or lo.y < 3.2:      # القماش نفسه: مستوٍ، والموجة من المظلل
			for k in t:
				v[k].z = 0.0 if nr[k].z > 0.0 else -0.04
				c[k].a = 0.9
			out.append_array(t)
			continue
		var z := (lo.z + hi.z) * 0.5
		if z < 0.0:
			continue
		var over := z > 0.042 and c[t[0]].g < c[t[0]].r * 0.3      # طبقة حمراء فوق الشعلة
		var flip := (v[t[2]] - v[t[0]]).cross(v[t[1]] - v[t[0]]).z < 0.0
		for side in [1.0, -1.0]:
			var w := []
			for k in t:
				w.append(v.size())
				v.append(Vector3(v[k].x, v[k].y, -0.02 + side * (0.075 if over else 0.05)))
				nr.append(Vector3(0, 0, side))
				c.append(Color(c[k] if over else col, 0.9))
			out.append_array([w[0], w[2], w[1]] if flip == (side > 0.0) else w)
	return out


static func node(n: String, xf: Transform3D, parent: Node3D, kind := "", shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = null if Clear.cut(n, xf.origin) else cloth_mesh(n) if CLOTH.has(n) else mesh(n)
	mi.material_override = mat(kind) if not CLOTH.has(n) else cloth_mat(kind, CLOTH[n])
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func many(n: String, xfs: Array, parent: Node3D, kind := "", shadow := true, vis := 0.0, cols: Array = [], from := 0.0) -> void:
	if cols.is_empty():
		xfs = Clear.keep(n, xfs)
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = cloth_mesh(n) if CLOTH.has(n) else mesh(n)
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
		if mm.use_colors:
			mm.set_instance_color(i, cols[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat(kind) if not CLOTH.has(n) else cloth_mat(kind, CLOTH[n])
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if from > 0.0:
		inst.visibility_range_begin = from
	if vis > 0.0:
		inst.visibility_range_end = vis
		inst.visibility_range_end_margin = 0.0
	if n == "plank":      # أرض يركض عليها: تستقبل الظلال
		inst.set_meta("deck", true)
	inst.set_meta("still", true)      # لا تتحرك نسخها: Fade يفصل منها ما يقترب من الكاميرا
	parent.add_child(inst)
