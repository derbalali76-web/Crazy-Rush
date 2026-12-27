extends Node3D
## يرسم أيقونات الأدوات من مجسماتها. xvfb-run godot --path . res://tools/item_icons.tscn
const V := {"mush": [2.5, 0.35], "twister": [2.7, 0.25], "melon": [1.9, 0.35], "tyre": [2.0, 0.2], "gum": [2.7, 0.9], "snowball": [2.3, 0.3], "ice": [2.8, 1.0], "lava": [2.3, 0.3], "ash": [2.0, 0.1]}
const YAW := {"tyre": 0.7, "melon": -0.5}
const UP := {"mush": 0.5, "twister": 1.05}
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
		c.position = Vector3(0, V[k][1] * 20.0, 20.0)
		c.position.y += UP.get(k, 0.0)
		c.look_at(Vector3(0, UP.get(k, 0.0), 0), Vector3.UP)
		var mo := ItemFx.model(ItemFx.MODEL[k][0], 1.0, ItemFx.MODEL[k][2])
		mo.rotation.y = YAW.get(k, 0.0)
		root.add_child(mo)
		for f in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		im.save_webp("res://assets/ui/items/%s.webp" % k, true, 0.9)
		vp.queue_free()
	get_tree().quit()
