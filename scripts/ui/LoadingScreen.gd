class_name LoadingScreen
extends CanvasLayer
## شاشة تجهيز السباق: تغطي المشهد كاملًا حتى يكتمل بناؤه (لا تظهر كاميرا تحت الأرض)، وتعرض المتسابقين وشريط التقدم.

var _root: Control
var _bar: Panel
var _bar_w := 0.0
var _shown := 0.0
var _goal := 0.0
var _cards: Array = []


func setup(ids: Array, player_id: String, costumes := {}, names := {}) -> void:
	layer = 40
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var vp := get_viewport().get_visible_rect().size
	_root.size = vp
	var base := ColorRect.new()
	base.color = Color("0d1a4a")
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(base)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/forest/loading.webp" if TrackData.is_forest() and ResourceLoader.exists("res://assets/forest/loading.webp") else "res://assets/desert/loading.webp" if TrackData.is_desert() and ResourceLoader.exists("res://assets/desert/loading.webp") else "res://assets/city/loading.webp" if TrackData.is_city() and ResourceLoader.exists("res://assets/city/loading.webp") else "res://assets/volcano/loading.webp" if TrackData.is_volcano() and ResourceLoader.exists("res://assets/volcano/loading.webp") else "res://assets/snow/loading.webp" if TrackData.is_snow() and ResourceLoader.exists("res://assets/snow/loading.webp") else "res://assets/valley/loading.webp") if TrackData.is_kit() else WaterfallArt.tex("backdrop")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_root.add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.25, 0.50)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var u := vp.y / 720.0
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/hud/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size = Vector2(330, 148) * u
	logo.position = Vector2((vp.x - logo.size.x) * 0.5, 6 * u)
	_root.add_child(logo)
	# بطاقات المتسابقين
	var n := ids.size()
	var cw := minf(250.0 * u, (vp.x - 80.0 * u) / n - 22.0 * u)
	var ch := 370.0 * u
	var gap := 22.0 * u
	var x0 := (vp.x - n * cw - (n - 1) * gap) * 0.5
	for i in range(n):
		var id: String = ids[i]
		var col: Color = RaceFx.COLORS.get(id, Color.WHITE)
		var me := id == player_id
		var p := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.darkened(0.55), 0.92)
		sb.border_color = Color("ffd54a") if me else col.lightened(0.25)
		sb.set_border_width_all(int((7.0 if me else 4.0) * u))
		sb.set_corner_radius_all(int(26 * u))
		p.add_theme_stylebox_override("panel", sb)
		p.size = Vector2(cw, ch)
		p.position = Vector2(x0 + i * (cw + gap), 160.0 * u)
		p.clip_contents = true
		_root.add_child(p)
		var tr := TextureRect.new()
		tr.texture = Characters.look(id, int(costumes.get(id, 0)))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.position = Vector2(10, 14) * u
		tr.size = Vector2(cw - 20 * u, ch - 92 * u)
		p.add_child(tr)
		var nm := UiKit.bold_label(names.get(id, Characters.short_name(id)), int(36 * u), Color.WHITE, col.darkened(0.7), int(8 * u))
		nm.position = Vector2(0, ch - 74 * u)
		nm.size = Vector2(cw, 56 * u)
		p.add_child(nm)
		_cards.append([p, p.position])
	var tx := UiKit.bold_label(Loc.t("جارٍ تجهيز المسار..."), int(28 * u), Color.WHITE, Color("0a1040"), int(7 * u))
	tx.position = Vector2(0, 556 * u)
	tx.size = Vector2(vp.x, 44 * u)
	_root.add_child(tx)
	_tx = tx
	_bar_w = 620.0 * u
	var fr := _panel(Rect2((vp.x - _bar_w) * 0.5 - 5 * u, 612 * u, _bar_w + 10 * u, 34 * u), Color("0a1550"), Color("7cc4ff"), 17 * u, 3 * u)
	_root.add_child(fr)
	_bar = _panel(Rect2((vp.x - _bar_w) * 0.5, 617 * u, 24 * u, 24 * u), Color("ffc21a"), Color("ffe88a"), 12 * u, 2 * u)
	_root.add_child(_bar)
	for i in range(_cards.size()):
		var pn: Panel = _cards[i][0]
		var to: Vector2 = _cards[i][1]
		pn.position = to + Vector2(0, vp.y)
		var tw := create_tween()
		tw.tween_interval(0.05 + i * 0.09)
		tw.tween_property(pn, "position", to, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _panel(r: Rect2, fill: Color, edge: Color, radius: float, bw: float) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(int(bw))
	sb.set_corner_radius_all(int(radius))
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	return p


## يرسم رسائل السباق مرة خلف صورة التحميل كي تُجهَّز حروفها، فلا يتوقف إطار عند أول ظهور لأي رسالة.
func warm(texts: Array, names: Array) -> void:
	var vy := get_viewport().get_visible_rect().size.y
	var t := "\n".join(PackedStringArray(texts))
	for d in [[t + " 0123456789+×", 0.050, 0.013, true], ["\n".join(PackedStringArray(names)), 0.044, 0.010, true], [Loc.t("اذهب إلى حافة الطريق أو المس هنا") + Loc.t("اسحب مرة أو المس هنا"), 0.028, 0.007, true], [t, 54.0, 10.0, false]]:
		var l: Label
		if d[3]:
			l = UiKit.bold_label(d[0], int(vy * d[1]), Color.WHITE, Color.BLACK, int(vy * d[2]))
		else:
			l = UiKit.label(d[0], int(d[1]), Color.WHITE, int(d[2]))
		l.add_theme_constant_override("line_spacing", int(-vy * 0.06))      # تبقى كلها داخل الشاشة
		_root.add_child(l)
		_root.move_child(l, 0)


var _tx: Label


## يبدّل السطر أسفل البطاقات.
func say(t: String) -> void:
	if _tx:
		_tx.text = t


func set_progress(v: float) -> void:
	_goal = clampf(v, 0.0, 1.0)


func _process(delta: float) -> void:
	_shown = move_toward(_shown, _goal, delta * 2.5)
	if _bar:
		_bar.size.x = maxf(_bar.size.y, _bar_w * _shown)


func finish() -> void:
	_goal = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)
