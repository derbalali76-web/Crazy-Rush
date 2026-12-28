class_name SaveScreen
extends ScreenBase
## حفظ التقدم: الرمز السري، آخر حفظ، والاستعادة على هاتف جديد. وتُفتح وحدها حين يُعثر على تقدم سابق (found).

const NAVY := Color("0a1a5a")
const PNL := Rect2(561, 112, 1236, 640)

var found := {}                  # ملخص تقدم سابق وُجد عند أول تشغيل
var _body: Control
var _look := {}                  # ملخص الرمز المكتوب، بانتظار التأكيد
var _typed := ""
var _entry := false
var _busy := false


func _init() -> void:
	bg_path = "res://assets/ui/c_r_week.webp"


func _build() -> void:
	topbar(Rect2(1326, 20, 62, 51), Rect2(1605, 20, 61, 52), Rect2(1700, 0, 126, 96), back)
	txt(Loc.t("حفظ التقدم"), Rect2(700, 14, 290, 72), 42, Color.WHITE, Color("3a0a70"), 7)
	live_hero(Vector2(304, 655), 400)
	txt(Characters.character_name(Settings.selected_character), Rect2(86, 734, 440, 66), 34, Color.WHITE, Color("1b0a50"), 6)
	txt(Loc.t("النسخة بلا اسمك وبلا أي معلومة عنك"), Rect2(620, 762, 820, 56), 28, Color("ffe84a"), Color("2a0a60"), 6)
	box(PNL, Color("10267e"), Color("4fa8ff"), 34, 6)
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_body)
	Cloud.changed.connect(_redraw)
	_redraw()


func back() -> void:
	if _busy:
		return
	if not _look.is_empty() or _entry:
		_look = {}
		_entry = false
		_redraw()
	else:
		if not found.is_empty():
			Cloud.decline()
		_close()


func _redraw() -> void:
	if not _entry or not _look.is_empty():
		_draw()


func _btn(r: Rect2, text: String, cb: Callable, size := 36, top := Color("27c43a"), edge := Color("b6ff8a"), ink := Color("0e5a1c")) -> Label:
	box(r, top, edge, int(r.size.y * 0.45), 4)
	var l := txt(text, r.grow_individual(-14, 0, -14, 0), size, Color.WHITE, ink, 6)
	hit(r, func():
		if not _busy:
			cb.call())
	return l


func _draw() -> void:
	for c in _body.get_children():
		c.queue_free()
	_host = _body
	if not _look.is_empty():
		_confirm(_look, Loc.t("هذا هو التقدم المحفوظ"), Loc.t("سيحل محل تقدمك الحالي على هذا الهاتف، ويتوقف الحفظ على الهاتف الآخر"), func(): _restore(_typed), Loc.t("رجوع"), back)
	elif not found.is_empty():
		_confirm(found, Loc.t("وجدنا تقدمك السابق!"), Loc.t("هل تكمل من حيث توقفت؟"), func(): _restore(""), Loc.t("ابدأ من جديد"), back)
	elif _entry:
		_ask_code()
	else:
		_status()
	_host = _root


func _ago() -> String:
	var m := maxi(int(Time.get_unix_time_from_system()) - Cloud.at, 0) / 60
	return Loc.t("الآن") if m < 1 else Loc.t("قبل %d د") % m if m < 60 else Loc.t("قبل %d س") % (m / 60) if m < 2880 else Loc.t("قبل %d يوم") % (m / 1440)


func _status() -> void:
	var line := Loc.t("سيُحفظ تقدمك وحده بعد أول سباق")
	var col := Color("dfe9ff")
	if Cloud.moved:
		line = Loc.t("تقدمك مفتوح الآن على هاتف آخر")
		col = Color("ffb0a0")
	elif Cloud.off:
		line = Loc.t("الحفظ متوقف: تقدمك على هذا الهاتف فقط")
		col = Color("ffb0a0")
	elif Cloud.err == "net" and Cloud.at == 0:
		line = Loc.t("لا اتصال بالإنترنت: سنحفظ حين يعود")
		col = Color("ffe45a")
	elif Cloud.at > 0:
		line = "✓ %s: %s" % [Loc.t("آخر حفظ"), _ago()]
		col = Color("8dff7a")
	txt(line, Rect2(600, 132, 1160, 60), 38, col, NAVY, 7)
	if Cloud.active():
		box(Rect2(700, 208, 960, 128), Color("081650"), Color("ffd54a"), 34, 5)
		txt(Loc.t("رمزك السري"), Rect2(720, 210, 920, 38), 24, Color("a8c8ff"), NAVY, 4)
		num(Cloud.show_code(Cloud.code), Rect2(720, 246, 920, 82), 64)
		txt(Loc.t("صوّر الشاشة واحتفظ بالرمز: يعيد تقدمك وجواهرك على أي هاتف. ولا تعطه لأحد."), Rect2(620, 350, 1120, 90), 29, Color.WHITE, NAVY, 5, true)
		_btn(Rect2(700, 456, 460, 88), Loc.t("نسخ الرمز"), func():
			DisplayServer.clipboard_set(Cloud.show_code(Cloud.code))
			_toast(Loc.t("نُسخ الرمز")), 36, Color("2a6af0"), Color("9ac8ff"), NAVY)
		_btn(Rect2(1200, 456, 460, 88), Loc.t("احفظ الآن"), _save_now, 36)
	else:
		txt(Loc.t("مع الحفظ يعود تقدمك وجواهرك إن غيّرت هاتفك أو حذفت اللعبة"), Rect2(620, 240, 1120, 90), 32, Color.WHITE, NAVY, 5, true)
		if Cloud.moved:
			_btn(Rect2(880, 380, 600, 96), Loc.t("أكمل على هذا الهاتف"), func(): _find(Cloud.code), 40)
		elif Cloud.off:
			_btn(Rect2(880, 380, 600, 96), Loc.t("شغّل الحفظ"), func(): Cloud.turn_on(), 40)
	_btn(Rect2(700, 566, 460, 80), Loc.t("لديّ رمز"), func():
		_entry = true
		_draw(), 34, Color("7a35e0"), Color("d8b0ff"), Color("2a0a60"))
	if Cloud.code != "":
		var sure := [false]
		var cell := []
		cell.append(_btn(Rect2(1200, 566, 460, 80), Loc.t("احذف النسخة من الخادم"), func():
			if not sure[0]:
				sure[0] = true
				(cell[0] as Label).text = Loc.t("اضغط مرة أخرى للحذف")
				return
			_busy = true
			var e := await Cloud.wipe()
			if not is_inside_tree():
				return
			_busy = false
			_toast(Loc.t("حُذفت النسخة وتوقف الحفظ") if e == "" else _why(e))
			_draw(), 27, Color("8a1f2c"), Color("ff9a8a"), Color("3a0a10")))


func _why(e: String) -> String:
	match e:
		"net", "busy": return Loc.t("تعذّر الاتصال: تأكد من الإنترنت أو حاول لاحقًا")
		"who", "code", "key": return Loc.t("لا يوجد تقدم بهذا الرمز: راجع حروفه")
		"moved": return Loc.t("تقدمك مفتوح الآن على هاتف آخر")
	return Loc.t("لم ينجح ذلك، حاول لاحقًا")


func _save_now() -> void:
	_busy = true
	var e := await Cloud.push()
	if is_inside_tree():
		_busy = false
		_toast(Loc.t("حُفظ تقدمك") if e == "" else _why(e))
		_draw()


func _ask_code() -> void:
	txt(Loc.t("اكتب رمز الحفظ"), Rect2(600, 126, 1160, 60), 42, Color("ffe45a"), Color("4a1a00"), 8)
	var le := LineEdit.new()
	le.placeholder_text = "ABCD-EFGH-JKMN"
	le.max_length = 16
	le.alignment = HORIZONTAL_ALIGNMENT_CENTER
	le.text_direction = Control.TEXT_DIRECTION_LTR
	le.position = Vector2(700, 200)
	le.size = Vector2(600, 90)
	le.text = _typed
	le.add_theme_font_size_override("font_size", 46)
	le.add_theme_font_override("font", UiKit.font())
	_host.add_child(le)
	var go := func(): _find(le.text)
	le.text_submitted.connect(func(_t: String): go.call())
	_btn(Rect2(1330, 200, 330, 90), Loc.t("ابحث"), go, 38)
	txt(Loc.t("تجده في هاتفك السابق: حسابي ← حفظ التقدم"), Rect2(620, 306, 1120, 60), 28, Color("dfe9ff"), NAVY, 5)
	le.grab_focus()


func _find(c: String) -> void:
	if _busy:
		return
	_typed = c
	_busy = true
	var r := await Cloud.look(c)
	if not is_inside_tree():
		return
	_busy = false
	if r.get("sum") is Dictionary and int(r.get("rev", 0)) > 0:
		get_viewport().gui_release_focus()
		_look = r.sum
		_draw()
	else:
		_toast(_why(str(r.get("e", "who"))))


func _confirm(sum: Dictionary, title: String, note: String, yes: Callable, no_text: String, no: Callable) -> void:
	txt(title, Rect2(600, 136, 1160, 76), 50, Color("ffe45a"), Color("4a1a00"), 9)
	var cells := [["coin", int(sum.get("coins", 0)), "عملات"], ["gem", int(sum.get("gems", 0)), "جواهر"], ["star", int(sum.get("stars", 0)), "نجوم المغامرة"], ["", int(sum.get("races", 0)), "السباقات"]]
	for i in range(4):
		var r := Rect2(1476 - i * 284, 236, 264, 190)
		box(r, Color("1c46b8"), Color("5a9aff"), 28, 4)
		var t := TextureRect.new()
		t.texture = load("res://assets/ui/rewards/%s.webp" % cells[i][0]) if cells[i][0] != "" else load("res://assets/ui/hud/flag.png")
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.position = r.position + Vector2(92, 12)
		t.size = Vector2(80, 70)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_host.add_child(t)
		num(UiKit.fmt_int(cells[i][1]), Rect2(r.position.x, r.position.y + 82, 264, 56), 42)
		txt(Loc.t(cells[i][2]), Rect2(r.position.x, r.position.y + 138, 264, 44), 26, Color("dfe9ff"), NAVY, 5)
	txt(note, Rect2(640, 444, 1080, 90), 32, Color.WHITE, NAVY, 6, true)
	_btn(Rect2(1190, 566, 520, 110), Loc.t("استعد تقدمي"), yes, 46)
	_btn(Rect2(650, 576, 440, 90), no_text, no, 34, Color("4a5aa8"), Color("aab8f0"), NAVY)


func _restore(c: String) -> void:
	_busy = true
	var e := await Cloud.restore(c)
	if not is_inside_tree():
		return
	_busy = false
	if e != "":
		_toast(_why(e))
		return
	found = {}
	Snd.sfx("rankup", -2.0)
	get_tree().reload_current_scene()
