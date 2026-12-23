extends SceneTree
## godot --headless -s tools/bake_terrain.gd   (بعد أي تغيير في مسار الوادي)
func _init():
	for l in ([4, 5, 6, 8, 9] if OS.get_cmdline_user_args().is_empty() else [int(OS.get_cmdline_user_args()[0])]):
		TrackData.layout = l
		var im := ValleyTerrain.bake()
		print("terrain ", l, " ", im.get_size(), " err=", ResourceSaver.save(im, ValleyTerrain.path(), ResourceSaver.FLAG_COMPRESS))
	quit()
