class_name IntroCinema
extends CanvasLayer
## مقدمة السباق السينمائية: لقطة رافعة على خط الانطلاق، ثم دوران حول كل متسابق مع اسمه وقدرته، ثم التفاف إلى كاميرا اللعب.
## لمسة على الشاشة تتخطاها. مختصرة (الالتفاف الأخير فقط) عند إعادة السباق.

# مدد اللقطات على إيقاع موسيقى المقدمة (نبضة = 0.45 ث): 4 ثم 3 لكل منافس ثم 4 ثم 4
const BEAT := 0.45
const CRANE := BEAT * 4
const PER := BEAT * 3
const ME := BEAT * 4
const SWING := BEAT * 4
const SWING_AT := BEAT * 17     # موضع الالتفاف الأخير في الموسيقى

var race: Race
var shots: Array = []          # {kind, dur, idx}
var cur := 0
var t := 0.0
var done := false
var focus := -1                # خانة المتسابق المعروض (يحتفل)
var _bars: Array = []
var _card: Control
var _name: Label
var _sub: Label
var _stripe: ColorRect
var _flash: ColorRect
var _skip: Label
var _vp := Vector2.ZERO


func setup(p_race: Race, short := false) -> void:
	race = p_race
	layer = 20
	_vp = get_viewport().get_visible_rect().size
	if not short:
		shots.append({"kind": "crane", "dur": CRANE if RaceLogic.RACERS <= 4 else BEAT * 3, "idx": -1})
		for i in range(RaceLogic.RACERS):
			if i != race.logic.player:
				shots.append({"kind": "orbit", "dur": PER if RaceLogic.RACERS <= 4 else BEAT * 2, "idx": i})
		shots.append({"kind": "orbit", "dur": ME, "idx": race.logic.player})
	shots.append({"kind": "swing", "dur": SWING, "idx": race.logic.player})
	var u := _vp.y / 720.0
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.size = Vector2(_vp.x, 70 * u)
		b.position = Vector2(0, 0 if top else _vp.y - 70 * u)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(b)
		_bars.append(b)
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_stripe = ColorRect.new()
	_stripe.size = Vector2(12 * u, 126 * u)
	_card.add_child(_stripe)
	_name = UiKit.bold_label("", int(64 * u), Color.WHITE, Color("0a1040"), int(14 * u))
	_name.position = Vector2(30 * u, -14 * u)
	_name.size = Vector2(620 * u, 80 * u)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_card.add_child(_name)
	_sub = UiKit.bold_label("", int(32 * u), Color("ffe45a"), Color("0a1040"), int(9 * u))
	_sub.position = Vector2(30 * u, 82 * u)
	_sub.size = Vector2(620 * u, 48 * u)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_card.add_child(_sub)
	_skip = UiKit.label(Loc.t("المس الشاشة للتخطي"), int(22 * u), Color(1, 1, 1, 0.75), 4)
	_skip.size = Vector2(320 * u, 34 * u)
	_skip.position = Vector2(_vp.x - 340 * u, _vp.y - 52 * u)
	_skip.visible = not short
	add_child(_skip)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.size = _vp
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_begin()
	_pose_camera()


## تبدأ الموسيقى مع أول إطار ظاهر (لا أثناء التحميل).
func play_music() -> void:
	Snd.music("intro", 0.05, SWING_AT if shots.size() < 2 else 0.0)


func _begin() -> void:
	t = 0.0
	var sh: Dictionary = shots[cur]
	if focus >= 0:
		race._foxy_of(focus).stop_emote()
	focus = int(sh.idx) if sh.kind == "orbit" else -1
	_card.visible = sh.kind == "orbit"
	if sh.kind == "swing":
		_skip.visible = false
	if cur > 0 and sh.kind == "orbit":
		_flash.color.a = 0.55
		Snd.sfx("card", -6.0)
	if focus >= 0:
		var id: String = race.char_of(focus)
		_name.text = Characters.character_name(id)
		_sub.text = ("%s: %s" % [Loc.t("أنت"), Characters.ability(id)[0]]) if focus == race.logic.player else str(Characters.ability(id)[0])
		_stripe.color = RaceFx.COLORS.get(id, Color.WHITE)
		race._foxy_of(focus).start_emote()
		Snd.voice(id, ["win", "laugh", "hi", "punch"][(focus + id.length()) % 4], -3.0)
		if id == "arthur":
			race.ab_fx.burst(focus, "arthur")


func _input(ev: InputEvent) -> void:
	if done or shots.size() < 2:
		return
	if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) or ev.is_action_pressed("ui_accept"):
		if cur < shots.size() - 1:
			cur = shots.size() - 1
			_begin()
			_skip.visible = false
			Snd.music("intro", 0.12, SWING_AT)
		get_viewport().set_input_as_handled()


func step(delta: float) -> void:
	if done:
		return
	t += delta
	_flash.color.a = move_toward(_flash.color.a, 0.0, delta * 2.8)
	if t >= float(shots[cur].dur):
		if cur == shots.size() - 1:
			done = true
			return
		cur += 1
		_begin()
	_pose_camera()
	# من يقترب من العدسة (غير المعروض) يختفي لحظتها كي لا يغطي اللقطة
	for i in range(RaceLogic.RACERS):
		var f := race._foxy_of(i)
		f.visible = i == int(shots[cur].idx) or f.global_position.distance_to(race.cam.global_position) > 2.7
	var u := _vp.y / 720.0
	if _card.visible:
		var k := 1.0 - pow(1.0 - clampf(t / 0.32, 0.0, 1.0), 3.0)
		_card.position = Vector2(lerpf(-700 * u, 60 * u, k), _vp.y - 226 * u)
	if shots[cur].kind == "swing":
		var h := 70 * u * (1.0 - smoothstep(0.35, 0.95, t / SWING))
		_bars[0].position.y = h - 70 * u
		_bars[1].position.y = _vp.y - h


func _pose_camera() -> void:
	var sh: Dictionary = shots[cur]
	var u := clampf(t / float(sh.dur), 0.0, 1.0)
	var d := race.data
	var cam := race.cam
	var lp := race.runner
	match sh.kind:
		"crane":
			# من أعلى أمام الصف نزولًا في قوس نحو المتسابقين
			var e := smoothstep(0.0, 1.0, u)
			var mid := d.world(TrackData.START_S + 1.0, 0.0, 1.0)
			var an := lerpf(0.75, 0.28, e)
			var r := lerpf(11.0, 5.9, e)
			var fw := d.forward(TrackData.START_S)
			var rt := d.right(TrackData.START_S)
			cam.global_position = mid + (fw * cos(an) + rt * sin(an)) * r + Vector3.UP * lerpf(4.4, 0.7, e)
			cam.look_at(mid + Vector3(0, lerpf(0.4, 0.1, e), 0), Vector3.UP)
			cam.fov = lerpf(54.0, 40.0, e)
		"orbit":
			var a := race.logic.runners[int(sh.idx)]
			var me: bool = int(sh.idx) == race.logic.player
			var p := d.world(a.s, a.x, d.deck_h(a.s, a.x))
			var fw2 := d.forward(a.s)
			var rt2 := d.right(a.s)
			var sgn := 1.0 if cur % 2 == 0 else -1.0
			var an2 := sgn * lerpf(0.85, -0.45 if me else -0.15, u)
			var r2 := lerpf(3.7, 3.0, smoothstep(0.0, 1.0, u))
			cam.global_position = p + (fw2 * cos(an2) + rt2 * sin(an2)) * r2 + Vector3.UP * lerpf(0.75, 1.25, u)
			# الشخصية في ثلث الشاشة الأيمن كي يبقى الاسم مقروءًا
			var side := cam.global_position.direction_to(p).cross(Vector3.UP).normalized()
			cam.look_at(p + Vector3.UP * 1.22 - side * 0.75, Vector3.UP)
			cam.fov = 46.0
		"swing":
			var p2 := d.world(lp.s, lp.x, d.deck_h(lp.s, lp.x))
			var rel := race._cam_pos - p2
			var a1 := atan2(rel.x, rel.z)
			var r1 := Vector2(rel.x, rel.z).length()
			var e2 := smoothstep(0.0, 1.0, u)
			var dirn := 1.0 if lp.x < 0.0 else -1.0       # يلتف من الجهة الخارجية للطريق
			var an3 := a1 + dirn * PI * 0.92 * (1.0 - e2)
			var rad := lerpf(2.7, r1, e2)
			var hh := lerpf(1.1, rel.y, e2) + sin(e2 * PI) * 1.5
			cam.global_position = p2 + Vector3(sin(an3) * rad, hh, cos(an3) * rad)
			cam.look_at((p2 + Vector3.UP * 1.05).lerp(race._cam_look, smoothstep(0.35, 1.0, u)), Vector3.UP)
			cam.fov = lerpf(46.0, 56.0, e2)
