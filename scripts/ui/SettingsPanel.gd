class_name SettingsPanel
extends ScreenBase
## شاشة الإعدادات: صورة بلا نصوص + عناصر Godot حقيقية للقيم المتغيّرة. ما لم يُطوَّر معتَّم بوسم «غير متاح حاليًا».

const C_ROW := Color("143a94")
const C_ROW_EDGE := Color("2f6fe0")

var _hd: Button
var _q_buttons: Array[Button] = []
var _c_buttons: Array[Button] = []
var _p_buttons: Array[Button] = []
var _sens_label: Label
var _sfx_label: Label
var _mus_label: Label
var _tog: Panel
var _tog_knob: Panel
var _tog_lbl: Label
var _adv: Control
var _toggles: Dictionary = {}


func _init() -> void:
	bg_path = "res://assets/ui/c_settings.webp"


func _build() -> void:
	txt(Loc.t("الإعدادات"), Rect2(860, 28, 430, 96), 64, Color.WHITE, Color("5a2a00"), 9)
	hit(Rect2(1548, 20, 100, 92), _close)
	# عناوين الصفوف
	var rows := [["الصوت", 210.0], ["الموسيقى", 292.0], ["جودة الرسوم", 378.0], ["اللغة", 466.0], ["حساسية التوجيه", 540.0], ["الاهتزاز", 622.0], ["طريقة التحكم", 722.0]]
	for r in rows:
		txt(Loc.t(r[0]), Rect2(685, r[1] - 30, 190, 60), 30, Color.WHITE, Color("0a1a5a"), 5, false, HORIZONTAL_ALIGNMENT_RIGHT)
	live_hero(Vector2(416, 836), 470, 0.35)
	_build_controls()
	_build_nav()
	_build_advanced()
	_refresh()


func _close() -> void:
	Settings.save_settings()
	closed.emit()
	queue_free()


## يغطي منطقة من الصورة بخلفية الصف نفسها (شريط عمودي بكسل واحد يُمدَّد أفقيًا).
func _patch(r: Rect2) -> void:
	var img := Image.create(1, int(r.size.y), false, Image.FORMAT_RGBA8)
	for i in range(int(r.size.y)):
		img.set_pixel(0, i, _bg_img.get_pixel(int(r.position.x) - 6, int(r.position.y) + i))
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.position = r.position
	tr.size = r.size
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(tr)


func _slider_row(cy: float, val: float, mn: float, mx: float, cb: Callable) -> Label:
	_patch(Rect2(950, cy - 34, 480, 68))
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = 0.05
	sl.value = val
	sl.position = Vector2(965, cy - 30)
	sl.size = Vector2(430, 60)
	_style_slider(sl)
	sl.value_changed.connect(cb)
	_root.add_child(sl)
	var l := _lbl(_root, "", Rect2(1440, cy - 41, 100, 60), 38, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 5)
	return l


func _build_controls() -> void:
	_sfx_label = _slider_row(210, Settings.sfx_volume, 0.0, 1.0, func(v: float):
		Settings.sfx_volume = v
		Snd.apply_volumes()
		Snd.sfx("coin")
		_refresh()
		Settings.save_settings())
	_sens_label = _slider_row(540, Settings.steer_sensitivity, 0.5, 1.6, func(v: float):
		Settings.steer_sensitivity = v
		_refresh()
		Settings.save_settings())

	_mus_label = _slider_row(292, Settings.music_volume, 0.0, 1.0, func(v: float):
		Settings.music_volume = v
		Snd.apply_volumes()
		_refresh()
		Settings.save_settings())

	# جودة الرسوم: أزرار حقيقية فوق منطقة الأزرار المرسومة
	_patch(Rect2(905, 340, 660, 78))
	var names := [Loc.t("منخفضة"), Loc.t("متوسطة"), Loc.t("عالية")]
	var xs := [915, 1074, 1231]
	for i in range(3):
		var b := _btn(_root, names[i], Rect2(xs[i], 347, 148, 62), Color("0a3a9a"), Color("062a7a"), 30, Color("2f8cff"))
		var qi := i
		b.pressed.connect(func():
			Settings.set_quality(qi)
			Settings.save_settings()
			_refresh())
		_q_buttons.append(b)
	_hd = _btn(_root, "HD", Rect2(1397, 347, 146, 62), Color("0a3a9a"), Color("062a7a"), 32, Color("2f8cff"))
	_hd.pressed.connect(func():      # دقة الشاشة الكاملة
		Settings.hd = not Settings.hd
		Settings.save_settings()
		Settings.quality_changed.emit()
		_refresh())

	# اللغة: ثلاث لغات (العربية / English / Français)
	_patch(Rect2(1000, 428, 460, 78))
	var lbx := _box(_root, Rect2(1018, 436, 420, 62), Color("0d1f66"), Color("4f78ff"), 24, 3)
	var lname := _lbl(lbx, Loc.NAMES[Loc.lang], Rect2(60, 0, 298, 62), 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 5)
	var ab := Button.new()
	ab.flat = true
	ab.size = lbx.size
	ab.focus_mode = Control.FOCUS_NONE
	ab.pressed.connect(_languages)
	lbx.add_child(ab)
	_lbl(lbx, "▾", Rect2(352, -4, 60, 62), 34, Color("ffd54a"), HORIZONTAL_ALIGNMENT_CENTER, 5)
	lname.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# الاهتزاز: مفتاح حقيقي
	_patch(Rect2(1090, 588, 250, 70))
	_tog = _box(_root, Rect2(1105, 595, 210, 56), Color("1fa83a"), Color("c8ffd0"), 29, 3)
	_tog_lbl = _lbl(_tog, "", Rect2(0, 0, 150, 58), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_tog_knob = _box(_tog, Rect2(150, 4, 50, 50), Color.WHITE, Color("d6dcef"), 25, 2)
	var tb := Button.new()
	tb.flat = true
	tb.position = _tog.position
	tb.size = _tog.size
	tb.focus_mode = Control.FOCUS_NONE
	tb.pressed.connect(func():
		Settings.vibration = not Settings.vibration
		Haptics.play("test")      # يحس بها فورًا: ثلاث نبضات
		Settings.save_settings()
		_refresh())
	_root.add_child(tb)

	# طريقة التحكم
	_patch(Rect2(890, 670, 660, 106))
	for k in range(3):
		var cb2 := _btn(_root, Loc.t(ControlPick.CARDS[k][0]), Rect2(905 + k * 216, 691, 208, 64), Color("0a3a9a"), Color("062a7a"), 28, Color("2f8cff"))
		cb2.add_theme_constant_override("h_separation", 0)
		cb2.pressed.connect(func():
			Settings.control = k
			Settings.control_set = true
			Settings.save_settings()
			_refresh())
		_c_buttons.append(cb2)


func _build_nav() -> void:
	var nav := [["الإعدادات", 238.0], ["حسابي", 338.0], ["المساعدة", 437.0], ["حول اللعبة", 537.0]]
	for n in nav:
		txt(Loc.t(n[0]), Rect2(105, n[1], 160, 80), 30, Color.WHITE, Color("0a1a5a"), 5)
	_hit_nav(Rect2(15, 338, 255, 80), func(): _push(AccountScreen.new()))
	_hit_nav(Rect2(15, 437, 255, 80), func(): _push(HelpScreen.new()))
	_hit_nav(Rect2(15, 537, 255, 80), func(): _push(AboutScreen.new()))
	txt(Loc.t("خيارات متقدمة"), Rect2(22, 757, 250, 64), 28, Color.WHITE, Color("2a0a5a"), 5)
	txt(Loc.t("استعادة الافتراضي"), Rect2(22, 833, 250, 58), 24, Color.WHITE, Color("0a1a5a"), 5)
	_hit_nav(Rect2(15, 757, 258, 66), func(): _adv.visible = true)
	_hit_nav(Rect2(15, 833, 258, 60), func():
		Settings.reset_defaults()
		Snd.apply_volumes()
		_refresh())


## كل اللغات في نافذة واحدة، كل لغة باسمها.
func _languages() -> void:
	var o := Control.new()
	o.size = Vector2(W, H)
	o.z_index = 10
	_root.add_child(o)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.15, 0.75)
	shade.size = Vector2(W, H)
	shade.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			o.queue_free())
	o.add_child(shade)
	var r := Rect2(W * 0.5 - 480, H * 0.5 - 260, 960, 520)
	_box(o, r, Color("0f2f82"), Color("f3b21c"), 44, 8)
	_lbl(o, Loc.t("اللغة"), Rect2(r.position.x, r.position.y + 14, 960, 80), 52, Color("ffd23a"))
	for i in range(Loc.LANGS.size()):
		var l: String = Loc.LANGS[i]
		var on := l == Loc.lang
		var b := _btn(o, Loc.NAMES[l], Rect2(r.position.x + 36 + (i % 3) * 300, r.position.y + 112 + i / 3 * 126, 288, 108), UiKit.C_GOLD_TOP if on else Color("0a3a9a"), UiKit.C_GOLD_BOT if on else Color("062a7a"), 38, Color("fff0a0") if on else Color("2f8cff"))
		b.pressed.connect(func():
			if on:
				o.queue_free()
				return
			Settings.language = l
			Loc.set_lang(l)
			Settings.save_settings()
			get_tree().reload_current_scene())


func _hit_nav(r: Rect2, cb: Callable) -> void:
	var b := Button.new()
	b.flat = true
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	_root.add_child(b)


func _push(scr: Control) -> void:
	add_child(scr)


# ---------------------------------------------------------------- عناصر عامة
func _box(parent: Control, r: Rect2, fill: Color, edge: Color, radius := 28, bw := 4) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _lbl(parent: Control, text: String, r: Rect2, size := 38, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_CENTER, outline := 6) -> Label:
	var l := UiKit.label(text, size, color, outline, align)
	l.position = r.position
	l.size = r.size
	parent.add_child(l)
	return l


func _btn(parent: Control, text: String, r: Rect2, top: Color, bottom: Color, fsize := 36, edge := Color("ffe27a")) -> Button:
	var b := Button.new()
	b.text = text
	b.position = r.position
	b.size = r.size
	b.add_theme_font_override("font", UiKit.bold_font(1.0))
	b.add_theme_font_size_override("font_size", fsize)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color("fff2b0"))
	b.add_theme_color_override("font_outline_color", Color("1a1040"))
	b.add_theme_constant_override("outline_size", 6)
	b.focus_mode = Control.FOCUS_NONE
	_style_btn(b, top, bottom, edge)
	parent.add_child(b)
	return b


func _style_btn(b: Button, top: Color, bottom: Color, edge: Color) -> void:
	var mk := func(t: Color, bt: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = t.lerp(bt, 0.5)
		sb.set_corner_radius_all(26)
		sb.border_color = edge
		sb.set_border_width_all(4)
		sb.shadow_color = Color(0, 0, 0, 0.4)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 4)
		sb.anti_aliasing = true
		sb.content_margin_left = 26
		sb.content_margin_right = 26
		return sb
	b.add_theme_color_override("font_outline_color", Color("6a3a00") if top == UiKit.C_GOLD_TOP else Color("0a4a1a") if top == UiKit.C_GREEN_TOP else Color("0a1a5a"))
	b.add_theme_stylebox_override("normal", mk.call(top, bottom))
	b.add_theme_stylebox_override("hover", mk.call(top.lightened(0.1), bottom.lightened(0.1)))
	b.add_theme_stylebox_override("pressed", mk.call(top.darkened(0.12), bottom.darkened(0.12)))
	b.add_theme_stylebox_override("focus", mk.call(top, bottom))
	b.add_theme_stylebox_override("disabled", mk.call(top, bottom))


## تعتيم عنصر + وسم «غير متاح حاليًا» (ويمنع اللمس عليه).
func _unavailable(parent: Control, r: Rect2, fsize := 24, tag_dy := 0.0) -> void:
	var cover := _box(parent, r, Color(0.03, 0.05, 0.2, 0.5), Color(0, 0, 0, 0), 26, 0)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := minf(r.size.x - 12.0, fsize * 7.2)
	var th := fsize * 1.6
	var tag := _box(parent, Rect2(r.position + Vector2((r.size.x - tw) * 0.5, (r.size.y - th) * 0.5 + tag_dy), Vector2(tw, th)), Color(0.1, 0.12, 0.3, 0.92), Color("8a93c8"), 14, 2)
	var t := UiKit.label(Loc.t(TAG_TEXT), fsize, Color("dfe5ff"), 3)
	t.size = tag.size
	tag.add_child(t)


# ---------------------------------------------------------------- خيارات متقدمة
func _build_advanced() -> void:
	_adv = Control.new()
	_adv.visible = false
	_adv.size = Vector2(W, H)
	_root.add_child(_adv)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.15, 0.7)
	shade.size = Vector2(W, H)
	_adv.add_child(shade)
	_box(_adv, Rect2(430, 140, 810, 700), Color("0f2f82"), Color("f3b21c"), 44, 8)
	_lbl(_adv, Loc.t("خيارات متقدمة"), Rect2(430, 150, 810, 80), 56, Color("ffd23a"))
	var items := [
		[Loc.t("مساعد القيادة"), "assist"],
		[Loc.t("عرض عدّاد الأداء (FPS)"), "show_fps"],
		[Loc.t("تخفيف الرسومات تلقائيًا عند الثقل"), "auto_quality"],
		[Loc.t("تذكير يومي واحد"), "bell"],
	]
	var y := 230.0
	for it in items:
		_box(_adv, Rect2(460, y, 750, 62), C_ROW, C_ROW_EDGE, 26, 3)
		_lbl(_adv, it[0], Rect2(700, y, 490, 62), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 4)
		var key: String = it[1]
		var t := _btn(_adv, "", Rect2(480, y + 6, 190, 50), UiKit.C_GREEN_TOP, UiKit.C_GREEN_BOT, 28, Color("c8ffd0"))
		t.pressed.connect(func():
			Settings.set(key, not Settings.get(key))
			Settings.save_settings()
			_refresh())
		_toggles[key] = t
		y += 68.0
	# سرعة السباق للجميع: هادئة / متوسطة / سريعة
	_box(_adv, Rect2(460, y, 750, 84), C_ROW, C_ROW_EDGE, 28, 3)
	_lbl(_adv, Loc.t("سرعة السباق"), Rect2(960, y, 230, 84), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 4)
	_lbl(_adv, Loc.t("المساعد يميل عن العوائق حين تريح إصبعك، ويقفز وحده في المستوى السهل"), Rect2(470, y + 84, 730, 50), 22, Color("a8c8ff"), HORIZONTAL_ALIGNMENT_CENTER, 4)
	for k in range(3):
		var pb := _btn(_adv, Loc.t(["هادئة", "متوسطة", "سريعة"][k]), Rect2(478 + k * 158, y + 11, 150, 62), Color("0a3a9a"), Color("062a7a"), 28, Color("2f8cff"))
		pb.pressed.connect(func():
			Settings.pace = k
			Settings.save_settings()
			_refresh())
		_p_buttons.append(pb)
	var rep := _btn(_adv, Loc.t("أرسل تقرير الأداء"), Rect2(560, 640, 550, 64), Color("2a6af0"), Color("174ac0"), 30, Color("9ac8ff"))
	rep.pressed.connect(func():
		if not Share.text(Share.report()):
			_toast(Loc.t("نُسخ التقرير: ألصقه في رسالة"), 2.4))
	var back := _btn(_adv, Loc.t("رجوع"), Rect2(660, 720, 350, 76), UiKit.C_GREEN_TOP, UiKit.C_GREEN_BOT, 40, Color.WHITE)
	back.pressed.connect(func(): _adv.visible = false)


# ---------------------------------------------------------------- تحديث الحالة
func _refresh() -> void:
	if Settings.hd:
		_style_btn(_hd, UiKit.C_GREEN_TOP, UiKit.C_GREEN_BOT, Color("c8ffd0"))
	else:
		_style_btn(_hd, Color("0a3a9a"), Color("062a7a"), Color("2f8cff"))
	for i in range(_q_buttons.size()):
		var b := _q_buttons[i]
		if Settings.quality == i:
			_style_btn(b, UiKit.C_GOLD_TOP, UiKit.C_GOLD_BOT, Color("fff0a0"))
		else:
			_style_btn(b, Color("0a3a9a"), Color("062a7a"), Color("2f8cff"))
	for i in range(_c_buttons.size()):
		if Settings.control == i:
			_style_btn(_c_buttons[i], UiKit.C_GOLD_TOP, UiKit.C_GOLD_BOT, Color("fff0a0"))
		else:
			_style_btn(_c_buttons[i], Color("0a3a9a"), Color("062a7a"), Color("2f8cff"))
	for i in range(_p_buttons.size()):
		if Settings.pace == i:
			_style_btn(_p_buttons[i], UiKit.C_GOLD_TOP, UiKit.C_GOLD_BOT, Color("fff0a0"))
		else:
			_style_btn(_p_buttons[i], Color("0a3a9a"), Color("062a7a"), Color("2f8cff"))
	var on := Settings.vibration
	_tog.add_theme_stylebox_override("panel", _tog_style(Color("1fa83a") if on else Color("525775"), Color("c8ffd0") if on else Color("aab0cc")))
	_tog_lbl.text = Loc.t("مفعّل") if on else Loc.t("متوقف")
	_tog_lbl.position.x = 0.0 if on else 58.0
	_tog_knob.position.x = 150.0 if on else 8.0
	for key in _toggles:
		_set_toggle(_toggles[key], bool(Settings.get(key)))
	_sens_label.text = "%d%%" % int(round(Settings.steer_sensitivity * 100.0))
	_mus_label.text = "%d%%" % int(round(Settings.music_volume * 100.0))
	_sfx_label.text = "%d%%" % int(round(Settings.sfx_volume * 100.0))


func _tog_style(fill: Color, edge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(29)
	sb.anti_aliasing = true
	return sb


func _set_toggle(b: Button, on: bool) -> void:
	b.text = Loc.t("مفعّل") if on else Loc.t("متوقف")
	if on:
		_style_btn(b, UiKit.C_GREEN_TOP, UiKit.C_GREEN_BOT, Color("c8ffd0"))
	else:
		_style_btn(b, Color("8a8fa8"), Color("525775"), Color("c0c6e0"))


static func _knob_texture() -> ImageTexture:
	var n := 60
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := (n - 1) * 0.5
	for yy in range(n):
		for xx in range(n):
			var d := Vector2(xx - c, yy - c).length()
			if d < 29.0:
				var col := Color("ffc21a") if d < 22.0 else Color.WHITE
				if yy < 24 and d < 17.0:
					col = Color("fff0a0")
				img.set_pixel(xx, yy, col)
	return ImageTexture.create_from_image(img)


func _style_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color("0b1245")
	track.set_corner_radius_all(14)
	track.content_margin_top = 14
	track.content_margin_bottom = 14
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("ffb21a")
	fill.set_corner_radius_all(14)
	fill.content_margin_top = 14
	fill.content_margin_bottom = 14
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var tex := _knob_texture()
	s.add_theme_icon_override("grabber", tex)
	s.add_theme_icon_override("grabber_highlight", tex)
	s.add_theme_icon_override("grabber_disabled", tex)
