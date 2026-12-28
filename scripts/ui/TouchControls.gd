class_name TouchControls
extends Control
## أدوات التحكم: سحب أفقي في أي مكان من الشاشة = توجيه، سحب لأعلى = قفز، لأسفل = انزلاق. يظهر زرّان فقط: اللكمة والقدرة الخاصة.
## يدعم اللمس المتعدد (كل إصبع له معرّف مستقل) فلا تتداخل الإيماءات. وعلى الحاسوب: لوحة المفاتيح.

var input: RunnerInput
var punch_cd := 0.0          # 0..1 المتبقي
var shield := 0              # 1 = زر اللكم صار درعًا، 2 = الضربة قادمة الآن
var shield_cd := 0.0         # 0..1 حتى يعود الدرع
var special_cd := 0.0        # 0..1 المتبقي
var punch_total := 0.5       # مدة انتظار اللكمة الكاملة بالثواني (لعرض الثواني المتبقية)
var special_total := 7.0     # مدة انتظار القدرة الخاصة بالثواني
var special_enabled := true
var items_on := false        # زر الأداة (حلبة الوادي)
var item := ""
var item_roll := 0.0
var sensitivity := 1.0
var enabled := true
var _rd := 0.0
var _rk := ""
var lanes := false           # المتسابق يتبع الإصبع
const LANE_PX := 32.0        # أقصر سحبة رأسية محسوبة
const DRAG_PX := 118.0       # إزاحة الإصبع التي تنقله من وسط الطريق إلى جانبه
const SLOP := 8.0            # رجفة الإصبع لا تُحسب
var scheme := FOLLOW         # طريقة القيادة (Settings.control)
enum { SIDES, THUMB, TILT, FOLLOW }
var _fing := {}              # لكل إصبع: a المرساة، m نوع الحركة (0 لم تتضح، 1 أفقية، 2 رأسية)، d آخر اتجاه رأسي نُفّذ، p آخر موضع، t وقته، v سرعته، b بدأ فوق زر

const PAD_RADIUS := 92.0   # نصف قطر منطقة التوجيه الافتراضية (بكسل) — غير مرسومة
const SWIPE_PX := 55.0
const ROUTE_PX := 62.0     # سحبة أفقية سريعة لاختيار الطريق
const ROUTE_MS := 320

var choosing := false       # أمام اللاعب مفترق
var route_rect := Rect2()   # لافتة المفترق: لمسها يختار الطريق
var route_dir := 0
var _sw_x := 0.0
var _sw_t := 0
var _sw_dir := 0
var _sw_last := 0

var _pad_touch := -1
var _pad_anchor := Vector2.ZERO
var _steer_y0 := 0.0
var _flick := 0.0
var _last_x := 0.0
var _pad_pos := Vector2.ZERO
var _btn_touch: Dictionary = {}     # index -> اسم الزر
var _gest: Dictionary = {}          # index -> {start, t, done}
var _pressed: Dictionary = {}       # اسم الزر -> عدد اللمسات
var _kb_steer := 0.0
var _tex_cache: Dictionary = {}


var _glow: Control


func _ready() -> void:
	_glow = Control.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.show_behind_parent = true
	_glow.draw.connect(func():
		if lanes and scheme != FOLLOW:
			_draw_steer(_glow))
	add_child(_glow)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_PAUSABLE


var view := Vector2.ZERO      # للاختبار
var clock := -1


func _now() -> int:
	return clock if clock >= 0 else Time.get_ticks_msec()


func _vp() -> Vector2:
	return view if view != Vector2.ZERO else get_viewport().get_visible_rect().size


func _btn_defs() -> Dictionary:
	var sz := _vp()
	var d := {
		"punch": {"c": Vector2(sz.x - 120, sz.y - 120), "r": 78.0},
		"special": {"c": Vector2(sz.x - 290, sz.y - 96), "r": 60.0},
	}
	if items_on:
		d["item"] = {"c": Vector2(sz.x - 108, sz.y - 292), "r": 68.0}
	return d


# ------------------------------------------------------------------ إدخال
func _input(event: InputEvent) -> void:
	if not enabled or input == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_down(event.index, event.position)
		else:
			_up(event.index, event.position)
	elif event is InputEventScreenDrag:
		_move(event.index, event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				if lanes and scheme == FOLLOW:
					input.swipe = -1
			KEY_RIGHT, KEY_D:
				if lanes and scheme == FOLLOW:
					input.swipe = 1
			KEY_SPACE, KEY_UP, KEY_W:
				input.jump = true
			KEY_DOWN, KEY_S, KEY_CTRL:
				input.slide = true
			KEY_J, KEY_X, KEY_F:
				input.punch = true
			KEY_L, KEY_Q:
				input.item = item != ""
			KEY_K, KEY_E, KEY_SHIFT:
				if special_cd <= 0.0 and special_enabled:
					input.special = true


## سحبة سريعة في اتجاه واحد. العكس بعدها مباشرةً يحتاج سحبة أطول، كي لا يلغي رجوع الإصبع الطبيعي الاختيار.
func _track_swipe(pos: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var dx := pos.x - _sw_x
	if now - _sw_t > ROUTE_MS or (_sw_dir != 0 and signf(dx) != 0.0 and int(signf(pos.x - _last_x)) == -_sw_dir):
		_sw_x = _last_x
		_sw_t = now
		dx = pos.x - _sw_x
	_sw_dir = int(signf(dx))
	if not choosing:
		_sw_last = 0
		return
	var need := ROUTE_PX / clampf(sensitivity, 0.6, 1.6) * (1.9 if _sw_last == -_sw_dir else 1.0)
	if absf(dx) >= need and _sw_dir != _sw_last:
		input.swipe = _sw_dir
		_sw_last = _sw_dir


## الحركة الأفقية تنقل المتسابق بقدرها أولًا بأول، والرأسية قفز أو انزلاق فور تجاوز العتبة دون انتظار رفع الإصبع.
## يمكن الانتقال من إحداهما إلى الأخرى دون رفع الإصبع.
func _lane_move(f: Dictionary, pos: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var d: Vector2 = pos - f.p
	var gap := now - int(f.t)
	if gap > 130 and f.m == 2:      # توقف الإصبع بعد قفزة: سحبة جديدة
		f.m = 0
		f.d = 0.0
		f.a = f.p
	f.v = lerpf(f.v, absf(d.x) / clampf(gap, 8.0, 60.0) * 1000.0, 0.5)
	if d.length() > 1.5:
		f.t = now
	f.p = pos
	var v: Vector2 = pos - f.a
	var need := LANE_PX / clampf(sensitivity, 0.5, 1.7) * (1.7 if f.b else 1.0)      # من فوق زر: حركة أوضح كي لا تُحسب ضغطة مهتزة
	match int(f.m):
		0:
			if v.length() < SLOP * (2.4 if f.b else 1.0):
				return
			if absf(v.x) >= absf(v.y) * 0.9:
				f.m = 1
				f.a = pos
				_feed(f, v.x)
			else:
				f.m = 2
				_vertical(f, pos, need)
		1:
			_feed(f, d.x)
			if absf(v.x) >= absf(v.y):
				if v.length() > 18.0:
					f.a = pos
			elif absf(v.y) >= need * 1.25 and absf(v.y) > absf(v.x) * 1.7:      # الإبهام يتحرك في قوس: لا يُحسب ميله قفزًا
				f.m = 2
				f.d = 0.0
				_vertical(f, pos, need)
		2:
			_vertical(f, pos, need)


func _vertical(f: Dictionary, pos: Vector2, need: float) -> void:
	if f.d != 0.0 and (pos.y - f.a.y) * f.d > 0.0:      # يواصل في الاتجاه نفسه: لا تتكرر القفزة
		f.a.y = pos.y
	var v: Vector2 = pos - f.a
	if absf(v.y) >= need and absf(v.y) >= absf(v.x):
		if v.y < 0.0:
			input.jump = true
		else:
			input.slide = true
		f.d = signf(v.y)
		f.a = pos
	elif absf(v.x) >= 14.0 and absf(v.x) > absf(v.y) * 1.2:
		f.m = 1
		f.a = pos
		_feed(f, v.x)


## المسافة نفسها للإصبع تعطي المسافة نفسها للمتسابق، والسحب الخاطف وحده يزيد قليلًا.
func _feed(f: Dictionary, dx: float) -> void:
	var fast := 1.0 + 0.30 * smoothstep(900.0, 2600.0, f.v)
	input.drag += dx / DRAG_PX * clampf(sensitivity, 0.5, 1.7) * fast


# ---- الطرق الثلاث: ضغط جانبي الشاشة، أو عصا خفية تحت الإبهام الأيسر، أو إمالة الهاتف
const H_NEED := 34.0         # سحبة رأسية = قفز أو انزلاق
const H_FLIP := 46.0         # من يعكس حركة إصبعه دون رفعه يعكس اتجاهه
const STICK_R := 44.0        # إزاحة الإبهام التي تعطي أقصى توجيه
const TILT_DEAD := 0.045     # نحو درجتين ونصف
const TILT_FULL := 0.34      # نحو عشرين درجة
var _hf := {}                # إصبع -> a المرساة، p آخر موضع، t وقت اللمس، sd الجهة، m: 0 لم تتضح، 1 يوجّه، 2 قفزة أو انزلاق، vd آخر اتجاه رأسي، o ترتيب اللمس
var _ho := 0
var _pulse := 0.0
var _pulse_d := 0
var tilt := 0.0              # آخر ميل محسوب (للعرض)
var tilt_ok := false         # وصل شيء من الحسّاس
var _tilt_wait := 0.0
var _vis := 0.0              # توهج جهة الضغط


func _h_down(idx: int, pos: Vector2) -> void:
	_ho += 1
	_hf[idx] = {"a": pos, "p": pos, "t": _now(), "sd": -1 if pos.x < _vp().x * 0.5 else 1, "m": 0, "vd": 0.0, "o": _ho}


func _stick(f: Dictionary) -> bool:
	return scheme == THUMB and f.a.x < _vp().x * 0.55


func _h_steering(but := -1) -> bool:
	for k in _hf:
		if k != but and int(_hf[k].m) == 1:
			return true
	return false


func _h_move(idx: int, pos: Vector2) -> void:
	var f: Dictionary = _hf[idx]
	var sens := clampf(sensitivity, 0.5, 1.7)
	var d: Vector2 = pos - f.a
	f.p = pos
	var stick := _stick(f)
	var need := H_NEED * (1.55 if stick else 1.0) / sens
	if absf(d.y) >= need and absf(d.y) > absf(d.x) * (1.5 if int(f.m) == 1 else 1.0) and signf(d.y) != f.vd:
		if d.y < 0.0:
			input.jump = true
		else:
			input.slide = true
		f.vd = signf(d.y)
		f.a.y = pos.y
		if not stick:
			var held: int = _now() - int(f.t)
			if int(f.m) == 0 or held < 300:      # كانت سحبة من أولها لا توجيهًا
				if int(f.m) == 1:
					input.hold_cut = true
				f.m = 2
		return
	if stick:
		if absf(d.x) > 4.0:
			f.m = 1
		f.a.x = clampf(f.a.x, pos.x - STICK_R / sens, pos.x + STICK_R / sens)      # المرساة تلحق الإبهام: العكس يستجيب فورًا
		return
	if scheme != SIDES:
		return
	if int(f.m) == 2:
		if absf(d.x) > H_FLIP:      # بعد القفزة أكمل أفقيًا
			f.m = 1
			f.sd = int(signf(d.x))
			f.a = pos
		return
	if d.x * float(f.sd) > 0.0:
		f.a.x = pos.x
	elif absf(d.x) > H_FLIP:
		f.sd = -int(f.sd)
		f.a.x = pos.x
		f.m = 1


func _h_up(idx: int) -> void:
	if not _hf.has(idx):
		return
	var f: Dictionary = _hf[idx]
	var held: int = _now() - int(f.t)
	_hf.erase(idx)
	if int(f.m) != 0 or f.vd != 0.0 or held > 260:
		return
	if scheme == SIDES:
		if not _h_steering():      # نقرة سريعة: خطوة
			_pulse = 0.05
			_pulse_d = int(f.sd)
	elif scheme == TILT or not _stick(f):      # لمسة = قفزة
		input.jump = true


func _h_tick(delta: float) -> void:
	var now := _now()
	var h := 0.0
	input.hold_tap = scheme != TILT      # حركة خاطفة بالإبهام = خطوة، كالنقرة
	for k in _hf:      # السحبة الرأسية حركة سريعة: الانجراف البطيء للإصبع لا يُحسب
		var f: Dictionary = _hf[k]
		f.a.y = lerpf(f.a.y, f.p.y, 1.0 - exp(-delta * 4.5))
		if f.vd != 0.0 and absf(f.p.y - f.a.y) < 6.0:
			f.vd = 0.0
	match scheme:
		SIDES:
			var best := -1
			for k in _hf:
				var f: Dictionary = _hf[k]
				if int(f.m) == 0 and now - int(f.t) >= (120 if _h_steering(k) else 25):
					f.m = 1
				if int(f.m) == 1 and int(f.o) > best:
					best = int(f.o)
					h = float(f.sd)
			if best < 0 and _pulse > 0.0:
				h = float(_pulse_d)
		THUMB:
			for k in _hf:
				var f: Dictionary = _hf[k]
				if _stick(f) and int(f.m) == 1:
					var q: float = (f.p.x - f.a.x) / (STICK_R / clampf(sensitivity, 0.5, 1.7))
					q = clampf((absf(q) - 0.10) / 0.62, 0.0, 1.0) * signf(q)      # حركة صغيرة تكفي للميل الكامل، كالضغط تمامًا
					h = signf(q) * (0.40 + 0.60 * absf(q)) if q != 0.0 else 0.0
		TILT:
			h = _read_tilt(delta)
	_pulse = maxf(_pulse - delta, 0.0)
	if h == 0.0:
		h = float(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)))
	input.hold = h
	_vis = lerpf(_vis, h, 1.0 - exp(-delta * 14.0))


## ميل الهاتف يمينًا أو يسارًا (-1..1) من حسّاس الجاذبية، وإلا فمن مقياس التسارع.
func _read_tilt(delta: float) -> float:
	var g := Input.get_gravity()
	if g.length() < 1.0:
		g = Input.get_accelerometer()
	if g.length() < 1.0:
		_tilt_wait += delta
		return 0.0
	tilt_ok = true
	_tilt_wait = 0.0
	var v := g.x / g.length()
	tilt = lerpf(tilt, v, 1.0 - exp(-delta * 16.0))
	var a := absf(tilt)
	return signf(tilt) * pow(clampf((a - TILT_DEAD) / (TILT_FULL / clampf(sensitivity, 0.5, 1.7) - TILT_DEAD), 0.0, 1.0), 1.1)


## الهاتف بلا حسّاس ميل؟
func tilt_missing() -> bool:
	return scheme == TILT and not tilt_ok and _tilt_wait > 1.2


func reset_fingers() -> void:
	_fing.clear()
	_hf.clear()
	_pulse = 0.0
	if input:
		input.hold = 0.0


func _down(idx: int, pos: Vector2) -> void:
	if lanes and route_dir != 0 and route_rect.has_point(pos):
		input.route = route_dir
		return
	if route_dir != 0 and route_rect.has_point(pos):
		input.swipe = route_dir
		_sw_last = route_dir
		return
	var defs := _btn_defs()
	for name in defs:
		var d: Dictionary = defs[name]
		if pos.distance_to(d.c) <= d.r * 1.25:
			_btn_touch[idx] = name
			if lanes and scheme == FOLLOW:
				_new_finger(idx, pos, true)
			_pressed[name] = int(_pressed.get(name, 0)) + 1
			match name:
				"punch": input.punch = true
				"item":
					if item != "":
						input.item = true
				"special":
					if special_cd <= 0.0 and special_enabled:
						input.special = true
			return
	if lanes and scheme != FOLLOW:
		_h_down(idx, pos)
		return
	if lanes:      # المسارات: أي إصبع يسحب، فلا تضيع سحبة لأن إصبعًا آخر ما زال على الشاشة
		_new_finger(idx, pos, false)
		return
	# أي مكان آخر على الشاشة: إصبع التوجيه (الأول فقط). حركة أفقية = توجيه، سحب لأعلى/أسفل = قفز/انزلاق.
	if _pad_touch == -1:
		_pad_touch = idx
		_last_x = pos.x
		_sw_x = pos.x
		_sw_t = Time.get_ticks_msec()
		_sw_dir = 0
		_flick = 0.0
		_pad_anchor = pos
		_pad_pos = pos
		_steer_y0 = pos.y
		_update_steer()


func _new_finger(idx: int, pos: Vector2, on_btn: bool) -> void:
	_fing[idx] = {"a": pos, "m": 0, "d": 0.0, "t": Time.get_ticks_msec(), "p": pos, "v": 0.0, "b": on_btn}


func _move(idx: int, pos: Vector2) -> void:
	if lanes and scheme != FOLLOW:
		if _hf.has(idx):
			_h_move(idx, pos)
		return
	if lanes:
		if _fing.has(idx):
			_lane_move(_fing[idx], pos)
		return
	if idx != _pad_touch:
		return
	_track_swipe(pos)
	# ضربة سريعة (Flick) تعطي دفعة توجيه فورية إضافية تتلاشى سريعًا
	var vx := pos.x - _last_x
	_last_x = pos.x
	_flick = clampf(_flick * 0.6 + vx / 90.0, -0.45, 0.45)
	_pad_pos = pos
	# المرساة تلحق الإصبع كي يستجيب عكس الاتجاه فورًا
	var lim := _range()
	_pad_anchor.x = clampf(_pad_anchor.x, pos.x - lim, pos.x + lim)
	_update_steer()
	var dy := pos.y - _steer_y0
	if dy < -SWIPE_PX:
		input.jump = true
		_steer_y0 = pos.y
	elif dy > SWIPE_PX:
		input.slide = true
		_steer_y0 = pos.y
	else:
		# اسمح بإعادة الإيماءة عند تغيير الاتجاه العمودي
		if dy > 0.0 and pos.y < _steer_y0:
			_steer_y0 = pos.y
		elif dy < 0.0 and pos.y > _steer_y0:
			_steer_y0 = pos.y


func _up(idx: int, _pos: Vector2) -> void:
	_fing.erase(idx)
	_h_up(idx)
	if idx == _pad_touch:
		_pad_touch = -1
		input.steer = 0.0
	if _btn_touch.has(idx):
		var n: String = _btn_touch[idx]
		_pressed[n] = maxi(int(_pressed.get(n, 1)) - 1, 0)
		_btn_touch.erase(idx)


## المسافة (بكسل) التي تعطي أقصى توجيه. السحب القصير = حركة خفيفة، والسحب الطويل = حركة قوية.
func _range() -> float:
	return 190.0 / clampf(sensitivity, 0.4, 1.8)


func _update_steer() -> void:
	var dx := (_pad_pos.x - _pad_anchor.x) / _range()
	var v := clampf(dx, -1.0, 1.0)
	if absf(v) < 0.02:
		v = 0.0
	input.steer = clampf(v + _flick, -1.0, 1.0)


func _process(delta: float) -> void:
	if not enabled or input == null:
		return
	if absf(_flick) > 0.001 and _pad_touch != -1:
		_flick = move_toward(_flick, 0.0, delta * 2.2)
		_update_steer()
	_rd -= delta      # الرسم 15 مرة في الثانية، وفورًا عند الضغط أو تغيّر الأداة
	var key := "%s%s%d%d%d" % [item, str(_pressed), shield if shield_cd <= 0.0 else 0, int(punch_cd > 0.0), int(special_cd > 0.0)]
	if _rd <= 0.0 or key != _rk:
		_rd = 0.066 if shield < 2 else 0.0
		_rk = key
		queue_redraw()
	if lanes and scheme != FOLLOW:
		var was := _vis
		_h_tick(delta)
		if absf(was - _vis) > 0.01 or scheme == THUMB and not _hf.is_empty():
			_glow.queue_redraw()      # الأثر وحده: إعادة رسم الأزرار كل إطار أثناء الضغط كانت تثقل اللعبة
	if lanes:
		return
	# لوحة المفاتيح (للاختبار على الحاسوب)
	var k := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		k -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		k += 1.0
	if k != 0.0 or _kb_steer != 0.0:
		_kb_steer = move_toward(_kb_steer, k, 7.0 * delta)
		if _pad_touch == -1:
			input.steer = _kb_steer


# ------------------------------------------------------------------ رسم
func _draw() -> void:
	if input == null:
		return
	var defs := _btn_defs()
	for name in defs:
		_draw_button(name, defs[name])


## أثر خفيف يؤكد لمستك: توهج عند حافة الجهة التي تضغطها، أو حلقة العصا تحت الإبهام. لا أزرار ثابتة.
func _draw_steer(g: Control) -> void:
	var sz := _vp()
	if scheme == THUMB:
		for k in _hf:
			var f: Dictionary = _hf[k]
			if _stick(f):
				g.draw_arc(f.a, STICK_R * 1.5, 0.0, TAU, 48, Color(1, 1, 1, 0.22), 3.0, true)
				g.draw_circle(Vector2(f.p.x, f.a.y), 26.0, Color(1, 1, 1, 0.26))
		return
	if absf(_vis) < 0.03:
		return
	var a := clampf(absf(_vis), 0.0, 1.0)
	var right := _vis > 0.0
	var w := sz.x * 0.085
	var x0 := sz.x if right else 0.0
	var x1 := sz.x - w if right else w
	var c0 := Color(1.0, 0.86, 0.32, 0.34 * a)
	var c1 := Color(1.0, 0.86, 0.32, 0.0)
	g.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, sz.y), Vector2(x0, sz.y)]), PackedColorArray([c0, c1, c1, c0]))
	var sg := 1.0 if right else -1.0
	for i in range(2):
		var c := Vector2(x0 - sg * (sz.x * 0.030 + 22.0 * i), sz.y * 0.46)
		g.draw_polyline(PackedVector2Array([c + Vector2(-9.0 * sg, -20), c + Vector2(9.0 * sg, 0), c + Vector2(-9.0 * sg, 20)]), Color(1, 1, 1, (0.75 - 0.3 * i) * a), 6.0, true)


## جسم الزر الزجاجي (داكن شفاف، لون خفيف، انعكاس، حلقة) في صورة واحدة تُصنع مرة: كان 12 أمر رسم لكل زر.
static var _glass_tex := {}


static func _glass(accent: Color) -> Texture2D:
	var key := accent.to_html()
	if _glass_tex.has(key):
		return _glass_tex[key]
	var n := 128
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		for x in range(n):
			var p := Vector2(x + 0.5 - 64.0, y + 0.5 - 64.0) / 62.0      # نصف القطر 1
			var l := p.length()
			var body := clampf((1.0 - l) * 62.0 + 0.5, 0.0, 1.0)
			if body <= 0.0:
				im.set_pixel(x, y, Color(1, 1, 1, 0))
				continue
			var col := Color(0.03, 0.05, 0.10, 0.42)
			var tint := 0.0
			for i in range(8):
				var k := float(i) / 7.0
				if p.distance_to(Vector2(0, 0.10 * (1.0 - k))) < 0.96 - 0.55 * k:
					tint += 0.040
			col = col.blend(Color(accent.r, accent.g, accent.b, tint))
			var q := Vector2(p.x, (p.y + 0.30) / 0.46)
			if q.length() < 0.92 and p.y < -0.30:
				col = col.blend(Color(1, 1, 1, 0.07))
			var ring := clampf(1.3 - absf(l - 0.975) * 62.0, 0.0, 1.0)
			col = col.blend(Color(1, 1, 1, 0.38 * ring))
			col.a *= body
			im.set_pixel(x, y, col)
	im.generate_mipmaps()
	_glass_tex[key] = ImageTexture.create_from_image(im)
	return _glass_tex[key]


func _draw_button(name: String, d: Dictionary) -> void:
	## نمط «زجاج شفاف»: خلفية داكنة نصف شفافة، حلقة رفيعة بلون التمييز، أيقونة بيضاء نظيفة، والانتظار حلقة تقدّم لا طبقة معتمة.
	var c: Vector2 = d.c
	var r: float = d.r
	var down := int(_pressed.get(name, 0)) > 0
	var guard := name == "punch" and shield > 0 and shield_cd <= 0.0
	if guard and shield > 1:      # الضربة قادمة: الدرع يكبر وينبض
		r *= 1.16 + 0.07 * sin(Time.get_ticks_msec() * 0.03)
	if down:
		r *= 0.94
	var accent := Color("5ab0ff")
	match name:
		"slide":
			accent = Color("8a9ad8")
		"punch":
			accent = Color("ff6b5e")
		"special":
			accent = Color("b98cff")
		"item":
			accent = Color("ffd23a")
	var cd := 0.0
	var usable := true
	if guard:
		accent = Color("3ae0ff")
	elif name == "punch":
		cd = punch_cd
	elif name == "special":
		cd = special_cd
		usable = special_enabled
	elif name == "item":
		usable = item != "" or item_roll > 0.0
	var alpha := 1.0 if usable else 0.5
	var ready := usable and cd <= 0.0
	var tm := float(Time.get_ticks_msec()) / 1000.0
	# جسم زجاجي: داكن شفاف مع تدرج لوني خفيف نحو الأسفل
	var gs := r * 2.0 * 64.0 / 62.0
	draw_texture_rect(_glass(accent), Rect2(c - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), false, Color(1, 1, 1, alpha + (0.2 if down else 0.0)))
	if ready:
		var pulse := 0.5 + 0.5 * sin(tm * 3.0)
		draw_arc(c, r - 1.5, 0.0, TAU, 64, Color(accent.r, accent.g, accent.b, (0.75 + 0.2 * pulse) * alpha), 3.0, true)
		draw_arc(c, r + 3.0, 0.0, TAU, 64, Color(accent.r, accent.g, accent.b, 0.10 + 0.10 * pulse), 5.0, true)
	elif cd > 0.0:
		# حلقة تقدّم الشحن: ما انقضى من الانتظار
		var done := 1.0 - cd
		draw_arc(c, r - 1.5, -PI * 0.5, -PI * 0.5 + TAU * done, 64, Color(accent.r, accent.g, accent.b, 0.9), 3.5, true)
	_draw_icon("shield" if guard else name, c, r, alpha * (0.45 if cd > 0.0 else 1.0))
	if cd > 0.0:
		var f := ThemeDB.fallback_font
		var secs := cd * (punch_total if name == "punch" else special_total)
		var txt := "%.1f" % secs
		var fs := int(r * 0.46)
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(f, c + Vector2(-tw * 0.5, fs * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.55))
		draw_string(f, c + Vector2(-tw * 0.5, fs * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))


func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


var ITEM_KEYS := ItemLogic.all_items()      # أدوات هذه الحلبة


func _draw_icon(name: String, c: Vector2, r: float, a: float) -> void:
	if name == "item":
		var k := item
		if item_roll > 0.0:      # دوران سريع قبل ظهور الأداة
			k = ITEM_KEYS[int(Time.get_ticks_msec() / 70) % ITEM_KEYS.size()]
		if k == "":
			return
		var pop := 1.0 + 0.07 * sin(Time.get_ticks_msec() * 0.007) if item_roll <= 0.0 else 0.9
		var it := _tex("res://assets/ui/items/%s.webp" % k)
		if it != null:
			var sd := r * 1.75 * pop
			draw_texture_rect(it, Rect2(c - Vector2(sd, sd) * 0.5, Vector2(sd, sd)), false, Color(1, 1, 1, 0.75 if item_roll > 0.0 else 1.0))
		return
	if name == "shield":
		var sh := PackedVector2Array()
		for p in [Vector2(0, -46), Vector2(20, -36), Vector2(38, -32), Vector2(37, 2), Vector2(28, 24), Vector2(0, 46), Vector2(-28, 24), Vector2(-37, 2), Vector2(-38, -32), Vector2(-20, -36)]:
			sh.append(c + p * r / 62.0 * 0.86)
		draw_colored_polygon(sh, Color("22b8f0"))
		var hf := PackedVector2Array([sh[0], sh[1], sh[2], sh[3], sh[4], sh[5]])
		draw_colored_polygon(hf, Color("7fe6ff"))
		sh.append(sh[0])
		draw_polyline(sh, Color.WHITE, r * 0.08, true)
		return
	# أيقونات مصوّرة (assets/ui) للّكمة والقدرة الخاصة؛ الرسم بالكود احتياطي إن غابت.
	if name == "punch" or name == "special":
		var tex := _tex("res://assets/ui/icon_%s.png" % name)
		if tex != null:
			var side := r * (1.42 if name == "punch" else 1.30)
			draw_texture_rect(tex, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), false, Color(1, 1, 1, a))
			return
	var w := Color(1, 1, 1, a)
	var o := Color(0.1, 0.1, 0.3, a)
	var u := r / 80.0
	match name:
		"jump":
			var pts := PackedVector2Array([
				c + Vector2(0, -44) * u, c + Vector2(38, -2) * u, c + Vector2(15, -2) * u, c + Vector2(15, 40) * u,
				c + Vector2(-15, 40) * u, c + Vector2(-15, -2) * u, c + Vector2(-38, -2) * u])
			draw_colored_polygon(pts, w)
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, o, 4.0, true)
		"slide":
			var s := u * 1.35
			draw_circle(c + Vector2(-20, -26) * s, 11 * s, w)
			draw_line(c + Vector2(-16, -14) * s, c + Vector2(8, 12) * s, w, 11 * s, true)
			draw_line(c + Vector2(8, 12) * s, c + Vector2(32, 18) * s, w, 10 * s, true)
			draw_line(c + Vector2(-8, -6) * s, c + Vector2(16, -14) * s, w, 8 * s, true)
			draw_line(c + Vector2(-34, 30) * s, c + Vector2(34, 30) * s, Color(1, 1, 1, 0.55 * a), 5 * s, true)
		"punch":
			# قبضة أحادية اللون نظيفة: جسم + أربعة مفاصل + إبهام، بلا حدود كرتونية
			var s2 := u * 1.4
			var wf := Color(1, 1, 1, 0.94 * a)
			var cut := Color(0.03, 0.05, 0.10, 0.55 * a)
			draw_rect(Rect2(c + Vector2(-24, -8) * s2, Vector2(48, 36) * s2), wf, true)
			for i in range(4):
				draw_circle(c + Vector2(-18.0 + 12.0 * float(i), -9) * s2, 6.6 * s2, wf)
			draw_circle(c + Vector2(-25, 12) * s2, 7.5 * s2, wf)
			for i in range(1, 4):
				draw_line(c + Vector2(-24 + 12.0 * float(i), -9) * s2, c + Vector2(-24 + 12.0 * float(i), 3) * s2, cut, 2.0, true)
			draw_line(c + Vector2(-24, 19) * s2, c + Vector2(24, 19) * s2, cut, 2.0, true)
			draw_rect(Rect2(c + Vector2(-24, 32) * s2, Vector2(48, 7) * s2), Color(1, 1, 1, 0.55 * a), true)
		"special":
			var s3 := u * 1.3
			var bolt := PackedVector2Array([
				c + Vector2(6, -44) * s3, c + Vector2(-26, 6) * s3, c + Vector2(-4, 6) * s3,
				c + Vector2(-12, 44) * s3, c + Vector2(28, -10) * s3, c + Vector2(4, -10) * s3])
			var cb := bolt.duplicate()
			cb.append(bolt[0])
			draw_colored_polygon(bolt, Color(1, 1, 1, 0.94 * a))
			draw_polyline(cb, Color(1, 1, 1, 0.35 * a), 6.0, true)
