extends Node
## نقطة الدخول: قائمة رئيسية بسيطة ثم السباق.

var current: Node = null
var _greeted := false


func _ready() -> void:
	Net.race_starting.connect(_start_net_race)
	_invite.call_deferred()
	get_tree().root.size_changed.connect(_on_resize)
	Ads.closed.connect(func(_ok): _on_resize())
	Cloud.found.connect(func(sum: Dictionary):
		if current is Menu and (current as Menu)._settings == null:
			(current as Menu).open_save(sum))
	Cloud.paid.connect(func(n: int):      # جواهر وصلت متأخرة (أُغلقت اللعبة أثناء الشراء)
		Settings.paying = false
		if current is Menu and (current as Menu)._settings == null:
			RewardPopup.open(current as Control, [{"t": "gems", "n": n}], Loc.t("وصلت جواهرك!"), true)
			(current as Menu)._back())
	if Settings.paying:
		get_tree().create_timer(5.0).timeout.connect(Play.shop)
	_show_menu()


## القائمة تُبنى على مقاس الشاشة: إن تغيّر بعد بنائها (هاتف بطيء يدور عند الفتح، أو هاتف قابل للطي) تُبنى من جديد.
var _resizing := false


func _on_resize() -> void:
	if _resizing or Ads.busy or not (current is Menu):
		return
	_resizing = true
	await get_tree().create_timer(0.15).timeout
	while typing():      # لوحة المفاتيح تصغّر النافذة: إعادة البناء هنا كانت تغلق نافذة تغيير الاسم وتعيد اللاعب إلى الرئيسية
		await get_tree().create_timer(0.7).timeout
	_resizing = false
	if current is Menu and not Ads.busy and not Net.on() and (current as Menu).get_viewport_rect().size.distance_to((current as Menu).custom_minimum_size) > 4.0:
		_show_menu("menu")


func typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit or DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and DisplayServer.virtual_keyboard_get_height() > 0


## رابط دعوة فتح اللعبة: إلى غرفة الصديق مباشرة. أثناء سباق لا نقاطعه.
func _invite() -> void:
	if current is Race:
		return
	var c := Share.invite()
	if c != "" and not (Net.on() and Net.code == c):
		join_invite(c)


func join_invite(c: String) -> void:
	Net.leave()
	_show_menu("menu")
	(current as Menu).open_room(true, c)


## زر الرجوع في أندرويد: يغلق الشاشة المفتوحة أو يوقف السباق، ولا يخرج من اللعبة إلا من القائمة الرئيسية.
func go_back() -> void:
	if Ads.busy or typing() or not get_tree().get_nodes_in_group("legend_panel").is_empty():      # لوحة الأسطورية تغلق نفسها
		return
	if current is Race:
		var r: Race = current
		if r.replay != null and r.replay.playing:
			if not r.replay.filming:
				r.replay.stop()
			return
		var sp := r.find_children("*", "SettingsPanel", true, false)
		if not sp.is_empty():
			sp[0]._close()
		elif r.paused:
			r._on_resume()
		else:
			r._on_pause()
	elif current is Menu:
		var top: Control = (current as Menu)._settings
		if top == null and (current as Menu).close_sheet():
			return
		if top == null:
			get_tree().quit()
		elif top is LeaderScreen or top is AdventureScreen or top is SaveScreen:
			top.back()
		elif top is RoomScreen:
			if top._pick:
				top._close_pick()
			else:
				top._home()
		else:
			top._close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		go_back()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and is_inside_tree() and current != null:
		_invite.call_deferred()


func _clear() -> void:
	if current:
		current.queue_free()
		current = null


func _show_menu(open := "") -> void:
	Cloud.racing = false
	Engine.max_fps = Settings.fps(true)
	_clear()
	Ranking.in_cup = false
	var shut := Legends.check_selected()
	var m := Menu.new()
	m.play_pressed.connect(func(): _start_race())
	m.stage_race.connect(func(n: int): _start_stage(n))
	m.board_race.connect(func(t: String): _start_race(false, t))
	add_child(m)
	if open == "room":
		m.open_room()
	elif open == "leader":
		m.open_leader()
	elif open == "adventure":
		m.open_adventure()
	elif open != "" and open != "menu":
		m._open_screen(open)
	elif open == "" and not _greeted and Settings.tutorial_done and Rewards.daily_ready():      # الهدية اليومية تُعرض مرة عند فتح اللعبة
		m.open_rewards()
	elif open == "" and Play.bell_wants_ask():
		m.ask_bell()
	_greeted = true
	if shut != "":      # انتهى يومها: نعرضها ليرى خطوته التالية
		m._set_focus(Menu.ORDER.find(shut))
	Snd.duck(false)
	Snd.music("menu", 0.8)
	current = m
	_invite.call_deferred()      # رابط دعوة ضُغط أثناء سباق: الآن وقته


## board: سباق الصدارة على هذه الحلبة، بشروط واحدة للجميع (لفة، منافسون متوسطون، الإيقاع السريع، بلا ترقية).
func _start_race(again := false, board := "", stage := {}) -> void:
	Cloud.racing = true
	Net.leave()
	if board != "":
		Ranking.in_cup = false
		if not Settings.tutorial_done:
			board = ""
	Leader.racing = board
	Upgrades.on = board == ""
	Legends.check_selected()
	if not stage.is_empty() and not Settings.tutorial_done:
		stage = {}
	RaceLogic.RACERS = int(stage.racers) if not stage.is_empty() and (int(stage.racers) <= 4 or not Settings.slow) else RaceLogic.FULL if Settings.tutorial_done and not Settings.slow else 4      # أول سباق أهدأ، والهاتف الضعيف يكفيه أربعة
	_clear()
	if not Settings.control_set and not again:      # مرة واحدة: طريقة القيادة
		var cp := ControlPick.new()
		add_child(cp)
		current = cp
		cp.chosen.connect(func(): _start_race(false, board, stage))
		return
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
	if board != "":
		r.track_id = board
		r.board = true
		TrackData.layout = TrackSelect.layout_of(board)
		RaceLogic.level = 1
	if not stage.is_empty():
		r.track_id = stage.track
		r.stage = stage
		TrackData.layout = TrackSelect.layout_of(stage.track)
		RaceLogic.level = int(stage.level)
	RaceLogic.elim = bool(stage.elim) if not stage.is_empty() else Settings.elim and not r.tutorial and r.cup < 0 and board == ""
	TrackData.LAPS = 1 if not stage.is_empty() or r.tutorial or r.cup >= 0 or board != "" else RaceLogic.elim_laps(TrackData.layout, RaceLogic.RACERS) if RaceLogic.elim else Settings.laps
	r.tutorial_skipped.connect(func(): _start_race())
	r.short_intro = again or not stage.is_empty()
	r.exit_to_menu.connect(func(): _show_menu())
	r.next_requested.connect(func():
		if not stage.is_empty():
			_show_menu("adventure")
		elif board != "":
			LeaderScreen.track = "day" if Leader.daily else board
			_show_menu("leader")
		else:
			_next_race())
	r.restart_requested.connect(func():
		if board != "":
			await Leader.ticket(board)      # التذكرة القديمة تكفي غالبًا؛ وإلا تُطلب واحدة جديدة
		_start_race(true, board, stage))
	add_child(r)
	current = r


## مرحلة من المغامرة.
func _start_stage(n: int) -> void:
	Ranking.in_cup = false
	_start_race(false, "", Adventure.stage(n))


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


## سباق مع الأصدقاء: المضيف وزّع الإعداد نفسه على كل الهواتف (Net).
func _start_net_race(cfg: Dictionary) -> void:
	Cloud.racing = true
	_clear()
	Snd.duck(false)
	Snd.stop_music(0.6)
	Ranking.in_cup = false
	Toon.premium_enabled = false
	Toon.use_normal_maps = Settings.quality == Settings.Quality.HIGH
	RaceLogic.RACERS = clampi(cfg.slots.size(), 2, Net.MAX)
	Upgrades.on = false
	Leader.racing = ""
	RaceLogic.elim = bool(cfg.get("elim", false)) and RaceLogic.RACERS > 2
	RaceLogic.level = clampi(int(cfg.level), 0, 2)
	var r := Race.new()
	r.net = cfg
	r.track_id = TrackSelect.TRACKS[TrackSelect._index_of(str(cfg.track))].id
	TrackData.layout = TrackSelect.layout_of(r.track_id)
	TrackData.LAPS = RaceLogic.elim_laps(TrackData.layout, RaceLogic.RACERS) if RaceLogic.elim else clampi(int(cfg.get("laps", 1)), 1, 3)
	r.short_intro = true
	r.exit_to_menu.connect(func():
		Net.leave()
		_show_menu())
	r.room_requested.connect(func():
		Net.back_to_room()
		_show_menu("room"))
	add_child(r)
	current = r
