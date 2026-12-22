extends Node
## نقطة الدخول: قائمة رئيسية بسيطة ثم السباق.

var current: Node = null


func _ready() -> void:
	_show_menu()


func _clear() -> void:
	if current:
		current.queue_free()
		current = null


func _show_menu() -> void:
	_clear()
	var m := Menu.new()
	m.play_pressed.connect(func(): _start_race())
	add_child(m)
	Snd.duck(false)
	Snd.music("menu", 0.8)
	current = m


func _start_race(again := false) -> void:
	_clear()
	Snd.duck(false)
	Snd.stop_music(0.6)
	await get_tree().process_frame
	# الحلبة التجريبية (بريميوم) اختيارية من الإعدادات؛ الافتراضي هو الحلبة المستقرة بلا تغيير.
	Toon.premium_enabled = Settings.premium_track
	if NatureKit.enabled != Settings.nature3d:
		NatureKit.enabled = Settings.nature3d
		WaterfallArt._mat.clear()
	Toon.use_normal_maps = Settings.quality == Settings.Quality.HIGH
	TrackData.layout = 3 if Settings.waterfall_track else (2 if Settings.branch_track else (1 if Settings.premium_track else 0))
	var r := Race.new()
	r.short_intro = again
	r.exit_to_menu.connect(_show_menu)
	r.restart_requested.connect(func(): _start_race(true))
	add_child(r)
	current = r
