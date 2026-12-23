extends Node3D
## يرسم أيقونات الأدوات من مجسماتها. xvfb-run godot --path . res://tools/item_icons.tscn
const V := {"coconut": [2.0, 0.4], "bees": [1.5, 0.6], "balloon": [2.1, 0.2], "slime": [2.7, 0.9], "chili": [2.0, 0.15], "bubble": [2.2, 0.3], "cloud": [2.8, 0.0]}
const MESH := {"coconut": "coconut", "bees": "bee", "balloon": "wballoon", "slime": "slime", "chili": "chili", "cloud": "stormcloud"}
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/ui/items")
	for k in V:
		var vp := SubViewport.new()
		vp.size = Vector2i(384, 384)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var root := Node3D.new()
		vp.add_child(root)
		var e := WorldEnvironment.new()
		e.environment = Environment.new()
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.environment.ambient_light_color = Color("c8d8ff")
		e.environment.ambient_light_energy = 0.75
		vp.add_child(e)
		var l := DirectionalLight3D.new()
		l.rotation_degrees = Vector3(-45, 35, 0)
		l.light_energy = 1.3
		vp.add_child(l)
		var c := Camera3D.new()
		c.projection = Camera3D.PROJECTION_ORTHOGONAL
		c.size = V[k][0]
		vp.add_child(c)
		c.position = Vector3(0, V[k][1] * 4.0, 4.0)
		c.look_at(Vector3(0, -0.35 if k == "cloud" else 0.0, 0), Vector3.UP)
		if k == "bubble":
			var s := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.9
			sm.height = 1.8
			s.mesh = sm
			s.material_override = ItemFx.bubble_mat()
			vp.add_child(s)
		else:
			for q in ([[Vector3(-0.32, 0.36, 0), 0.75], [Vector3(0.34, 0.12, 0.3), 0.85], [Vector3(-0.1, -0.26, 0.5), 0.7]] if k == "bees" else [[Vector3.ZERO, 1.0]]):
				ValleyKit.node(MESH[k], Transform3D(Basis(Vector3.UP, (PI + 0.6) if k == "bees" else 0.0).scaled(Vector3.ONE * float(q[1])), q[0]), root, "clean", false)
		for f in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		im.save_webp("res://assets/ui/items/%s.webp" % k, true, 0.9)
		vp.queue_free()
	get_tree().quit()
