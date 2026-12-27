class_name Coach
extends Control
## مدرّب السباق الأول: يبطئ الزمن لحظة كل درس ويريك الحركة بإصبع متحرك، ويتابع فور أن تنفذها.

signal skipped

const LESSONS := {
	"steer": ["اسحب إصبعك يمينًا ويسارًا للتوجيه", "h"],
	"jump": ["اسحب لأعلى لتقفز فوق العائق", "up"],
	"slide": ["اسحب لأسفل لتنزلق تحت الحاجز", "down"],
	"route": ["مفترق طرق: سحبة واحدة تختار طريقك", "side"],
	"item": ["التقطت أداة! المس زرها لاستعمالها", "item"],
	"special": ["القدرة الخاصة جاهزة: المس البرق", "special"],
	"punch": ["منافس قريب: الكمه", "punch"],
}

var runner: Runner
var logic: RaceLogic
var data: TrackData
var controls: TouchControls
var done := {}
var cur := ""
var slow := 1.0                   # يقرؤه Race ويضرب به الزمن
var _t := 0.0
var _side := 1.0
var _x0 := 0.0
var _ok_t := 0.0
var _label: Label
var _skip: Button
var _wait := 0.0
var _tw := 400.0
var _sb := StyleBoxFlat.new()


func setup(r: Runner, l: RaceLogic, d: TrackData, c: TouchControls) -> void:
	runner = r
	logic = l
	data = d
	controls = c
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sb.bg_color = Color(0.03, 0.06, 0.22, 0.72)
	_sb.border_color = Color(0.45, 0.70, 1.0, 0.85)
	_sb.set_border_width_all(3)
	_sb.set_corner_radius_all(26)
	_label = UiKit.label("", 34, Color.WHITE, 9)
	add_child(_label)
	_skip = UiKit.button(Loc.t("تخطّي التدريب"), Color("4a6ad8"), Color("2a3f9a"), Vector2(230, 58), 26)
	_skip.pressed.connect(func(): skipped.emit())
	add_child(_skip)
	runner.jumped.connect(func(): _finish("jump"))
	runner.slid.connect(func(): _finish("slide"))
	runner.route_picked.connect(func(_i, _t2): _finish("route"))
	runner.rerouted.connect(func(_k, _d): _finish("route"))
	runner.dashed.connect(func(): _finish("special"))
	runner.punch_started.connect(func(): _finish("punch"))


func _finish(k: String) -> void:
	if cur == k:
		done[k] = true
		cur = ""
		_ok_t = 0.9
		_say(Loc.t("أحسنت!"))
		Snd.sfx("near", -4.0, 1.2)


func _say(t: String) -> void:
	_label.text = t
	var room := get_viewport_rect().size.x - 700.0
	var fs := 34
	_tw = UiKit.font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if _tw > room:
		fs = int(fs * room / _tw)
		_tw = room
	_label.add_theme_font_size_override("font_size", fs)


func _start(k: String) -> void:
	cur = k
	_t = 0.0
	_x0 = runner.x
	var tap_jump := runner.lanes and controls.scheme in [TouchControls.THUMB, TouchControls.TILT]
	_say(Loc.t(["اضغط على يمين الشاشة أو يسارها ليميل المتسابق", "ضع إبهامك الأيسر وحرّكه يمينًا ويسارًا", "أمل الهاتف يمينًا ويسارًا", "المتسابق يتبع إصبعك: اسحب يمينًا أو يسارًا"][controls.scheme] if k == "steer" and runner.lanes else ("المس الشاشة لتقفز" if controls.scheme == TouchControls.TILT else "المس يمين الشاشة لتقفز") if k == "jump" and tap_jump else "مفترق: اذهب إلى حافة الطريق لتدخل الطريق الجديد" if k == "route" and runner.lanes else LESSONS[k][0]))


## العائق القادم الذي يتطلب قفزًا أو انزلاقًا على خط اللاعب.
func _ahead(types: Array, near: float) -> bool:
	for o in data.obstacles:
		var ds := float(o.s) - runner.s
		if o.alive and o.type in types and ds > 1.5 and ds < near and runner.x > float(o.x0) - 0.5 and runner.x < float(o.x1) + 0.5:
			return true
	return false


func step(delta: float) -> void:
	_t += delta
	_ok_t = maxf(_ok_t - delta, 0.0)
	_wait = maxf(_wait - delta, 0.0)
	var sz := get_viewport_rect().size
	var pr := _panel_rect()
	_label.size = pr.size
	_label.position = pr.position
	_label.visible = cur != "" or _ok_t > 0.0
	_label.modulate = Color("8dff9a") if cur == "" else Color.WHITE
	_skip.position = Vector2(20, sz.y - 74)
	var want := 1.0
	if cur == "" and _ok_t <= 0.0 and runner.state in [Runner.State.RUN, Runner.State.SLIDE]:
		var ch := data.choice_at(runner.s)
		if not done.has("steer") and runner.time > 0.8:
			_start("steer")
		elif not done.has("route") and ch >= 0 and runner.s < float(data.choices[ch].s0) - 6.0:
			_side = float(data.choices[ch].sg)
			_start("route")
		elif not done.has("jump") and _ahead(["log", "crate"], 13.0):
			_start("jump")
		elif not done.has("slide") and _ahead(["vine"], 13.0):
			_start("slide")
		elif not done.has("item") and runner.item != "":
			_start("item")
		elif not done.has("special") and done.has("jump") and runner.dash_ready() and runner.time > 9.0:
			_start("special")
		elif not done.has("punch") and done.has("steer") and logic.punch_target(logic.player) != Vector2.ZERO and runner.punch_ready():
			_start("punch")
	match cur:
		"steer":
			want = 1.0
			if runner.lanes and absf(runner.x - _x0) > 1.6:
				_finish("steer")
			elif absf(runner.input.steer) > 0.35:
				_wait += delta * 2.0
			if _wait > 0.35 or _t > 7.0:
				_finish("steer")
		"route":
			want = 0.75
			if runner.s >= float(data.branches[0].s0) + 24.0 and runner.s < TrackData.BR:
				_finish("route")
		"jump":
			want = 0.40
			if not _ahead(["log", "crate"], 14.5):      # تفاداه جانبيًا أو اصطدم: نعيد الدرس عند التالي
				cur = ""
		"slide":
			want = 0.40
			if not _ahead(["vine"], 14.5):
				cur = ""
		"item":
			want = 0.75
			if runner.item == "":
				_finish("item")
		"special":
			want = 0.75
			if _t > 5.0:
				_finish("special")
		"punch":
			want = 0.75
			if _t > 3.0 or logic.punch_target(logic.player) == Vector2.ZERO:
				cur = ""
				done["punch"] = true
	slow = lerpf(slow, want, 1.0 - exp(-delta * 14.0))
	queue_redraw()


## أسفل الوسط: بعيدًا عن لافتة المفترق ورسائل السباق وأزرار اللكم.
func _panel_rect() -> Rect2:
	var sz := get_viewport_rect().size
	# بعرض النص نفسه، بين زر التخطي وزر القدرة
	var w := clampf(_tw + 80.0, 320.0, sz.x - 640.0)
	return Rect2((270.0 + sz.x - 370.0) * 0.5 - w * 0.5, sz.y * 0.855, w, 76)


func _draw() -> void:
	if cur == "":
		return
	var sz := get_viewport_rect().size
	var kind: String = LESSONS[cur][1]
	var u := fposmod(_t * 0.85, 1.0)
	var e := smoothstep(0.08, 0.62, u)
	var a := smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.78, 1.0, u))
	var c := Vector2(sz.x * 0.33, sz.y * 0.56)
	if _label.visible:
		var r := _panel_rect()
		draw_style_box(_sb, r)
	if kind in ["item", "special", "punch"]:
		var defs := controls._btn_defs()
		if defs.has(kind):
			var b: Dictionary = defs[kind]
			var k := 0.5 + 0.5 * sin(_t * 7.0)
			draw_arc(b.c, float(b.r) + 10.0 + 12.0 * k, 0.0, TAU, 56, Color(1.0, 0.86, 0.25, 0.95), 7.0, true)
			_hand(b.c + Vector2(-10, 26 + 16.0 * k), 1.0)
		return
	var from := c
	var to := c
	if kind == "h" and controls.scheme != TouchControls.FOLLOW:
		_draw_drive(sz)
		return
	if kind == "up" and controls.scheme in [TouchControls.THUMB, TouchControls.TILT]:
		var at := Vector2(sz.x * (0.70 if controls.scheme == TouchControls.THUMB else 0.5), sz.y * 0.52)
		var tk := fposmod(_t * 1.5, 1.0)
		draw_arc(at, 24.0 + 60.0 * tk, 0.0, TAU, 48, Color(1.0, 0.88, 0.30, 1.0 - tk), 8.0, true)
		_hand(at + Vector2(0, 10.0 * sin(_t * 9.4)), 1.0)
		return
	match kind:
		"h":
			var q := sin(_t * 3.2)
			draw_line(c + Vector2(-150, 0), c + Vector2(150, 0), Color(1, 1, 1, 0.35), 10.0, true)
			_tip(c + Vector2(172, 0), Vector2.RIGHT, 0.9)
			_tip(c + Vector2(-172, 0), Vector2.LEFT, 0.9)
			_hand(c + Vector2(q * 140.0, 8), 1.0)
			return
		"up":
			from = c + Vector2(0, 120)
			to = c + Vector2(0, -120)
		"down":
			from = c + Vector2(0, -120)
			to = c + Vector2(0, 120)
		"side":
			from = c + Vector2(-130.0 * _side, 0)
			to = c + Vector2(130.0 * _side, 0)
	draw_line(from, from.lerp(to, e), Color(1.0, 0.88, 0.30, 0.75 * a), 14.0, true)
	_tip(to, (to - from).normalized(), 0.35 + 0.6 * e)
	_hand(from.lerp(to, e) + Vector2(0, 8), a)


## درس القيادة بحسب الطريقة المختارة.
func _draw_drive(sz: Vector2) -> void:
	var q := sin(_t * 2.6)
	var sd := signf(q)
	var k := smoothstep(0.15, 0.6, absf(q))
	match controls.scheme:
		TouchControls.SIDES:
			var x0 := sz.x if sd > 0.0 else 0.0
			var x1 := x0 - sd * sz.x * 0.20
			var a := Color(1.0, 0.86, 0.30, 0.50 * k)
			var b := Color(1.0, 0.86, 0.30, 0.0)
			draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, sz.y), Vector2(x0, sz.y)]), PackedColorArray([a, b, b, a]))
			var p := Vector2(sz.x * (0.86 if sd > 0.0 else 0.14), sz.y * 0.50)
			draw_arc(p, 30.0 + 26.0 * k, 0.0, TAU, 48, Color(1, 1, 1, 0.8 * k), 6.0, true)
			_hand(p + Vector2(0, 14.0 * (1.0 - k)), k)
		TouchControls.THUMB:
			var c := Vector2(sz.x * 0.17, sz.y * 0.56)
			draw_circle(c, 92.0, Color(0.02, 0.05, 0.2, 0.30))
			draw_arc(c, 92.0, 0.0, TAU, 56, Color(1, 1, 1, 0.8), 5.0, true)
			_tip(c + Vector2(112, 0), Vector2.RIGHT, 0.4 + 0.6 * maxf(q, 0.0))
			_tip(c - Vector2(112, 0), Vector2.LEFT, 0.4 + 0.6 * maxf(-q, 0.0))
			_hand(c + Vector2(q * 58.0, 4), 1.0)
		TouchControls.TILT:
			var c2 := Vector2(sz.x * 0.5, sz.y * 0.46)
			draw_set_transform(c2, q * 0.30, Vector2.ONE)
			draw_rect(Rect2(-120, -62, 240, 124), Color(0.04, 0.06, 0.16, 0.85))
			draw_rect(Rect2(-120, -62, 240, 124), Color.WHITE, false, 6.0)
			draw_rect(Rect2(-102, -48, 204, 96), Color(0.35, 0.72, 1.0, 0.8))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_tip(c2 + Vector2(170, 20), Vector2(0.35, 0.94), 0.35 + 0.65 * maxf(q, 0.0))
			_tip(c2 + Vector2(-170, 20), Vector2(-0.35, 0.94), 0.35 + 0.65 * maxf(-q, 0.0))


func _tip(p: Vector2, d: Vector2, a: float) -> void:
	var n := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([p + d * 34.0, p + n * 26.0, p - n * 26.0]), Color(1.0, 0.88, 0.30, a))


## إصبع مؤشر بقفاز أبيض.
func _hand(p: Vector2, a: float) -> void:
	for q in [[1.0, Color(0.10, 0.14, 0.35, a)], [0.0, Color(1, 1, 1, a)]]:
		var g: float = 6.0 * q[0]
		var c: Color = q[1]
		draw_line(p + Vector2(0, 14), p + Vector2(0, 64), c, 26.0 + g * 2.0, true)
		draw_circle(p + Vector2(0, 14), 13.0 + g, c)
		draw_circle(p + Vector2(22, 60), 13.0 + g, c)
		draw_circle(p + Vector2(42, 66), 12.0 + g, c)
		draw_circle(p + Vector2(-20, 74), 12.0 + g, c)
		draw_circle(p + Vector2(18, 88), 32.0 + g, c)
	draw_circle(p + Vector2(0, 12), 5.0, Color(1.0, 0.80, 0.72, a))
