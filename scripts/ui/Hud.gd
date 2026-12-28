class_name Hud
extends CanvasLayer
## واجهة السباق: شريط التقدم، الزمن، العملات، العدّ التنازلي، الإيقاف المؤقت، النتائج، عدّاد الأداء.

signal pause_pressed
signal resume_pressed
signal restart_pressed
signal home_pressed
signal next_pressed
signal settings_closed
signal replay_pressed

class ProgressView extends Control:
	## شريط التقدم بتصميم المرجع: شريط فارغ + تعبئة خضراء + علامة اللاعب + علم النهاية.
	const BAR := preload("res://assets/ui/hud/bar_empty.png")
	const FILL := preload("res://assets/ui/hud/bar_fill.png")
	const MARK := preload("res://assets/ui/hud/marker.png")
	const FLAG := preload("res://assets/ui/hud/flag.png")
	const X0 := 16.0      # بداية المجرى داخل الصورة (بالنسبة لأصل الشريط)
	const X1 := 560.0     # نهايته
	var value := 0.0
	var rivals: Array = []
	var rival_colors: Array = []
	var gates: Array = []               # مواضع بوابات الإقصاء 0..1
	var player_icon: Texture2D = null   # وجه شخصية اللاعب (فارغ = فوكسي المرسوم)
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	func _draw() -> void:
		# الأصل (0,0) = (524,40) في المرجع
		draw_texture(BAR, Vector2.ZERO)
		var w := (X1 - X0) * clampf(value, 0.0, 1.0)
		if w > 1.0:
			draw_texture_rect(FILL, Rect2(X0, 11, w, 20), false)
		for g in gates:
			var gx := X0 + (X1 - X0) * float(g)
			draw_rect(Rect2(gx - 5.0, 1, 10, 40), Color("2a0010"))
			draw_rect(Rect2(gx - 3.0, 3, 6, 36), Color("8a93b8") if value > float(g) else Color("ff3a4a"))
		draw_texture(FLAG, Vector2(1092 - 524, 14 - 40))
		var px := X0 + w
		if player_icon != null:
			draw_texture_rect(player_icon, Rect2(px - 33.0, 15.0 - 33.0 + 3.0, 66, 66), false)
		else:
			draw_texture(MARK, Vector2(px - 56.0, 15.0 - 51.0 + 21.0 - 10.0))


var costumes := {}          # id -> الزي في هذا السباق
var root: Control
var progress_view: ProgressView
var time_label: Label
var coin_label: Label
var rank_label: Label
var coin_icon: Control
var countdown: Label
var toast: Label
var fps_label: Label
var banner: Label
var pause_btn: Button
var controls: TouchControls
var _toast_t := 0.0
var _banner_t := 0.0
var overlay: Control = null


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# صور العدّ والأدوات تبقى في الذاكرة: تحميلها من القرص عند أول ظهور كان يوقف العدّ التنازلي 25 مللي ثانية لكل رقم
	for k in FX:
		_keep.append(Loc.tex(FX[k]) if k == "انطلق!" else load(FX[k]))
	for k in ItemLogic.all_items():
		_keep.append(load("res://assets/ui/items/%s.webp" % k))
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()


const REF_W := 1672.0
const REF_H := 941.0
const T_LOGO := preload("res://assets/ui/hud/logo_small.png")
const T_TIMER := preload("res://assets/ui/hud/timer.png")
const T_LAP := preload("res://assets/ui/hud/lap_blank.png")
const T_PAUSE := preload("res://assets/ui/hud/pause.png")
const T_MEDAL := [preload("res://assets/ui/hud/medal1.png"), preload("res://assets/ui/hud/medal2.png"), preload("res://assets/ui/hud/medal3.png")]
const ROW0 := 162.0
const ROW_DY := 53.0

var left_root: Control
var rows_root: Control
var right_root: Control
var center_root: Control
var live_root: Control         # ما يتغير كل إطار أو يُلمس: المؤقت وزر الإيقاف
var _cache_vp: SubViewport
var _cache_view: Control
var _cache_hot := 0            # إطارات متتالية تُرسم فيها كاملة (نبضة المركز)
var _cache_n := 0
const CACHE_H := 0.47          # أعلى الشاشة فقط
var rank_num: Label
var rank_tot: Label
var lap_label: Label
var _rows: Array = []          # لكل مركز: {bg, hi, medal, num, face, name}
var _order_key := ""
var _bold: FontVariation
var _ital: FontVariation


func _b(l: Label) -> Label:
	## خط أثقل لأرقام/أسماء الواجهة (قريب من خط المرجع)
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = UiKit.font()
		_bold.variation_embolden = 0.85
	l.add_theme_font_override("font", _bold)
	return l


func _num(l: Label) -> Label:
	## أرقام مائلة وثقيلة كما في المرجع
	if _ital == null:
		_ital = FontVariation.new()
		_ital.base_font = UiKit.font()
		_ital.variation_embolden = 1.1
		_ital.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	l.add_theme_font_override("font", _ital)
	return l




## يضع النص بحيث يقع وسط الحروف المرئية نفسها عند cy. خط Cairo سطره أطول من أي إطار هنا (1.87 من الحجم)،
## فالتوسيط العادي كان يزيح كل رقم إلى أسفل خانته. up = ارتفاع وسط الحرف فوق السطر: 0.35 للأرقام، 0.27 للكلمات العربية.
func _seat(l: Label, x: float, w: float, cy: float, up := 0.35) -> void:
	var fs := l.get_theme_font_size("font_size")
	var f := l.get_theme_font("font")
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.size = Vector2(w, 0)
	l.position = Vector2(x, cy + up * fs - f.get_ascent(fs))


func _word_up() -> float:
	return 0.27 if Loc.lang == "ar" else 0.35


func _spr(parent: Control, tex: Texture2D, pos: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.position = pos
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _panel(parent: Control, r: Rect2, fill: Color, edge: Color, radius: int, bw := 0) -> Panel:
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


func _build() -> void:
	controls = TouchControls.new()
	root.add_child(controls)

	# ثلاث مجموعات مرجعية (يسار / وسط / يمين) تُقاس بارتفاع الشاشة وتلتصق بحوافها
	_cache_vp = SubViewport.new()      # كلها تُرسم في صورة واحدة تتجدد كل بضعة إطارات: كانت أكثر من 100 أمر رسم في كل إطار
	_cache_vp.transparent_bg = true
	_cache_vp.disable_3d = true
	_cache_vp.gui_disable_input = true
	_cache_vp.size_2d_override_stretch = true
	_cache_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(_cache_vp)
	_cache_view = Control.new()
	_cache_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := CanvasItemMaterial.new()
	pm.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_cache_view.material = pm
	_cache_view.draw.connect(_draw_cache)
	root.add_child(_cache_view)
	live_root = Control.new()
	live_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(live_root)
	left_root = Control.new()
	left_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cache_vp.add_child(left_root)
	center_root = Control.new()
	center_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cache_vp.add_child(center_root)
	right_root = Control.new()
	right_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cache_vp.add_child(right_root)

	# --- يسار: الشعار + المركز + لوحة الترتيب
	_spr(left_root, T_LOGO, Vector2(236, 0))
	rank_num = _num(UiKit.label("1", 112, Color("ffc928"), 16, HORIZONTAL_ALIGNMENT_RIGHT))
	rank_num.add_theme_color_override("font_outline_color", Color("5a2400"))
	left_root.add_child(rank_num)
	_seat(rank_num, 14, 100, 66)
	rank_tot = _num(UiKit.label("/%d" % RaceLogic.RACERS, 62, Color.WHITE, 10, HORIZONTAL_ALIGNMENT_LEFT))
	rank_tot.add_theme_color_override("font_outline_color", Color("3a2a10"))
	left_root.add_child(rank_tot)
	_seat(rank_tot, 120, 100, 80)
	# خمسة فأكثر: القائمة كلها أصغر قليلًا فتبقى في الزاوية ولا تنزل إلى وسط الشاشة
	var rk := 1.0 if RaceLogic.RACERS <= 4 else 0.80
	rows_root = Control.new()
	rows_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows_root.scale = Vector2(rk, rk)
	rows_root.position.y = (ROW0 - 34.0) * (1.0 - rk)
	left_root.add_child(rows_root)
	for p in range(RaceLogic.RACERS):
		_make_row(p)

	# --- وسط: شريط التقدم
	progress_view = ProgressView.new()
	progress_view.size = Vector2(640, 110)
	progress_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_root.add_child(progress_view)

	# --- يمين: المؤقت + اللفة + الإيقاف (+ عدّاد العملات)
	_spr(right_root, T_TIMER, Vector2(1236, 6))
	time_label = _num(UiKit.label("00:00.00", 44, Color.WHITE, 9))
	live_root.add_child(time_label)
	_seat(time_label, 1308, 206, 46)
	_spr(right_root, T_LAP, Vector2(1192, 80))      # ينتهي قبل الخريطة: كان علمه ورقمه تحتها
	var lap_word := UiKit.label(Loc.t("لفة"), 36, Color.WHITE, 7)
	right_root.add_child(lap_word)
	_seat(lap_word, 1206, 92, 118, _word_up())
	lap_label = _num(UiKit.label("1/1", 40, Color.WHITE, 8))
	right_root.add_child(lap_label)
	_seat(lap_label, 1298, 88, 118)
	_spr(right_root, T_PAUSE, Vector2(1546, 2))

	pause_btn = Button.new()
	pause_btn.flat = true
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.position = Vector2(1556, 12)
	pause_btn.size = Vector2(102, 96)
	pause_btn.pressed.connect(func(): pause_pressed.emit())
	live_root.add_child(pause_btn)

	# عدّاد العملات (غير موجود في المرجع لكنه ضروري للّعب): كبسولة بنفس الطراز تحت اللفة
	_panel(right_root, Rect2(1290, 156, 176, 46), Color(0.07, 0.1, 0.3, 0.92), Color("5aa0ff"), 23, 2)
	coin_icon = Control.new()
	coin_icon.size = Vector2(44, 44)
	coin_icon.position = Vector2(1290, 156)
	coin_icon.scale = Vector2(0.95, 0.95)
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_icon.draw.connect(func():
		coin_icon.draw_circle(Vector2(22, 24), 21, Color(0, 0, 0, 0.35))
		coin_icon.draw_circle(Vector2(22, 22), 20, Color("c77a08"))
		coin_icon.draw_circle(Vector2(22, 22), 17, Color("ffd23a"))
		coin_icon.draw_circle(Vector2(22, 22), 12, Color("ffb21a"))
		var star := PackedVector2Array()
		for k in range(10):
			var rr := 8.0 if k % 2 == 0 else 3.6
			var a := -PI * 0.5 + TAU * float(k) / 10.0
			star.append(Vector2(22 + cos(a) * rr, 22 + sin(a) * rr))
		coin_icon.draw_colored_polygon(star, Color("fff3a0")))
	right_root.add_child(coin_icon)
	coin_label = _num(UiKit.label("0", 32, Color("ffd23a"), 7))
	right_root.add_child(coin_label)
	_seat(coin_label, 1336, 124, 179)

	countdown = UiKit.label("", 180, Color("ffd23a"), 18)
	countdown.size = Vector2(900, 260)
	root.add_child(countdown)

	banner = UiKit.label("", 54, Color("7dffb0"), 10)
	banner.size = Vector2(800, 80)
	root.add_child(banner)

	toast = UiKit.label("", 28, Color.WHITE, 6)
	toast.size = Vector2(900, 50)
	toast.modulate.a = 0.0
	root.add_child(toast)

	fps_label = UiKit.label("", 17, Color("d8ffd0"), 4, HORIZONTAL_ALIGNMENT_LEFT)
	fps_label.size = Vector2(430, 120)
	fps_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	left_root.add_child(fps_label)
	fps_label.position = Vector2(14, rows_root.position.y + rk * (ROW0 + ROW_DY * RaceLogic.RACERS) - 14.0)


## الخريطة الصغيرة: تحت زر الإيقاف.
func set_map(d: TrackData, l: RaceLogic, icons: Array, colors: Array) -> void:
	var fr := _panel(right_root, Rect2(1470, 114, 192, 204), Color(0, 0, 0, 0), Color("5aa0ff"), 14, 6)
	var m := Minimap.new()
	m.position = Vector2(1476, 120)
	m.size = Vector2(180, 192)
	right_root.add_child(m)
	m.setup(d, l, icons, colors)
	right_root.move_child(m, fr.get_index())      # الإطار فوق الخريطة يخفي زواياها الحادة


func _make_row(p: int) -> void:
	var yc := ROW0 + ROW_DY * float(p)
	var row := {}
	row.bg = _panel(rows_root, Rect2(60, yc - 22, 176, 44), Color(0.08, 0.07, 0.18, 0.55), Color(0.5, 0.55, 0.8, 0.25), 20, 1)
	row.hi = _panel(rows_root, Rect2(11, yc - 25, 261, 50), Color("2a8cff"), Color.WHITE, 24, 3)
	row.hi.visible = false
	var shadow := row.hi.get_theme_stylebox("panel") as StyleBoxFlat
	shadow.shadow_color = Color(0.2, 0.6, 1.0, 0.55)
	shadow.shadow_size = 8
	row.medal = _spr(rows_root, T_MEDAL[p] if p < 3 else T_MEDAL[0], Vector2(8, yc - 30))
	row.medal.visible = p < 3
	# ميدالية عامة للمراكز ≥ 4 (دائرة رمادية برقم)
	var circ := Control.new()
	circ.position = Vector2(10, yc - 27)
	circ.size = Vector2(54, 54)
	circ.mouse_filter = Control.MOUSE_FILTER_IGNORE
	circ.draw.connect(func():
		circ.draw_circle(Vector2(27, 29), 26, Color(0, 0, 0, 0.35))
		circ.draw_circle(Vector2(27, 27), 25, Color("e8edf5"))
		circ.draw_circle(Vector2(27, 27), 22, Color("6b7388"))
		circ.draw_circle(Vector2(27, 25), 18, Color("858da3")))
	circ.visible = p >= 3
	rows_root.add_child(circ)
	row.circ = circ
	row.num = _b(UiKit.label(str(p + 1), 34, Color.WHITE, 7))
	row.num.visible = p >= 3
	rows_root.add_child(row.num)
	_seat(row.num, 10, 54, yc)
	var face := TextureRect.new()
	face.texture = load("res://assets/ui/hud/face_fox.png")
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	face.position = Vector2(68, yc - 29)
	face.size = Vector2(58, 58)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows_root.add_child(face)
	row.face = face
	row.name = _b(UiKit.label("", 30, Color.WHITE, 6))
	rows_root.add_child(row.name)
	_seat(row.name, 128, 106, yc, _word_up())
	_rows.append(row)


## order: قائمة {name, player, color} مرتَّبة من الأول إلى الأخير
func set_standings(order: Array) -> void:
	var key := ""
	for o in order:
		key += "%s|%s|%s|%s;" % [o.name, o.get("id", ""), o.player, o.get("out", false)]
	if key == _order_key:
		return
	_order_key = key
	for p in range(_rows.size()):
		var row: Dictionary = _rows[p]
		var vis := p < order.size()
		for k in ["bg", "face", "name"]:
			row[k].visible = vis
		if not vis:
			row.hi.visible = false
			row.medal.visible = false
			row.circ.visible = false
			row.num.visible = false
			continue
		var o: Dictionary = order[p]
		var me: bool = o.player
		row.name.text = o.name
		var fid: String = o.id if o.has("id") else Characters.id_from_short(o.name)
		row.face.texture = load("res://assets/ui/hud/face_fox.png") if fid == "fox" and int(costumes.get(fid, 0)) == 0 else Characters.face(fid, int(costumes.get(fid, 0)))
		row.face.size = Vector2(66, 66) if me else Vector2(58, 58)
		row.face.position = Vector2(62 if me else 66, ROW0 + ROW_DY * float(p) - (36 if me else 29))
		row.hi.visible = me
		row.bg.visible = not me
		var gone: bool = o.get("out", false)
		row.name.modulate = Color(1, 1, 1, 0.45) if gone else Color.WHITE
		row.face.modulate = Color(0.45, 0.45, 0.55, 0.8) if gone else Color.WHITE if me else Color(1, 1, 1, 0.95)
		# رقم المركز: ميدالية للثلاثة الأولى (إلا اللاعب فيُعرض رقمه على الأزرق)، ودائرة رمادية لغيرهم
		var medal_ok := p < 3 and not me
		row.medal.visible = medal_ok
		row.circ.visible = p >= 3 and not me
		row.num.visible = (p >= 3) or me
		row.num.add_theme_font_size_override("font_size", 38 if me else 34)
		_seat(row.num, 14 if me else 10, 54, ROW0 + ROW_DY * float(p))


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var s := vp.y / REF_H
	left_root.scale = Vector2(s, s)
	left_root.position = Vector2.ZERO
	right_root.scale = Vector2(s, s)
	right_root.position = Vector2(vp.x - REF_W * s, 0)
	center_root.scale = Vector2(s, s)
	center_root.position = Vector2((vp.x - REF_W * s) * 0.5 + 524.0 * s, 40.0 * s)
	live_root.scale = right_root.scale
	live_root.position = right_root.position
	var win := get_viewport() as Window
	var px := Vector2(win.size) if win else vp
	_cache_vp.size = Vector2i(int(px.x), int(px.y * CACHE_H))
	_cache_vp.size_2d_override = Vector2i(int(vp.x), int(vp.y * CACHE_H))
	_cache_view.queue_redraw()
	refresh_cache()
	countdown.position = Vector2((vp.x - 900.0) * 0.5, vp.y * 0.5 - 200)
	banner.position = Vector2((vp.x - 800.0) * 0.5, vp.y * 0.105)      # فوق لافتة المفترق لا خلفها
	toast.position = Vector2((vp.x - 900.0) * 0.5, vp.y * 0.18)


## يُستدعى كل إطار أثناء السباق.
func tick_cache() -> void:
	_cache_n += 1
	if _cache_hot > 0:
		_cache_hot -= 1
		if _cache_n % 2 == 0:
			refresh_cache()
	elif _cache_n >= 5:
		refresh_cache()


func refresh_cache() -> void:
	_cache_n = 0
	_cache_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## ثلاث قطع فقط (يسار، وسط، يمين): لا يُخلط الفراغ بينها على الشاشة.
func _draw_cache() -> void:
	var tex := _cache_vp.get_texture()
	var vp := get_viewport().get_visible_rect().size
	var k := Vector2(_cache_vp.size) / Vector2(_cache_vp.size_2d_override)
	var s := vp.y / REF_H
	var h := vp.y * CACHE_H
	for r in [Rect2(0, 0, 510.0 * s, h), Rect2(center_root.position.x - 30.0 * s, 0, 670.0 * s, 160.0 * s), Rect2(vp.x - 490.0 * s, 0, 490.0 * s, 330.0 * s)]:
		_cache_view.draw_texture_rect_region(tex, r, Rect2(r.position * k, r.size * k))


func set_rank(rank: int, total: int) -> void:
	rank_num.text = str(rank)
	rank_tot.text = "/%d" % total


func set_rivals(values: Array, colors: Array) -> void:
	progress_view.rivals = values
	progress_view.rival_colors = colors


func set_time(t: float) -> void:
	var m := int(t / 60.0)
	var s := fmod(t, 60.0)
	time_label.text = "%02d:%05.2f" % [m, s]


var _gap: Label


## الفرق عن طيف أفضل زمن: أخضر = أسبق منه.
func set_gap(g: float) -> void:
	if _gap == null:
		_gap = _num(UiKit.label("", 46, Color.WHITE, 9))
		live_root.add_child(_gap)
		_seat(_gap, 1066, 160, 46)
	_gap.visible = is_finite(g)
	if _gap.visible:
		_gap.text = "%s%.1f" % ["+" if g > 0.0 else "−", absf(g)]
		_gap.modulate = Color("ff9a8a") if g > 0.05 else Color("8dffb0")


# ------------------------------------------------------------------ الإقصاء
var _gp: Control                  # «البوابة 120 م · يبقى 5»
var _gp_l: Label
var _gp_box: StyleBoxFlat
var _edge: Panel                  # حافة حمراء حين تكون الأخير قرب البوابة
var _danger := false


## هدف مرحلة المغامرة: أيقونته ورقمه والنجوم التي بلغها حتى الآن.
var _gl: Control
var _gl_t: Label
var _gl_s: Array = []
var _gl_n := -1


func set_goal(k: String, text: String, n: int) -> void:
	if _gl == null:
		_gl = Control.new()
		_gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		live_root.add_child(_gl)
		_panel(_gl, Rect2(1150, 212, 308, 50), Color(0.05, 0.10, 0.42, 0.90), Color("ffd54a"), 25, 3)
		var ic := TextureRect.new()
		ic.texture = load({"coins": "res://assets/ui/rewards/coin.webp", "time": "res://assets/ui/hud/timer.png", "hits": "res://assets/ui/icon_punch.png"}.get(k, "res://assets/ui/hud/flag.png"))
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(1408, 216)
		ic.size = Vector2(42, 42)
		_gl.add_child(ic)
		_gl_t = _b(UiKit.label("", 26, Color.WHITE, 6))
		_gl.add_child(_gl_t)
		_seat(_gl_t, 1272, 132, 237, _word_up())
		for i in range(3):
			var st := TextureRect.new()
			st.texture = load("res://assets/ui/rewards/star.webp")
			st.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			st.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			st.position = Vector2(1158 + i * 37, 218)
			st.size = Vector2(38, 38)
			st.pivot_offset = st.size * 0.5
			_gl.add_child(st)
			_gl_s.append(st)
	if _gl_t.text != text:
		_gl_t.text = text
	if n != _gl_n:
		for i in range(3):
			_gl_s[i].modulate = Color.WHITE if i < n else Color(0.15, 0.18, 0.45, 0.9)
		if n > _gl_n and _gl_n >= 0 and k in ["coins", "hits"]:
			var t: TextureRect = _gl_s[n - 1]
			t.create_tween().tween_property(t, "scale", Vector2.ONE, 0.35).from(Vector2.ONE * 2.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			Snd.sfx("coin", -4.0, 1.2)
		_gl_n = n


func set_gate(d: float, left: int, danger: bool) -> void:
	if _gp == null:
		if d < 0.0:
			return
		_gp = Control.new()
		_gp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		live_root.add_child(_gp)
		var p := _panel(_gp, Rect2(1150, 212, 308, 50), Color(0.28, 0.02, 0.10, 0.92), Color("ff5a6a"), 25, 3)
		_gp_box = p.get_theme_stylebox("panel")
		_gp_l = _b(UiKit.label("", 28, Color.WHITE, 6))
		_gp.add_child(_gp_l)
		_seat(_gp_l, 1156, 296, 237, _word_up())
		_edge = Panel.new()
		_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = Color(1, 0.08, 0.12, 0.8)
		sb.set_border_width_all(26)
		sb.border_blend = true
		_edge.add_theme_stylebox_override("panel", sb)
		_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
		_edge.visible = false
		root.add_child(_edge)
		root.move_child(_edge, 0)
	_gp.visible = d >= 0.0
	_gp_l.text = Loc.t("البوابة %d م  •  يبقى %d") % [int(d), left]
	if danger != _danger:
		_danger = danger
		_gp_box.bg_color = Color("e01828") if danger else Color(0.28, 0.02, 0.10, 0.92)
		_edge.visible = danger
		if danger:
			show_banner(Loc.t("أنت الأخير! تجاوز أحدًا"), Color("ff6a5a"))


## شريط المشاهدة بعد الخروج: عبارات ترسلها إلى من ما زال يركض.
func show_spectate(words: Array, cb: Callable) -> void:
	controls.visible = false
	var vp := get_viewport().get_visible_rect().size
	var u := vp.y / 720.0
	var bar := Control.new()
	bar.scale = Vector2(u, u)
	bar.position = Vector2(vp.x * 0.5 - 430.0 * u, vp.y - 92.0 * u)
	root.add_child(bar)
	_panel(bar, Rect2(0, 0, 860, 80), Color(0.03, 0.07, 0.30, 0.86), Color("5aa0ff"), 34, 3)
	var t := UiKit.label(Loc.t("تشاهد السباق"), 26, Color("ffe45a"), 6)
	bar.add_child(t)
	UiKit.mid(t, Rect2(10, 0, 190, 80))
	for k in range(words.size()):
		var b := UiKit.button(words[k], UiKit.C_GOLD_TOP, UiKit.C_GOLD_BOT, Vector2(152, 60), 26)
		b.position = Vector2(208 + k * 161, 10)
		b.pressed.connect(cb.bind(k))
		bar.add_child(b)


func set_coins(n: int) -> void:
	coin_label.text = "%d" % n


const FX := {
	"3": "res://assets/ui/fx/cd_3.png", "2": "res://assets/ui/fx/cd_2.png", "1": "res://assets/ui/fx/cd_1.png",
	"انطلق!": "res://assets/ui/fx/cd_go.png", "خط النهاية!": "res://assets/ui/fx/finish.png",
}
var _fx: TextureRect
var _keep: Array = []


func _show_fx(key: String, height: float, hold: float) -> void:
	if _fx and is_instance_valid(_fx):
		_fx.queue_free()
	var vp := get_viewport().get_visible_rect().size
	var tex: Texture2D = Loc.tex(FX[key]) if key == "انطلق!" else load(FX[key])
	var sc := height / tex.get_size().y
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size = tex.get_size() * sc
	t.position = (vp - t.size) * 0.5 + Vector2(0, -vp.y * (0.17 if key != "خط النهاية!" else 0.05))
	t.pivot_offset = t.size * 0.5
	t.scale = Vector2.ONE * 1.4
	root.add_child(t)
	_fx = t
	var tw := create_tween().set_parallel(true)
	tw.tween_property(t, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var fade := create_tween()
	fade.tween_interval(hold)
	fade.tween_property(t, "modulate:a", 0.0, 0.35)
	fade.tween_callback(t.queue_free)


func show_countdown(text: String, color := Color("ffd23a")) -> void:
	if FX.has(text):
		_show_fx(text, get_viewport().get_visible_rect().size.y * 0.36, 0.55)
		return
	countdown.text = text
	countdown.add_theme_color_override("font_color", color)
	countdown.scale = Vector2.ONE * 1.5
	countdown.pivot_offset = countdown.size * 0.5
	countdown.modulate.a = 1.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(countdown, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(countdown, "modulate:a", 0.0, 0.5).set_delay(0.5)


func show_banner(text: String, color := Color("7dffb0")) -> void:
	if text == "خط النهاية!":
		if Loc.lang == "ar":
			_show_fx(text, get_viewport().get_visible_rect().size.y * 0.30, 0.9)
		else:      # لا صورة بهذه اللغة: نص مترجم
			show_countdown(Loc.t(text), Color("ffd23a"))
		var tw := create_tween()
		tw.tween_property(controls, "modulate:a", 0.0, 0.3)
		return
	if not _claim(text, 2):
		return
	banner.text = text
	banner.add_theme_font_size_override("font_size", 54 if text.length() < 26 else 42 if text.length() < 36 else 34)      # الجمل الطويلة في اللغات الأخرى لا تبلغ عداد العملات
	banner.add_theme_color_override("font_color", color)
	_banner_t = 0.9


## رسالة واحدة فقط على الشاشة: الأهم يزيح الأقل أهمية، ولا تتكرر الرسالة نفسها خلال ثوانٍ (كانت ثلاث طبقات تتراكب فوق المتسابق).
var _msg_p := 0
var _msg_until := 0
var _msg_seen := {}


func _claim(text: String, p: int) -> bool:
	var now := Time.get_ticks_msec()
	if now < _msg_until and p < _msg_p:
		return false
	if p < 3 and not text.contains("×") and not text.begins_with("+") and now - int(_msg_seen.get(text, -99999)) < (6000 if p == 1 else 2500):
		return false
	_msg_seen[text] = now
	_msg_p = p
	_msg_until = now + 800
	if _trick:
		_trick.visible = false
	if _imsg:
		_imsg.visible = false
	banner.text = ""
	_banner_t = 0.0
	return true


## إشارة قصيرة قرب اللاعب: إفلات، سحب هوائي، قفزة...
func show_trick(text: String, color := Color("ffe45a")) -> void:
	if not _claim(text, 1):
		return
	var vp := get_viewport().get_visible_rect().size
	if _trick_tw:
		_trick_tw.kill()
	if _trick == null:      # تسمية واحدة دائمة: إنشاء تسمية جديدة لكل رسالة يكلف 3–5 مللي ثانية، وتغيير نصها لا يكلف شيئًا
		_trick = UiKit.bold_label(text, int(vp.y * 0.050), color, Color("1a1040"), int(vp.y * 0.013))
		root.add_child(_trick)
	var l := _trick
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.visible = true
	l.modulate.a = 1.0
	l.size = Vector2(vp.x * 0.6, vp.y * 0.09)
	l.position = Vector2(vp.x * 0.2, vp.y * 0.125)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * 0.4
	_trick_tw = l.create_tween()
	_trick_tw.tween_property(l, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_trick_tw.tween_interval(0.45)
	_trick_tw.tween_property(l, "modulate:a", 0.0, 0.25)
	_trick_tw.parallel().tween_property(l, "position:y", vp.y * 0.09, 0.25)
	_trick_tw.tween_callback(l.hide)


var _trick_tw: Tween
var _imsg_tw: Tween
var _imsg_ic: TextureRect
var _imsg_lb: Label
var _trick: Label
var _route: Control
var _imsg: Control


## رسالة أداة مع أيقونتها أعلى منتصف الشاشة.
func show_item_msg(k: String, text: String, color: Color) -> void:
	if not _claim(text, 2):
		return
	var vp := get_viewport().get_visible_rect().size
	if _imsg_tw:
		_imsg_tw.kill()
	if _imsg == null:
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		_imsg_ic = TextureRect.new()
		_imsg_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_imsg_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_imsg_ic.custom_minimum_size = Vector2.ONE * vp.y * 0.11
		_imsg_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(_imsg_ic)
		_imsg_lb = UiKit.bold_label(text, int(vp.y * 0.050), color, Color("1a1040"), int(vp.y * 0.013))
		h.add_child(_imsg_lb)
		root.add_child(h)
		_imsg = h
	_imsg_ic.texture = load("res://assets/ui/items/%s.webp" % k)
	_imsg_lb.text = text
	_imsg_lb.add_theme_color_override("font_color", color)
	_imsg.visible = true
	_imsg.modulate.a = 1.0
	_imsg.size = Vector2(vp.x * 0.6, vp.y * 0.11)
	_imsg.position = Vector2(vp.x * 0.2, vp.y * 0.115)
	_imsg_tw = _imsg.create_tween()
	_imsg_tw.tween_interval(1.1)
	_imsg_tw.tween_property(_imsg, "modulate:a", 0.0, 0.3)
	_imsg_tw.tween_callback(_imsg.hide)


## لطخات على الشاشة حين يصاب اللاعب: [العدد، اللون، البقاء، التلاشي، الحجم].
const SPLATS := {
	"balloon": [11, Color(0.75, 0.92, 1.0, 0.75), 0.7, 0.8, 1.0], "bees": [4, Color(1, 1, 1, 0.9), 0.7, 0.8, 1.0],
	"melon": [12, Color(1.0, 0.22, 0.25, 0.80), 0.7, 0.9, 0.9], "snowball": [10, Color(1, 1, 1, 0.85), 0.6, 0.8, 0.9],
	"ash": [15, Color(0.30, 0.26, 0.28, 0.93), 1.7, 0.8, 1.75],
}


func splat(k: String) -> void:
	if not SPLATS.has(k):
		return
	var c: Array = SPLATS[k]
	var vp := get_viewport().get_visible_rect().size
	var g := Control.new()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(g)
	root.move_child(g, 0)
	for i in range(c[0]):
		var t := TextureRect.new()
		t.texture = AbilityFx.texture("soft") if k != "bees" else load("res://assets/ui/items/bees.webp")
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := vp.y * randf_range(0.16, 0.42) * float(c[4])
		t.size = Vector2(s, s * randf_range(0.8, 1.2))
		t.position = Vector2(randf_range(0.05, 0.85) * vp.x, randf_range(0.0, 0.75) * vp.y)
		if k == "ash":      # يغطي وسط الطريق أمامه، وتبقى الشخصية والأزرار ظاهرة
			t.position = Vector2((0.12 + 0.76 * (i % 5) / 4.0) * vp.x, (0.12 + 0.16 * (i / 5) + randf_range(-0.05, 0.05)) * vp.y) - t.size * 0.5
		t.modulate = c[1]
		g.add_child(t)
		var tw := t.create_tween()
		tw.tween_property(t, "position", t.position + (Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.2)) * vp if k == "bees" else Vector2(randf_range(-0.05, 0.05) * vp.x, 0.0) if k == "ash" else Vector2(0, vp.y * 0.22)), float(c[2]) + float(c[3]))
	var tg := g.create_tween()
	tg.tween_interval(c[2])
	tg.tween_property(g, "modulate:a", 0.0, c[3])
	tg.tween_callback(g.queue_free)


## لافتات المفترقات تُبنى مرة واحدة أثناء التحميل ثم تُظهر وتُخفى (بناؤها لحظة المفترق كان يوقف الإطار 11–18 مللي ثانية).
var _signs := {}
var _route_tw: Tween


func prepare_routes(list: Array) -> void:
	show_trick("+")
	show_item_msg("bubble", "+ ", Color.WHITE)
	_msg_until = 0
	_msg_p = 0
	_trick.visible = false
	_imsg.visible = false
	for e in list:
		_sign(e[0], e[1], e[2])


func _sign(name_: String, right: bool, golden: bool) -> PanelContainer:
	var key := "%s|%d|%d" % [name_, int(right), int(golden)]
	if _signs.has(key):
		return _signs[key]
	var vp := get_viewport().get_visible_rect().size
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("c98a00") if golden else Color(0.05, 0.12, 0.42, 0.88)
	sb.border_color = Color("fff2a0") if golden else Color("8fe4ff")
	sb.set_border_width_all(int(vp.y * 0.006))
	sb.set_corner_radius_all(int(vp.y * 0.03))
	sb.set_content_margin_all(vp.y * 0.014)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiKit.bold_label(name_, int(vp.y * 0.044), Color.WHITE, Color("1a1040"), int(vp.y * 0.010))
	var hb := HBoxContainer.new()
	hb.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", int(vp.y * 0.014))
	hb.add_child(l)
	var ar := _arrows(vp.y * 0.034, right)
	hb.add_child(ar)
	if not right:
		hb.move_child(ar, 0)
	if golden:
		var st := _star(vp.y * 0.040)
		hb.add_child(st)
		if right:
			hb.move_child(st, 0)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hb)
	if Settings.races_played < 10:
		var l2 := UiKit.bold_label(Loc.t("اذهب إلى حافة الطريق أو المس هنا" if Settings.lane_mode else "اسحب مرة أو المس هنا"), int(vp.y * 0.028), Color("fff2b0"), Color("1a1040"), int(vp.y * 0.007))
		vb.add_child(l2)
	p.add_child(vb)
	root.add_child(p)
	p.reset_size()
	p.visible = false
	p.set_meta("sb", sb)
	p.set_meta("col", [sb.bg_color, sb.border_color])
	_signs[key] = p
	return p


## سهمان مرسومان (رمز السهم غير موجود في خط اللعبة، فكان يُبحث عنه في خطوط الجهاز).
func _arrows(h: float, right: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(h * 1.9, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var y0 := (c.size.y - h) * 0.5
		for k in range(2):
			var x := k * h * 0.95
			var pts := PackedVector2Array([Vector2(x, y0), Vector2(x + h * 0.85, y0 + h * 0.5), Vector2(x, y0 + h)])
			if not right:
				pts = PackedVector2Array([Vector2(x + h * 0.85, y0), Vector2(x, y0 + h * 0.5), Vector2(x + h * 0.85, y0 + h)])
			c.draw_colored_polygon(pts, Color.WHITE)
			pts.append(pts[0])
			c.draw_polyline(pts, Color("1a1040"), h * 0.12, true))
	return c


func _star(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(h, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var pts := PackedVector2Array()
		for k in range(10):
			var a := -PI * 0.5 + TAU * k / 10.0
			pts.append(c.size * 0.5 + Vector2(cos(a), sin(a)) * h * (0.56 if k % 2 == 0 else 0.25))
		c.draw_colored_polygon(pts, Color("fff6b0")))
	return c


## لافتة المفترق على جهة الطريق البديل.
func show_route(name_: String, right: bool, golden: bool) -> void:
	hide_route()
	if _imsg:
		_imsg.visible = false
	var vp := get_viewport().get_visible_rect().size
	var p := _sign(name_, right, golden)
	_route = p
	_route_sb = p.get_meta("sb")
	_route_col = p.get_meta("col")
	unmark_route()
	p.visible = true
	p.scale = Vector2.ONE
	p.position = Vector2(vp.x * 0.70 - p.size.x * 0.5 if right else vp.x * 0.32 - p.size.x * 0.5, vp.y * 0.27)
	p.pivot_offset = p.size * 0.5
	controls.route_dir = 1 if right else -1
	controls.route_rect = Rect2(p.position, p.size).grow(vp.y * 0.03)
	_route_tw = p.create_tween()
	_route_tw.set_loops(12)
	_route_tw.tween_property(p, "scale", Vector2.ONE * 1.09, 0.22)
	_route_tw.tween_property(p, "scale", Vector2.ONE, 0.22)
	_route_tw.finished.connect(hide_route)


var _route_sb: StyleBoxFlat


## تأكيد الاختيار: أخضر = سيدخل الطريق، رمادي = باقٍ على الرئيسي.
func mark_route(take: bool) -> void:
	if _route == null or not is_instance_valid(_route):
		return
	_route_sb.bg_color = Color("1f9e3a") if take else Color(0.25, 0.27, 0.34, 0.75)
	_route_sb.border_color = Color("d8ffb0") if take else Color(0.6, 0.62, 0.7, 0.8)
	_route.modulate.a = 1.0 if take else 0.65


## خرج من المسار المؤدي إليه: تعود اللافتة إلى لونها.
func unmark_route() -> void:
	if _route == null or not is_instance_valid(_route):
		return
	_route_sb.bg_color = _route_col[0]
	_route_sb.border_color = _route_col[1]
	_route.modulate.a = 1.0


var _route_col := [Color.WHITE, Color.WHITE]


func hide_route() -> void:
	controls.route_dir = 0
	if _route_tw:
		_route_tw.kill()
		_route_tw = null
	if _route and is_instance_valid(_route):
		_route.visible = false
	_route = null


## نبضة رقم المركز عند التقدم أو التراجع.
func pulse_rank(up: bool) -> void:
	_cache_hot = 40
	rank_num.pivot_offset = rank_num.size * 0.5
	rank_num.scale = Vector2.ONE * (1.55 if up else 0.7)
	rank_num.modulate = Color("8dff7a") if up else Color("ff8a7a")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(rank_num, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(rank_num, "modulate", Color.WHITE, 0.6)


func show_toast(text: String) -> void:
	toast.text = text
	_toast_t = 2.6


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		toast.modulate.a = clampf(_toast_t * 2.0, 0.0, 1.0)
	if _banner_t > 0.0:
		_banner_t -= delta
		banner.modulate.a = clampf(_banner_t * 3.0, 0.0, 1.0)
	elif banner.text != "":
		banner.text = ""
	fps_label.visible = Settings.show_fps


# ------------------------------------------------------------------ نوافذ
func _clear_overlay() -> void:
	if overlay and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = null


func _make_overlay(title: String, w := 620.0, h := 470.0) -> Control:
	_clear_overlay()
	var vp := get_viewport().get_visible_rect().size
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.15, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var p := UiKit.panel(Vector2(w, h))
	p.position = (vp - p.size) * 0.5
	overlay.add_child(p)
	var t := UiKit.label(title, 44, Color("ffd23a"))
	t.size = Vector2(w, 70)
	t.position = Vector2(0, 16)
	p.add_child(t)
	root.add_child(overlay)
	overlay.set_meta("panel", p)
	return overlay


var player_id := "fox"


## شخصية اللاعب في الواجهة: علامة التقدم ونافذة الإيقاف
func set_player(id: String) -> void:
	player_id = id
	progress_view.player_icon = null if id == "fox" and int(costumes.get(id, 0)) == 0 else Characters.face(id, int(costumes.get(id, 0)))
	progress_view.queue_redraw()


func show_pause(online := false) -> void:
	# نافذة الإيقاف المؤقت بتصميم المرجع (صورة اللوحة + أزرار حقيقية شفافة فوقها)
	_clear_overlay()
	for m in [_fx, _trick, _imsg]:      # رقم العدّ أو رسالة متأخرة كانت تبقى فوق نافذة الإيقاف
		if m and is_instance_valid(m):
			m.visible = false
	var vp := get_viewport().get_visible_rect().size
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.z_index = 60      # مع الأصدقاء يستمر العد والرسائل خلف النافذة لا فوقها
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.15, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var tex: Texture2D = load("res://assets/ui/pause_panel.png")
	var ts := tex.get_size()
	var sc := minf((vp.y * 0.94) / ts.y, (vp.x * 0.9) / ts.x)
	var panel := Control.new()
	panel.size = ts
	panel.scale = Vector2(sc, sc)
	panel.position = (vp - ts * sc) * 0.5
	overlay.add_child(panel)
	var img := TextureRect.new()
	img.texture = tex
	img.size = ts
	img.stretch_mode = TextureRect.STRETCH_SCALE
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	img.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_child(img)
	if player_id != "fox":     # الرسم الأصلي يحوي فوكسي: نغطيه بشخصية اللاعب
		var cover := Panel.new()
		cover.position = Vector2(30, 166)
		cover.size = Vector2(330, 530)
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color("0b3fc4")
		cs.set_corner_radius_all(40)
		cover.add_theme_stylebox_override("panel", cs)
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(cover)
		var pt := TextureRect.new()
		pt.texture = Characters.look(player_id, int(costumes.get(player_id, 0)))
		pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pt.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pt.position = Vector2(34, 180)
		pt.size = Vector2(322, 500)
		pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(pt)
	var items := [
		[Rect2(370, 216, 532, 102), func(): resume_pressed.emit(), "متابعة"],
		[Rect2(370, 331, 532, 102), func(): restart_pressed.emit(), "إعادة السباق"],
		[Rect2(370, 447, 532, 102), func(): _open_settings(), "الإعدادات"],
		[Rect2(370, 561, 532, 102), func(): home_pressed.emit(), "الرئيسية" if not online else "مغادرة الغرفة"],
	]
	if online:      # السباق مع الأصدقاء لا يتوقف ولا يُعاد من هاتف واحد
		items.remove_at(1)
		var lock := Panel.new()
		lock.position = Vector2(370, 331)
		lock.size = Vector2(532, 102)
		var lb0 := StyleBoxFlat.new()
		lb0.bg_color = Color(0.03, 0.08, 0.36, 0.86)
		lb0.set_corner_radius_all(52)
		lock.add_theme_stylebox_override("panel", lb0)
		panel.add_child(lock)
		var lt := UiKit.label(Loc.t("السباق مستمر عند أصدقائك"), 32, Color("ffe45a"), 7)
		lt.position = lock.position
		lt.size = lock.size
		panel.add_child(lt)
	var title := UiKit.bold_label(Loc.t("متوقف مؤقتًا" if not online else "سباق الأصدقاء"), 50, Color.WHITE, Color("7a3000"), 9)
	title.position = Vector2(300, 84)
	title.size = Vector2(380, 90)
	panel.add_child(title)
	for it in items:
		var r: Rect2 = it[0]
		var hl := Panel.new()
		hl.position = r.position
		hl.size = r.size
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.22)
		sb.set_corner_radius_all(56)
		hl.add_theme_stylebox_override("panel", sb)
		hl.visible = false
		hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(hl)
		var b := Button.new()
		b.flat = true
		b.position = r.position
		b.size = r.size
		b.focus_mode = Control.FOCUS_NONE
		b.button_down.connect(func(): hl.visible = true)
		b.button_up.connect(func(): hl.visible = false)
		b.pressed.connect(it[1])
		panel.add_child(b)
		var lb := UiKit.bold_label(Loc.t(it[2]), 45, Color.WHITE, Color("12205a"), 9)
		lb.position = Vector2(r.position.x + 140, r.position.y)
		lb.size = Vector2(300, r.size.y)
		panel.add_child(lb)
	root.add_child(overlay)


func _open_settings() -> void:
	var card := overlay      # بطاقة الإيقاف تختفي ما دامت الإعدادات مفتوحة
	if card:
		card.visible = false
	var sp := SettingsPanel.new()
	sp.z_index = 61
	root.add_child(sp)
	sp.closed.connect(func():
		settings_closed.emit()
		if is_instance_valid(card) and card == overlay:
			card.visible = true)


func hide_overlay() -> void:
	_clear_overlay()


func show_result(r: Dictionary) -> void:
	_clear_overlay()
	var scr := ResultsScreen.new()
	scr.data = r
	scr.process_mode = Node.PROCESS_MODE_ALWAYS
	scr.restart_pressed.connect(func(): restart_pressed.emit())
	scr.home_pressed.connect(func(): home_pressed.emit())
	scr.next_pressed.connect(func(): next_pressed.emit())
	scr.replay_pressed.connect(func(): replay_pressed.emit())
	overlay = scr
	root.add_child(scr)


static func _fmt(t: float) -> String:
	return "%02d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]


# ------------------------------------------------------------------ سهم الإرشاد للمبتدئين
var _swipe: Control
var _swipe_dir := 0
var _swipe_t := 0.0


## سهم كبير فوق المتسابق: 1 اسحب لأعلى (قفز)، -1 لأسفل (انزلاق)، 0 إخفاء. at موضع رأسه على الشاشة.
func swipe_hint(dir: int, at: Vector2, delta: float) -> void:
	if _swipe == null:
		if dir == 0:
			return
		_swipe = Control.new()
		_swipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(_swipe)
		root.move_child(_swipe, 0)
		for k in range(2):
			var pts := PackedVector2Array([Vector2(-46, 14), Vector2(0, -30), Vector2(46, 14), Vector2(46, 36), Vector2(0, -8), Vector2(-46, 36)])
			var bg := Polygon2D.new()
			var big := PackedVector2Array()
			for p in Geometry2D.offset_polygon(pts, 7.0, Geometry2D.JOIN_ROUND)[0]:
				big.append(p)
			bg.polygon = big
			bg.color = Color("0a1a5a")
			var ar := Polygon2D.new()
			ar.polygon = pts
			ar.color = Color("ffe23a")
			bg.add_child(ar)
			_swipe.add_child(bg)
	if dir != 0:
		_swipe_dir = dir
	_swipe_t += delta
	_swipe.modulate.a = move_toward(_swipe.modulate.a, 1.0 if dir != 0 else 0.0, delta * 7.0)
	_swipe.visible = _swipe.modulate.a > 0.01
	if not _swipe.visible:
		return
	var u := get_viewport().get_visible_rect().size.y / 720.0
	_swipe.scale = Vector2(u, u * float(_swipe_dir)) * 1.3
	_swipe.position = at
	for k in range(2):
		var ph := fmod(_swipe_t * 2.2 + 0.35 * k, 1.0)
		var c := _swipe.get_child(k) as Node2D
		c.position.y = 20.0 - ph * 58.0 - 34.0 * k * 0.0
		c.modulate.a = sin(ph * PI)


# ------------------------------------------------------------------ إنذار المطارد
var _chs: Control
var _chs_face: TextureRect
var _chs_ring: Panel
var _chs_glow: TextureRect
var _chs_id := ""
var _chs_t := 0.0
var _chs_x := 0.0


## وجه من يطاردك أسفل الشاشة داخل حلقة حمراء تنبض أسرع كلما اقترب. lv: 0..1 القرب، 2 لكمته بدأت. side: جهته.
func set_chaser(id: String, costume: int, lv: float, side: float, delta: float) -> void:
	if _chs == null:
		if id == "":
			return
		_chs = Control.new()
		_chs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(_chs)
		root.move_child(_chs, 0)
		_chs.modulate.a = 0.0
		_chs_glow = TextureRect.new()
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 0.1, 0.1, 0.62), Color(1, 0.1, 0.1, 0.0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 128
		gt.height = 64
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 1.0)
		gt.fill_to = Vector2(1.0, 1.0)
		_chs_glow.texture = gt
		_chs_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_chs_glow.position = Vector2(-330, -110)
		_chs_glow.size = Vector2(660, 172)
		_chs_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_chs.add_child(_chs_glow)
		var hold := Control.new()
		hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_chs.add_child(hold)
		_chs_ring = _panel(hold, Rect2(-46, -46, 92, 92), Color("3a0a1a"), Color("ff3a2a"), 46, 7)
		_chs_face = TextureRect.new()
		_chs_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_chs_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_chs_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_chs_face.position = Vector2(-37, -37)
		_chs_face.size = Vector2(74, 74)
		_chs_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hold.add_child(_chs_face)
		var ex := _panel(hold, Rect2(22, -56, 40, 40), Color("ff2a1a"), Color.WHITE, 20, 4)
		var l := UiKit.bold_label("!", 32, Color.WHITE, Color("7a0a00"), 4)
		ex.add_child(l)
		UiKit.mid(l, Rect2(0, 0, 40, 40))
	if id != "" and id != _chs_id:
		_chs_id = id
		_chs_face.texture = Characters.face(id, costume)
	_chs.modulate.a = move_toward(_chs.modulate.a, 1.0 if id != "" else 0.0, delta * 6.0)
	_chs.visible = _chs.modulate.a > 0.01
	if not _chs.visible:
		_chs_x = 0.0
		return
	_chs_t += delta * lerpf(5.0, 13.0, clampf(lv, 0.0, 1.0))
	_chs_x = lerpf(_chs_x, side, 1.0 - exp(-6.0 * delta))
	var vp := get_viewport().get_visible_rect().size
	var u := vp.y / 720.0
	_chs.scale = Vector2(u, u)
	_chs.position = Vector2(vp.x * 0.5 + _chs_x * 120.0 * u, vp.y - 62.0 * u)
	var beat := 0.5 + 0.5 * sin(_chs_t)
	_chs.get_child(1).scale = Vector2.ONE * (0.92 + 0.10 * beat + (0.22 if lv > 1.5 else 0.0))
	_chs_glow.modulate.a = (0.35 + 0.35 * beat) * (1.4 if lv > 1.5 else 1.0)
