class_name ControlPick
extends Control
## «كيف تريد أن تقود؟» تظهر مرة قبل أول سباق: ثلاث بطاقات متحركة تشرح نفسها، ولمسة واحدة تختار.

signal chosen

const CARDS := [
	["لمس الجانبين", "المس يمين الشاشة أو يسارها ليميل، وارفع إصبعك ليثبت", "اسحب لأعلى للقفز، ولأسفل للانزلاق"],
	["إبهام واحد", "حرّك إبهامك الأيسر قليلًا، ويميل المتسابق بقدر حركتك", "المس اليمين للقفز، واسحب لأسفل للانزلاق"],
	["إمالة الهاتف", "أمل الهاتف يمينًا ويسارًا كأنه مقود", "المس الشاشة للقفز، واسحب لأسفل للانزلاق"],
]
const EDGE := [Color("ffd23a"), Color("4fa8ff"), Color("b98cff")]

var _t := 0.0
var _face: Texture2D
var _cards: Array[Rect2] = []
var _sel := -1
var _sel_t := 0.0
var _u := 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_face = load("res://assets/ui/hud/face_fox.png")
	var vp := get_viewport_rect().size
	size = vp
	_u = vp.y / 720.0
	var w := minf(vp.x * 0.29, 470.0 * _u)
	var gap := minf((vp.x - w * 3.0) / 4.0, 46.0 * _u)
	var x0 := (vp.x - w * 3.0 - gap * 2.0) * 0.5
	var head := UiKit.bold_label(Loc.t("كيف تريد أن تقود؟"), int(50 * _u), Color.WHITE, Color("0a1a5a"), int(9 * _u))
	_place(head, Rect2(0, 22 * _u, vp.x, 76 * _u))
	for i in range(3):
		var k := 2 - i if Loc.rtl() else i      # الأولى حيث تبدأ القراءة
		var r := Rect2(x0 + k * (w + gap), 112 * _u, w, 506 * _u)
		_cards.append(r)
		_place(UiKit.bold_label(Loc.t(CARDS[i][0]), int(37 * _u), Color.WHITE, Color("0a1a5a"), int(7 * _u)), Rect2(r.position.x, r.position.y + 268 * _u, w, 58 * _u))
		for q in range(2):
			var l := UiKit.label(Loc.t(CARDS[i][1 + q]), int((24 if q == 0 else 22) * _u), Color.WHITE if q == 0 else Color("c4dcff"), int(4 * _u))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_constant_override("line_spacing", int(-5 * _u))
			_place(l, Rect2(r.position.x + 20 * _u, r.position.y + (332 + q * 84) * _u, w - 40 * _u, 84 * _u))
		if i == 0:
			_place(UiKit.bold_label(Loc.t("الأسهل"), int(24 * _u), Color("3a1a00"), Color("fff0a0"), int(3 * _u)), Rect2(r.position.x + w * 0.5 - 80 * _u, r.position.y - 23 * _u, 160 * _u, 44 * _u))
	_place(UiKit.label(Loc.t("يمكنك تغييرها في أي وقت من الإعدادات، حتى أثناء السباق"), int(24 * _u), Color("cfe0ff"), int(5 * _u)), Rect2(0, 640 * _u, vp.x, 50 * _u))


func _place(l: Label, r: Rect2) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = r.position
	l.size = r.size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)


func _gui_input(e: InputEvent) -> void:
	if _sel >= 0 or not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	for i in range(_cards.size()):
		if _cards[i].grow(10 * _u).has_point(e.position):
			pick(i)
			return


func pick(i: int) -> void:
	_sel = i
	Snd.sfx("click", 0.0, 1.2)
	Settings.control = i
	Settings.control_set = true
	Settings.save_settings()
	get_tree().create_timer(0.38).timeout.connect(func(): chosen.emit())


func _process(delta: float) -> void:
	_t += delta
	if _sel >= 0:
		_sel_t += delta
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vp.x, 0), vp, Vector2(0, vp.y)]), PackedColorArray([Color("16328f"), Color("16328f"), Color("060b30"), Color("060b30")]))
	for i in range(9):      # خطوط سرعة خافتة
		var x := fposmod(i * 0.137 + _t * 0.02, 1.2) * vp.x - vp.x * 0.1
		draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 60 * _u, 0), Vector2(x - 130 * _u, vp.y), Vector2(x - 190 * _u, vp.y)]), PackedColorArray([Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)]))
	for i in range(3):
		var r := _cards[i]
		var on := _sel == i
		if on:
			r = r.grow(8.0 * _u * sin(minf(_sel_t / 0.3, 1.0) * PI))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("12307e") if not on else Color("1d56c8")
		sb.border_color = EDGE[i]
		sb.set_border_width_all(int((5 if i == 0 or on else 3) * _u))
		sb.set_corner_radius_all(int(30 * _u))
		sb.shadow_color = Color(0, 0, 0.1, 0.45)
		sb.shadow_size = int(14 * _u)
		sb.anti_aliasing = true
		draw_style_box(sb, r)
		_phone(i, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 142 * _u), r.size.x * 0.76)
	var b := _cards[0]
	var tag := StyleBoxFlat.new()
	tag.bg_color = Color("ffd23a")
	tag.border_color = Color.WHITE
	tag.set_border_width_all(int(3 * _u))
	tag.set_corner_radius_all(int(22 * _u))
	draw_style_box(tag, Rect2(b.position.x + b.size.x * 0.5 - 80 * _u, b.position.y - 23 * _u, 160 * _u, 46 * _u))


## هاتف صغير فيه طريق ومتسابق، والحركة المطلوبة تظهر عليه.
func _phone(i: int, c: Vector2, w: float) -> void:
	var h := w * 0.52
	var ph := fposmod(_t * 0.36 + 0.04, 1.0)
	# يمين، توقف، يسار، توقف
	var hold := 0.0
	if ph > 0.08 and ph < 0.32:
		hold = 1.0
	elif ph > 0.55 and ph < 0.79:
		hold = -1.0
	var x := 0.0
	if ph < 0.32:
		x = lerpf(-0.62, 0.62, smoothstep(0.08, 0.34, ph))
	elif ph < 0.55:
		x = 0.62
	else:
		x = lerpf(0.62, -0.62, smoothstep(0.55, 0.81, ph))
	var ease := 0.0
	if ph < 0.44:
		ease = smoothstep(0.06, 0.13, ph) * (1.0 - smoothstep(0.29, 0.38, ph))
	else:
		ease = -smoothstep(0.53, 0.60, ph) * (1.0 - smoothstep(0.76, 0.85, ph))
	var rot := ease * 0.24 if i == 2 else 0.0
	draw_set_transform(c, rot, Vector2.ONE)
	var body := StyleBoxFlat.new()
	body.bg_color = Color("0a0f22")
	body.border_color = Color("e8efff")
	body.set_border_width_all(int(4 * _u))
	body.set_corner_radius_all(int(20 * _u))
	body.anti_aliasing = true
	draw_style_box(body, Rect2(-w * 0.5, -h * 0.5, w, h))
	var sw := w * 0.5 - 13 * _u
	var sh := h * 0.5 - 11 * _u
	draw_polygon(PackedVector2Array([Vector2(-sw, -sh), Vector2(sw, -sh), Vector2(sw, -sh * 0.25), Vector2(-sw, -sh * 0.25)]), PackedColorArray([Color("4db4ff"), Color("4db4ff"), Color("c8ecff"), Color("c8ecff")]))
	draw_rect(Rect2(-sw, -sh * 0.25, sw * 2.0, sh * 1.25), Color("5cc25a"))
	var far := -sh * 0.25
	var lane := func(q: float, d: float) -> Vector2:      # q عرض الطريق (-1..1)، d من الأفق (0) إلى القدمين (1)
		return Vector2(lerpf(q * sw * 0.10, q * sw * 0.72, d) - x * sw * 0.20 * d, lerpf(far, sh, d))
	draw_colored_polygon(PackedVector2Array([lane.call(-1.0, 0.0), lane.call(1.0, 0.0), lane.call(1.0, 1.0), lane.call(-1.0, 1.0)]), Color("e8b060"))
	for sd in [-1.0, 1.0]:
		draw_line(lane.call(sd, 0.0), lane.call(sd, 1.0), Color.WHITE, 4 * _u, true)
	for k in range(5):
		var d0 := pow(fposmod(k * 0.2 + _t * 0.7, 1.0), 2.0)
		var d1 := minf(d0 + 0.05 + d0 * 0.12, 1.0)
		draw_line(lane.call(0.0, d0), lane.call(0.0, d1), Color(1, 1, 1, 0.75), (1.0 + 5.0 * d0) * _u, true)
	var p: Vector2 = lane.call(x, 0.60)
	var fs := h * 0.34
	draw_set_transform(c + p.rotated(rot), rot - ease * 0.14, Vector2.ONE)
	draw_set_transform(c + (p + Vector2(0, fs * 0.42)).rotated(rot), rot, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, fs * 0.40, Color(0, 0, 0, 0.28))
	draw_set_transform(c + p.rotated(rot), rot - ease * 0.14, Vector2.ONE)
	draw_texture_rect(_face, Rect2(-fs * 0.5, -fs * 0.56 - absf(sin(_t * 9.0)) * 4.0 * _u, fs, fs), false)
	draw_set_transform(c, rot, Vector2.ONE)
	match i:
		0:
			if hold != 0.0:
				var gx := sw * hold
				var g2 := gx - hold * sw * 0.42
				draw_polygon(PackedVector2Array([Vector2(gx, -sh), Vector2(g2, -sh), Vector2(g2, sh), Vector2(gx, sh)]), PackedColorArray([Color(1.0, 0.85, 0.25, 0.75), Color(1.0, 0.85, 0.25, 0.0), Color(1.0, 0.85, 0.25, 0.0), Color(1.0, 0.85, 0.25, 0.75)]))
			for sd in [-1.0, 1.0]:
				_thumb(Vector2(sd * sw * 0.90, sh * 0.62), hold == sd, sd)
		1:
			var a := Vector2(-sw * 0.70, sh * 0.48)
			draw_circle(a, h * 0.20, Color(0.02, 0.05, 0.2, 0.35))
			draw_arc(a, h * 0.20, 0.0, TAU, 40, Color(1, 1, 1, 0.8), 3 * _u, true)
			_thumb(a + Vector2(ease * h * 0.16, 0), true, -1.0)
		2:
			draw_set_transform(c, 0.0, Vector2.ONE)
			var rr := w * 0.56
			for sd in [-1.0, 1.0]:
				var lit := clampf(ease * sd, 0.0, 1.0)
				var a0 := -0.34 if sd > 0.0 else PI + 0.34
				var a1 := 0.30 if sd > 0.0 else PI - 0.30
				var col := Color(1.0, 0.82, 0.25, 0.35 + 0.65 * lit)
				draw_arc(Vector2.ZERO, rr, minf(a0, a1), maxf(a0, a1), 20, col, 6 * _u, true)
				var tip := Vector2(cos(a1), sin(a1)) * rr
				var dir: Vector2 = Vector2(-sin(a1), cos(a1)) * sd
				var nrm := Vector2(cos(a1), sin(a1))
				draw_colored_polygon(PackedVector2Array([tip + dir * 15 * _u, tip + nrm * 11 * _u, tip - nrm * 11 * _u]), col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _thumb(p: Vector2, down: bool, sd: float) -> void:
	var k := 1.0 if down else 0.82
	if down:
		var u := fposmod(_t * 1.6, 1.0)
		draw_arc(p, (16 + 26 * u) * _u, 0.0, TAU, 32, Color(1, 1, 1, 0.8 * (1.0 - u)), 4 * _u, true)
	var col := Color("ffd9b0") if down else Color("ffd9b0", 0.78)
	var o := Vector2(sd * 13 * _u, 26 * _u)
	draw_line(p + o * 1.5, p, Color("7a3a10"), 35 * _u * k, true)
	draw_circle(p, 17.5 * _u * k, Color("7a3a10"))
	draw_line(p + o * 1.5, p, col, 28 * _u * k, true)
	draw_circle(p, 14 * _u * k, col)
	draw_circle(p + Vector2(-sd * 2, -3) * _u, 7.5 * _u * k, Color("fff1e0"))
