class_name LeaderScreen
extends ScreenBase
## الصدارة: العالم أو بلدي أو أصدقائي، لكل حلبة أو للمجموع، هذا الأسبوع. الانضمام اختياري (Leader).

signal race_pressed(track: String)

const NAVY := Color("0a1a5a")
const PNL := Rect2(575, 96, 1240, 600)
const LIST := Rect2(592, 262, 1206, 352)
const ROW_H := 58.0
const SCOPES := [["world", "العالم"], ["country", "بلدي"], ["friends", "أصدقائي"]]

static var scope := "world"
static var track := "all"

var _body: Control
var _d := {}
var _state := "wait"              # wait | ok | net | busy
var _seq := 0
var _over: Control
var _sending := false
var _prize_asked := false


func _init() -> void:
	bg_path = "res://assets/ui/c_r_week.webp"


func _build() -> void:
	topbar(Rect2(1326, 20, 62, 51), Rect2(1605, 20, 61, 52), Rect2(1700, 0, 126, 96), back)
	txt(Loc.t("الصدارة"), Rect2(660, 14, 320, 72), 46, Color.WHITE, Color("3a0a70"), 7)
	live_hero(Vector2(304, 655), 400)
	box(PNL, Color("10267e"), Color("4fa8ff"), 34, 6)
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_body)
	if Leader.joined():
		Leader.push()
		_load()
	else:
		_draw()


## زر الرجوع: يغلق نافذة البلد أو الملف أولًا.
func back() -> void:
	if _over:
		_over.queue_free()
		_over = null
	else:
		_close()


func _load() -> void:
	_seq += 1
	var my := _seq
	_state = "wait"
	_draw()
	var r: Dictionary = await Leader.top(track, scope)
	if not is_inside_tree() or my != _seq:
		return
	_state = str(r.e) if r.has("e") else "ok"
	if _state != "ok" and _state != "busy":
		_state = "net"
	if track == "day" and _state == "ok" and not r.has("dtrack"):      # خادم لم يُحدَّث بعد
		_state = "soon"
	_d = r
	_draw()
	if _state == "ok" and not _prize_asked:
		_prize_asked = true
		var p: Dictionary = await Leader.week_prize()
		if is_inside_tree() and not p.is_empty():
			var loot := [{"t": "coins", "n": p.coins}]
			if int(p.gems) > 0:
				loot.append({"t": "gems", "n": p.gems})
			RewardPopup.open(self, loot, Loc.t("الأسبوع الماضي: المركز %d من %d") % [p.rank, p.total], true)


func _draw() -> void:
	for c in _body.get_children():
		c.queue_free()
	_host = _body
	if not Leader.joined():
		_draw_join()
	else:
		_draw_board()
	_host = _root


func _green(r: Rect2, text: String, cb: Callable, size := 34, on := true) -> void:
	box(r, Color("27c43a") if on else Color("3a4378"), Color("b6ff8a") if on else Color("6a74a8"), int(r.size.y * 0.45), 4)
	txt(text, r.grow_individual(-10, 0, -10, 0), size, Color.WHITE if on else Color("aab4dc"), Color("0e5a1c") if on else Color("1b2350"), 6)
	if on:
		hit(r, cb)


func _pic(tex: Texture2D, r: Rect2, host: Control = null) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(host if host else _host).add_child(t)
	return t


# ------------------------------------------------------------------ الانضمام
func _draw_join() -> void:
	txt(Loc.t("نافس لاعبين من كل العالم"), Rect2(610, 112, 1170, 70), 48, Color("ffe45a"), Color("4a1a00"), 8)
	txt(Loc.t("أفضل زمن لك في كل حلبة، وترتيب جديد كل أسبوع بجوائز"), Rect2(610, 182, 1170, 46), 28, Color("dfe9ff"), NAVY, 5)
	_identity(248)
	txt(Loc.t("نحفظ هذا الاسم الجاهز وبلدك الذي اخترته وشخصيتك وأزمنتك فقط، وتمحوها متى شئت"), Rect2(620, 512, 1150, 44), 25, Color("bcd0ff"), NAVY, 4)
	_green(Rect2(960, 572, 470, 100), Loc.t("انضم") if not _sending else "...", _join, 50, Leader.cc != "" and not _sending)
	txt(Leader.my_name(), Rect2(86, 734, 440, 66), 32, Color.WHITE, Color("1b0a50"), 6)
	box(Rect2(575, 720, 1240, 102), Color("4a1a9a"), Color("ffd54a"), 44, 5)
	txt(Loc.t("الأول في كل أسبوع يربح %s عملة و%d جوهرة، ولكل مشارك جائزة") % [UiKit.fmt_int(Leader.PRIZES[0][1]), Leader.PRIZES[0][2]], Rect2(600, 724, 1190, 92), 34, Color("ffe84a"), Color("2a0a60"), 6)
	if Leader.cc == "":
		txt(Loc.t("اختر بلدك أولًا"), Rect2(1440, 582, 340, 80), 28, Color("ffb0a0"), NAVY, 5)


## الاسم الجاهز والبلد، في الانضمام وفي «ملفي».
func _identity(y: float) -> void:
	for q in [[y, "اسمك في الصدارة"], [y + 130, "بلدك"]]:
		box(Rect2(620, q[0], 1150, 116), Color("1c46b8"), Color("5a9aff"), 30, 3)
		txt(Loc.t(q[1]), Rect2(1440, q[0], 310, 116), 30, Color("ffe45a"), NAVY, 5)
	txt(Leader.my_name(), Rect2(900, y, 540, 116), 40, Color.WHITE, NAVY, 7)
	_green(Rect2(640, y + 20, 240, 76), Loc.t("اسم آخر"), func():
		Leader.roll()
		Snd.sfx("coin", -8.0)
		_redraw_identity(), 32)
	var fl := Countries.flag(Leader.cc)
	if fl:
		_pic(fl, Rect2(1330, y + 152, 108, 72))
	txt(Countries.name_of(Leader.cc) if Leader.cc != "" else "؟", Rect2(900, y + 130, 420, 116), 40, Color.WHITE, NAVY, 7)
	_green(Rect2(640, y + 150, 240, 76), Loc.t("اختر البلد"), _countries, 32)


func _redraw_identity() -> void:
	if _over and _over.has_meta("profile"):
		_profile()
	else:
		_draw()


func _join() -> void:
	_sending = true
	_draw()
	var e: String = await Leader.join()
	_sending = false
	if not is_inside_tree():
		return
	if e != "":
		_draw()
		_toast(Loc.t("تعذّر الاتصال: تأكد من الإنترنت أو حاول لاحقًا"))
		return
	Snd.sfx("rankup")
	_load()


# ------------------------------------------------------------------ اللوحة
func _draw_board() -> void:
	# العالم | بلدي | أصدقائي
	for i in range(3):
		var r := Rect2(1404 - i * 400, 108, 392, 64)
		var on: bool = SCOPES[i][0] == scope
		box(r, Color("f8b81a") if on else Color("141d5c"), Color("ffe48a") if on else Color("5a68b8"), 30, 4)
		var t := Loc.t(SCOPES[i][1])
		if i == 1 and Leader.cc != "":
			t = Countries.name_of(Leader.cc)
			_pic(Countries.flag(Leader.cc), Rect2(r.end.x - 82, r.position.y + 12, 60, 40))
		txt(t, r if i != 1 else Rect2(r.position.x + 14, r.position.y, r.size.x - 104, r.size.y), 32, Color.WHITE if on else Color("c9d2ff"), Color("5a2d00") if on else Color("0a1040"), 6)
		hit(r, func():
			if scope != SCOPES[i][0]:
				scope = SCOPES[i][0]
				_load())
	# المجموع ثم الحلبات الست
	for i in range(8):
		var tid: String = "day" if i == 0 else "all" if i == 1 else TrackSelect.TRACKS[i - 2].id
		var r := Rect2(1648 - i * 151.0, 182, 146, 70)
		var on := tid == track
		var fr := box(r, Color("0d1f66"), Color("ffd54a") if on else Color("3a5ab8"), 20, 5 if on else 3)
		if i > 1:
			fr.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
			var at := AtlasTexture.new()
			at.atlas = load("res://assets/ui/c_t_waterfalls.webp")
			at.region = Rect2([135, 412, 690, 950, 1215, 1480][i - 2] + 4, 508, 240, 84)
			var im := _pic(at, Rect2(4, 4, 138, 62), fr)
			im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			im.modulate = Color.WHITE if on else Color(0.62, 0.66, 0.85)
		txt(Loc.t("تحدي اليوم") if i == 0 else Loc.t("المجموع") if i == 1 else Loc.t(TrackSelect.TRACKS[i - 2].name), r.grow_individual(-6, 0, -6, 0), 26, Color("ffe45a") if on else Color.WHITE, NAVY, 8)
		if (_d.get("mine", {}) as Dictionary).has(tid):
			txt("✓", Rect2(r.position.x + 4, r.position.y, 36, 34), 24, Color("8dff7a"), Color("0a3a14"), 6)
		hit(r, func():
			if track != tid:
				track = tid
				_load())
	if _state == "ok":
		_rows()
	else:
		txt(Loc.t({"wait": "جارٍ التحميل...", "busy": "طلبات كثيرة، انتظر قليلًا", "soon": "تحدي اليوم يبدأ قريبًا"}.get(_state, "تعذّر الاتصال: تأكد من الإنترنت أو حاول لاحقًا")), Rect2(640, 340, 1110, 80), 36, Color("dfe9ff"), NAVY, 6)
		if _state != "wait" and _state != "soon":
			_green(Rect2(1030, 450, 330, 84), Loc.t("أعد المحاولة"), _load, 34)
	# الشريط السفلي: كم ينقصني، وزر سباق الصدارة
	box(Rect2(575, 706, 1240, 122), Color("4a1a9a"), Color("ffd54a"), 44, 5)
	var go := _race_track()
	_green(Rect2(596, 722, 430, 90), (Loc.t("سابق: %s") if track != "day" else Loc.t("سباق اليوم") + ": %s") % Loc.t(TrackSelect.TRACKS[TrackSelect._index_of(go)].name) if not _sending else "...", _race, 38, not _sending and (track != "day" or _state == "ok"))
	txt(_hint(), Rect2(1044, 712, 750, 62), 30, Color("ffe84a"), Color("2a0a60"), 6)
	txt(_left(), Rect2(1044, 766, 750, 50), 26, Color("e4d6ff"), Color("2a0a60"), 5)
	# ملفي
	txt(_place(), Rect2(150, 196, 330, 50), 34, Color.WHITE, Color("3a0a70"), 6)
	txt(Leader.my_name(), Rect2(86, 728, 440, 46), 28, Color.WHITE, Color("1b0a50"), 6)
	txt(Loc.t("ملفي ✎"), Rect2(86, 768, 440, 40), 24, Color("ffe45a"), Color("1b0a50"), 5)
	hit(Rect2(70, 720, 480, 100), _profile)


func _race_track() -> String:
	if track == "day":
		return str(_d.get("dtrack", Settings.track))
	if track != "all":
		return track
	var mine: Dictionary = _d.get("mine", {})
	for t in TrackSelect.TRACKS:      # أول حلبة بلا زمن، ثم المختارة
		if not mine.has(t.id):
			return t.id
	return Settings.track


func _place() -> String:
	if _state != "ok":
		return "..."
	return Loc.t("المركز %s") % str(int(_d.me.r)) if _d.get("me") is Dictionary else Loc.t("بلا زمن بعد")


func _val(v: int) -> String:
	return UiKit.fmt_int(v) if track == "all" else Leader.clock(v)


func _hint() -> String:
	if _state != "ok":
		return ""
	if track == "day" and not _d.get("me") is Dictionary:
		return Loc.t("جائزة أول إنهاء اليوم: %d عملة") % Leader.DAY_COINS
	if not _d.get("me") is Dictionary:
		return Loc.t("سابق لتدخل الترتيب")
	if track == "all" and (_d.get("mine", {}) as Dictionary).size() < 6:
		return Loc.t("كل حلبة تضيف نقاطًا: أكملت %d من 6") % (_d.mine as Dictionary).size()
	if not _d.get("up") is Dictionary:
		return Loc.t("أنت في الصدارة!")
	var who := _name(_d.up)
	var gap := absi(int(_d.me.v) - int(_d.up.v))
	return Loc.t("%d نقطة لتتجاوز %s") % [gap + 1, who] if track == "all" else Loc.t("%s ث لتتجاوز %s") % ["%.2f" % ((gap + 10) / 1000.0), who]


func _left() -> String:
	var sec := int(_d.get("left", 0))
	if sec <= 0:
		return ""
	if track == "day":
		return Loc.t("يبدأ تحدٍّ جديد بعد %s") % ("%d:%02d" % [sec / 3600, sec / 60 % 60])
	if sec > 86400:
		var dd := ceili(sec / 86400.0)
		return Loc.t("يُعاد التصنيف بعد %s") % (str(dd) + " " + Loc.t("أيام"))
	return Loc.t("يُعاد التصنيف بعد %s") % ("%d:%02d" % [sec / 3600, sec / 60 % 60])


## اسم صديق لعبت معه يظهر كما تعرفه؛ وغيره بالاسم الجاهز.
func _name(e: Dictionary) -> String:
	return str(Leader.pals[e.id]) if scope == "friends" and Leader.pals.has(e.id) else Leader.name_of(e)


func _rows() -> void:
	var top: Array = _d.get("top", [])
	var sc := ScrollContainer.new()
	sc.position = LIST.position
	sc.size = LIST.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_body.add_child(sc)
	var inn := Control.new()
	inn.custom_minimum_size = Vector2(LIST.size.x, maxf(top.size() * ROW_H, 10.0))
	inn.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(inn)
	_host = inn
	for i in range(top.size()):
		_row(top[i], i * ROW_H)
	_host = _body
	if top.is_empty() or scope == "friends" and top.size() < 2:
		txt(Loc.t("العب في غرفة الأصدقاء مرة واحدة مع من انضموا إلى الصدارة، فيظهرون هنا") if scope == "friends" else Loc.t("كن أول من يسجل زمنًا هنا هذا الأسبوع!"), Rect2(640, 390, 1110, 100), 32, Color("dfe9ff"), NAVY, 6, true)
	# صفي ثابت أسفل القائمة
	if _d.get("me") is Dictionary:
		_host = _body
		_row(_d.me, LIST.end.y + 12 - ROW_H * 0.0, true)


func _row(e: Dictionary, y: float, pinned := false) -> void:
	var me: bool = e.id == Leader.id
	var x0 := LIST.position.x if pinned else 0.0
	var w := LIST.size.x
	var r := Rect2(x0 + 4, y + 2, w - 8, ROW_H - 5)
	box(r, Color("f0a020") if me else Color("16389c"), Color.WHITE if me else Color("4f78ff"), 24, 3 if me else 2)
	var rk := int(e.r)
	if rk <= 3:
		_pic(load("res://assets/ui/hud/medal%d.png" % rk), Rect2(x0 + w - 78, y + 3, 56, ROW_H - 7))
	else:
		num(str(rk), Rect2(x0 + w - 104, y + 2, 98, ROW_H - 5), 30 if rk < 1000 else 24)
	var ch := str(e.get("ch", "fox"))
	_pic(Characters.face(ch if Characters.LIST.has(ch) else "fox", clampi(int(e.get("co", 0)), 0, Rewards.COSTUMES_N)), Rect2(x0 + w - 168, y + 1, 56, ROW_H - 3))
	var fl := Countries.flag(str(e.get("cc", "")))
	if fl:
		_pic(fl, Rect2(x0 + w - 236, y + 9, 57, 38))
	txt(_name(e) if not me else "%s (%s)" % [Leader.my_name(), Loc.t("أنت")], Rect2(x0 + 250, y + 2, w - 510, ROW_H - 5), 30, Color.WHITE, Color("6a3a00") if me else NAVY, 5, false, HORIZONTAL_ALIGNMENT_RIGHT if Loc.rtl() else HORIZONTAL_ALIGNMENT_CENTER)
	box(Rect2(x0 + 16, y + 8, 214, ROW_H - 17), Color("0a1a5a"), Color(0, 0, 0, 0), 20, 0)
	if track == "all":
		_pic(load("res://assets/ui/rewards/star.webp"), Rect2(x0 + 24, y + 10, 38, 38))
	num(_val(int(e.v)), Rect2(x0 + (60 if track == "all" else 16), y + 8, 166 if track == "all" else 214, ROW_H - 17), 29)


func _race() -> void:
	var t := _race_track()
	_sending = true
	_draw()
	var tk: String = await Leader.ticket(t)
	Leader.daily = track == "day"
	if Leader.daily and tk != "":
		await Leader.fetch_ghost()
	_sending = false
	if not is_inside_tree():
		return
	if tk == "":
		_draw()
		_toast(Loc.t("تعذّر الاتصال: تأكد من الإنترنت أو حاول لاحقًا"))
		return
	race_pressed.emit(t)


# ------------------------------------------------------------------ نوافذ فوق الشاشة
func _sheet() -> Control:
	if _over:
		_over.queue_free()
	_over = Control.new()
	_over.size = Vector2(W, H)
	_over.z_index = 10
	_root.add_child(_over)
	_host = _over
	var dim := box(Rect2(-400, -200, W + 800, H + 400), Color(0.02, 0.03, 0.16, 0.78), Color(0, 0, 0, 0), 0, 0)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	box(PNL, Color("14246e"), Color("ffc21a"), 36, 6)
	return _over


func _profile() -> void:
	_sheet().set_meta("profile", true)
	txt(Loc.t("ملفي"), Rect2(610, 116, 1170, 70), 46, Color("ffe45a"), Color("4a1a00"), 8)
	_identity(212)
	_green(Rect2(1330, 500, 440, 90), Loc.t("حفظ"), func():
		Leader.save()
		_over.queue_free()
		_over = null
		await Leader.push()
		if is_inside_tree():
			_load(), 42)
	var del := Rect2(620, 500, 560, 90)
	box(del, Color("8a1f2c"), Color("ff9a8a"), 40, 3)
	var l := txt(Loc.t("احذف بياناتي من الصدارة"), del.grow_individual(-14, 0, -14, 0), 30, Color.WHITE, Color("3a0a10"), 6)
	var sure := [false]
	hit(del, func():
		if not sure[0]:
			sure[0] = true
			l.text = Loc.t("اضغط مرة أخرى للحذف نهائيًا")
			return
		var ok: bool = await Leader.forget()
		if not is_inside_tree():
			return
		if ok:
			_over.queue_free()
			_over = null
			_d = {}
			_draw()
			_toast(Loc.t("حُذفت كل بياناتك من الصدارة"))
		else:
			sure[0] = false
			_toast(Loc.t("تعذّر الاتصال: تأكد من الإنترنت أو حاول لاحقًا")))
	_host = _root


func _countries() -> void:
	var from_profile: bool = _over != null and _over.has_meta("profile")
	_sheet()
	txt(Loc.t("اختر البلد"), Rect2(610, 104, 1170, 60), 42, Color("ffe45a"), Color("4a1a00"), 8)
	var sc := ScrollContainer.new()
	sc.position = Vector2(604, 172)
	sc.size = Vector2(1184, 508)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_over.add_child(sc)
	var all := Countries.sorted()
	var inn := Control.new()
	inn.mouse_filter = Control.MOUSE_FILTER_PASS
	inn.custom_minimum_size = Vector2(1150, ceili(all.size() / 3.0) * 74.0)
	sc.add_child(inn)
	_host = inn
	for i in range(all.size()):
		var c: String = all[i]
		var r := Rect2(774 - (i % 3) * 385, i / 3 * 74, 376, 66)
		var on := c == Leader.cc
		box(r, Color("f0a020") if on else Color("1c46b8"), Color.WHITE if on else Color("5a9aff"), 22, 3)
		_pic(Countries.flag(c), Rect2(r.end.x - 74, r.position.y + 13, 60, 40))
		txt(Countries.name_of(c), Rect2(r.position.x + 10, r.position.y, 284, 66), 27, Color.WHITE, NAVY, 5)
		hit(r, func():
			Leader.cc = c
			_over.queue_free()
			_over = null
			if from_profile:
				_profile()
			else:
				_draw()).mouse_filter = Control.MOUSE_FILTER_PASS
	_host = _root
