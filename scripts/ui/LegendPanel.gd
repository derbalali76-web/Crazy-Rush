class_name LegendPanel
extends Control
## نافذة فتح شخصية أسطورية: سلّم الأيام السبعة، زر الإعلان، وزر الشراء بالعملات. تعمل فوق أي شاشة.

signal changed      # فُتحت الشخصية أو تغيّر رصيد العملات
signal closed

const W := 1200.0
const H := 640.0

var id := "kung"
var _root: Control
var _dyn: Control
var _msg := ""
var _busy := false
var _tick := 0.0


static func open_for(host: Node, id_: String) -> LegendPanel:
	var p := LegendPanel.new()
	p.id = id_
	host.add_child(p)
	return p


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	top_level = true
	z_index = 55
	var vp := get_viewport_rect().size
	size = vp
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.12, 0.78)
	dim.size = vp
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_root = Control.new()
	var k := minf(vp.x / (W + 60.0), vp.y / (H + 40.0))
	_root.scale = Vector2.ONE * k
	_root.size = Vector2(W, H)
	_root.position = (vp - Vector2(W, H) * k) * 0.5
	add_child(_root)
	_panel(_root, Rect2(0, 0, W, H), Color("142a86"), Color("ffc21a"), 44, 7)
	_panel(_root, Rect2(28, 104, 352, 508), Color("0b1758"), Color("6a4ae0"), 32, 4)
	var hv := HeroView.new()
	_root.add_child(hv)
	hv.setup(Rect2(40, 114, 328, 400), 2.25)
	hv.run(hv.add_hero(id, Rewards.worn(id), 0.0, 0.03, 1.0, 0.55))
	_text(Characters.character_name(id), Rect2(40, 512, 328, 56), 38, Color("ffe45a"))
	_text(Loc.t("أقوى قليلًا من البقية"), Rect2(44, 566, 320, 36), 22, Color("9dffc0"))
	_text(Loc.t("شخصية أسطورية"), Rect2(240, 14, 720, 80), 50, Color("ffe45a"))
	_button("✕", Rect2(W - 92, 18, 70, 70), UiKit.C_RED_TOP, UiKit.C_RED_BOT, 34, _close)
	_dyn = Control.new()
	_dyn.size = Vector2(W, H)
	_dyn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dyn)
	Ads.warm()
	_fill()


func _enter_tree() -> void:
	add_to_group("legend_panel")


func _close() -> void:
	if _busy:
		return
	closed.emit()
	queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_close()


func _process(d: float) -> void:      # عدّاد الوقت المتبقي
	_tick += d
	if _tick > 10.0 and not _busy:
		_tick = 0.0
		_fill()


func _panel(host: Control, r: Rect2, fill: Color, edge: Color, radius: int, bw: int) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(p)
	return p


func _text(t: String, r: Rect2, sz: int, col := Color.WHITE, host: Control = null, wrap := false) -> Label:
	var f := UiKit.font()
	while not wrap and sz > 13 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x * 1.1 > r.size.x:
		sz -= 1
	var l := UiKit.bold_label(t, sz, col, Color("0a1040"), maxi(sz / 6, 4))
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing", int(-0.30 * float(sz)))
	l.position = r.position + Vector2(0, -0.14 * sz)
	l.size = r.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(host if host else _root).add_child(l)
	return l


func _button(t: String, r: Rect2, top: Color, bot: Color, sz: int, cb: Callable, host: Control = null) -> Button:
	var f := UiKit.font()
	while sz > 13 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x * 1.15 > r.size.x - 24.0:
		sz -= 1
	var b := UiKit.button(t, top, bot, r.size, sz)
	b.position = r.position
	b.size = r.size
	b.pressed.connect(cb)
	(host if host else _root).add_child(b)
	return b


func _fill() -> void:
	for c in _dyn.get_children():
		c.queue_free()
	var step := Legends.step(id)
	var need := Legends.need(id)
	var got := Legends.got(id)
	var own := Legends.owned(id)
	var left := Legends.left(id)
	var x0 := 404.0
	var w := W - x0 - 28.0
	# السلم: كل يوم وعدد إعلاناته (من اليمين إلى اليسار بالعربية)
	var cw := w / Legends.STEPS
	for i in range(Legends.STEPS):
		var q := Legends.STEPS - 1 - i if Loc.lang == "ar" else i
		var r := Rect2(x0 + q * cw + 4, 112, cw - 8, 138)
		var done := i < step
		var cur := i == step and not own
		var last := i == Legends.STEPS - 1
		_panel(_dyn, r, Color("1f8f3a") if done else Color("e08a00") if cur else Color("4a2a9a") if last else Color("1c3a9c"), Color("b8ff9a") if done else Color("fff0a0") if cur else Color("ffd54a") if last else Color("4a78e0"), 20, 4)
		_text(Loc.t("اليوم %d") % (i + 1), Rect2(r.position.x + 2, r.position.y + 6, r.size.x - 4, 38), 22, Color.WHITE, _dyn)
		_text("✓" if done else str(Legends.ADS[i]), Rect2(r.position.x, r.position.y + 42, r.size.x, 54), 44, Color.WHITE, _dyn)
		_text(Loc.t("للأبد") if last else Loc.t("إعلان") if i == 0 or Loc.lang == "ar" and Legends.ADS[i] > 10 else Loc.t("إعلانات"), Rect2(r.position.x + 2, r.position.y + 96, r.size.x - 4, 34), 20, Color("ffe45a") if last else Color("dfe8ff"), _dyn)
	# الحالة
	var line := ""
	if own:
		line = Loc.t("هذه الشخصية لك للأبد!")
	elif left > 0.0:
		line = "%s\n%s" % [Loc.t("مفتوحة الآن!") + "  " + Legends.left_text(id), Loc.t("بعدها: %s ليوم جديد") % Legends.ads_text(need) if step < Legends.STEPS - 1 else Loc.t("بعدها: 10 إعلانات وتبقى لك للأبد")]
	elif need == 1:
		line = Loc.t("شاهد إعلانًا واحدًا والعب بها 24 ساعة")
	elif step < Legends.STEPS - 1:
		line = Loc.t("شاهد %s والعب بها 24 ساعة") % Legends.ads_text(need)
	else:
		line = Loc.t("آخر خطوة: 10 إعلانات وتبقى لك للأبد")
	_text(line, Rect2(x0, 262, w, 92), 30, Color.WHITE, _dyn, true)
	if _msg != "":
		_text(_msg, Rect2(x0, 566, w, 46), 24, Color("ffb0a0"), _dyn)
	if own or left > 0.0:
		_button(Loc.t("العب بها"), Rect2(x0 + 6, 366, w - 12, 90), UiKit.C_GREEN_TOP, UiKit.C_GREEN_BOT, 38, func():
			Settings.selected_character = id
			Settings.save_settings()
			changed.emit()
			_close(), _dyn)
	else:
		var b := _button(Loc.t("جارٍ تحميل الإعلان...") if _busy else "▶  %s  %s" % [Loc.t("شاهد إعلانًا"), "(%d/%d)" % [got, need]], Rect2(x0 + 6, 366, w - 12, 90), UiKit.C_PURPLE_TOP, UiKit.C_PURPLE_BOT, 38, _watch, _dyn)
		b.disabled = _busy
	if not own:
		var pr := Legends.price(id)
		var rich := Settings.total_coins >= pr
		_button(Loc.t("افتحها للأبد بـ %s عملة") % UiKit.fmt_int(pr), Rect2(x0 + 6, 470, w - 12, 84), UiKit.C_GOLD_TOP if rich else Color("6a76a8"), UiKit.C_GOLD_BOT if rich else Color("454f80"), 34, _buy, _dyn)


func _watch() -> void:
	if _busy:
		return
	if not Ads.supported():
		_msg = Loc.t("الإعلانات تعمل على الهاتف فقط")
		_fill()
		return
	_busy = true
	_msg = ""
	_fill()
	Ads.watch(Legends.grant.bind(id))
	var ok: bool = await Ads.closed
	_busy = false
	if not ok:
		_msg = Loc.t("لا يوجد إعلان الآن. تأكد من الإنترنت ثم أعد المحاولة")
		_fill()
		return
	if Legends.last in ["day", "forever"]:
		Snd.sfx("rankup", 0.0)
		changed.emit()
	else:
		Snd.sfx("card", 0.0)
	_fill()


func _buy() -> void:
	if _busy:
		return
	var miss := Legends.buy(id)
	if miss > 0:
		_msg = Loc.t("تنقصك %s عملة") % UiKit.fmt_int(miss)
	else:
		_msg = ""
		Snd.sfx("rankup", 0.0)
		Settings.selected_character = id
		Settings.save_settings()
		changed.emit()
	_fill()
