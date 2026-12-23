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
	# الحلبات التجريبية القديمة (0-3) بقيت في المستودع للأدوات والاختبارات، وملفاتها مستبعدة من APK
	Toon.premium_enabled = false
	Toon.use_normal_maps = Settings.quality == Settings.Quality.HIGH
	TrackData.layout = TrackSelect.layout_of(Settings.track)
	RaceLogic.level = Settings.difficulty
	var r := Race.new()
	r.track_id = Settings.track
	if not Settings.tutorial_done:      # أول مرة: سباق تدريبي قصير في وادي الشلالات
		TrackData.layout = 4
		r.track_id = "waterfalls"
		r.tutorial = true
		RaceLogic.level = 0
	r.tutorial_skipped.connect(func(): _start_race())
	r.short_intro = again
	r.exit_to_menu.connect(_show_menu)
	r.restart_requested.connect(func(): _start_race(true))
	add_child(r)
	current = r
