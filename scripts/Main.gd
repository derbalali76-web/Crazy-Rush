extends Node
## نقطة الدخول: قائمة رئيسية بسيطة ثم السباق.

var current: Node = null
var _greeted := false


func _ready() -> void:
	_show_menu()


func _clear() -> void:
	if current:
		current.queue_free()
		current = null


func _show_menu(open := "") -> void:
	_clear()
	Ranking.in_cup = false
	var m := Menu.new()
	m.play_pressed.connect(func(): _start_race())
	add_child(m)
	if open != "":
		m._open_screen(open)
	elif not _greeted and Settings.tutorial_done and Rewards.daily_ready():      # الهدية اليومية تُعرض مرة عند فتح اللعبة
		m.open_rewards()
	_greeted = true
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
	if Ranking.in_cup and Settings.tutorial_done:      # البطولة تحدد الحلبة والمستوى
		r.track_id = Ranking.cup_track(Ranking.active)
		r.cup = Ranking.active
		TrackData.layout = TrackSelect.layout_of(r.track_id)
		RaceLogic.level = int(Ranking.CUPS[Ranking.active]["level"])
	if not Settings.tutorial_done:      # أول مرة: سباق تدريبي قصير في وادي الشلالات
		TrackData.layout = 4
		r.track_id = "waterfalls"
		r.tutorial = true
		Ranking.in_cup = false
		RaceLogic.level = 0
	r.tutorial_skipped.connect(func(): _start_race())
	r.short_intro = again
	r.exit_to_menu.connect(func(): _show_menu())
	r.next_requested.connect(_next_race)
	r.restart_requested.connect(func(): _start_race(true))
	add_child(r)
	current = r


## زر «التالي»: السباق القادم في البطولة، أو نتيجتها إن انتهت، وإلا فالحلبة التالية.
func _next_race() -> void:
	if Ranking.in_cup:
		if Ranking.cup_done(Ranking.active):
			_show_menu("tour")
		else:
			_start_race()
		return
	Settings.track = TrackSelect.next_of(Settings.track)
	Settings.save_settings()
	_start_race()
