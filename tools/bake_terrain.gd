extends SceneTree
## godot --headless -s tools/bake_terrain.gd   (بعد أي تغيير في مسار الوادي)
func _init():
	TrackData.layout = 4
	var im := ValleyTerrain.bake()
	print("terrain ", im.get_size(), " err=", ResourceSaver.save(im, ValleyTerrain.PATH, ResourceSaver.FLAG_COMPRESS))
	quit()
