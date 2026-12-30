class_name Replay
extends Node
## أجمل لقطة: يسجّل السباق خفيفًا (مواضع المتسابقين وما فعلوه)، ويختار أقوى لحظة، ثم يعيدها بكاميرا سينمائية وحركة بطيئة.
## والمقطع نفسه يُصوَّر فيديو على الهاتف للمشاركة (Play.film_*).

signal ended

const BEFORE := 1.9
const AFTER := 1.35
const SLOW := 0.28
const FPS := 24
const TITLE := {"parry": "صدة بطولية!", "hit": "ضربة في مكانها!", "item": "إصابة مباشرة!", "lead": "تجاوز إلى الصدارة!", "photo": "فوز بفارق خطوة!", "win": "لحظة الفوز!", "jump": "قفزة رائعة!", "flip": "شقلبة في الهواء!", "end": "خط النهاية!"}

var race: Race
var hz := 18.0
var t := 0.0                     # زمن التسجيل
var playing := false
var filming := false
var _fr: Array = []              # [الزمن، زمن المحاكاة، حالة كل متسابق، من خرج]
var _ev: Array = []              # [الزمن، النوع، وسائط...]
var _tops: Array = []            # [الزمن، النقاط، النوع، الطرف الآخر]
var _acc := 0.0
var _rank := 9
var _rank_t := 0.0
var _p := 0.0                    # موضع العرض
var _top: Array = []
var _next := 0
var _keep: Array = []
var _was := {}
var _ui: CanvasLayer
var _btns: Control
var _side := 1.0
var _basis := Basis()
var _frame_t := 0.0


func _init(r: Race) -> void:
	race = r
	hz = 10.0 if Settings.slow else 13.0 if Settings.quality == Settings.Quality.LOW else 18.0


# ------------------------------------------------------------------ التسجيل
func rec(dt: float) -> void:
	t += dt
	_acc += dt
	_rank_t += dt
	if _acc >= 1.0 / hz:
		_acc = fmod(_acc, 1.0 / hz)
		_fr.append(_snap())
	if _rank_t > 0.3 and race.phase == Race.Phase.RACING:
		_rank_t = 0.0
		var k := race.logic.rank_of(race.logic.player)
		if k == 1 and _rank > 1 and race.runner.time > 9.0:
			top(56.0, "lead", race.logic.standings()[1])
		_rank = k


func _snap() -> Array:
	var st := []
	var out := []
	for r in race.logic.runners:
		st.append(r.net_pack(0.0))
		out.append(r.out)
	return [t, race.runner.time, st, out]


func ev(kind: String, a: Array = []) -> void:
	if not playing:
		_ev.append([t, kind, a])


## لحظة تستحق: كلما اقتربت من النهاية رجحت قليلًا.
func top(score: float, kind: String, other := -1) -> void:
	if not playing:
		_tops.append([t, score + t * 0.05, kind, other])


func finished(rank: int, gap: float) -> void:
	if rank == 1:
		top(90.0 if gap < 3.5 else 60.0, "photo" if gap < 3.5 else "win", race._final_standings[1] if race._final_standings.size() > 1 else -1)
	else:
		top(34.0, "end")


func best() -> Array:
	var b := []
	for q in _tops:
		if q[0] > BEFORE + 0.5 and (b.is_empty() or q[1] > b[1]):
			b = q
	return b


func ready_to_show() -> bool:
	return _fr.size() > 20 and not best().is_empty()


# ------------------------------------------------------------------ العرض
func play(film := false) -> void:
	if playing or not ready_to_show():
		return
	playing = true
	filming = film
	_top = best()
	_p = maxf(float(_top[0]) - BEFORE, 0.05)
	_next = 0
	while _next < _ev.size() and float(_ev[_next][0]) < _p:
		_next += 1
	_keep = _snap()
	_was = {"cam": race.cam.global_transform, "fov": race.cam.fov, "hud": race.hud.visible, "fps": Engine.max_fps}
	race.hud.visible = false
	for r in race.logic.runners:
		r.out = false
	_apply(_p)
	_lift = -1.0
	_side = -1.0 if race.runner.x > 0.0 else 1.0
	_basis = race.data.frame_at(race.runner.s, race.runner.x).basis
	_plan()
	for rv in race.rivals:
		rv.label.visible = false
	race.view.update_visibility(race.runner.s, float(Settings.profile().view))
	_build_ui()
	Snd.duck(true)
	Snd.sfx("near", -4.0, 0.8)
	if film:
		_film()


func _rate() -> float:
	if _v >= 0:      # بطيئة من قبيل الضربة حتى يبلغ الأرض، ثم سرعة عادية وهو ينهض ويكمل
		var h := _p - float(_top[0])
		return lerpf(1.0, 0.20, smoothstep(-0.32, -0.08, h) * (1.0 - smoothstep(0.38, 0.80, h)))
	var d := absf(_p - float(_top[0]) - 0.08)
	return lerpf(SLOW, 1.0, smoothstep(0.22, 0.55, d))


## تستدعيه Race كل إطار بدل المحاكاة.
func step(delta: float) -> void:
	if not filming:
		Engine.time_scale = _rate()
		_advance(delta)


func _advance(dt: float) -> void:
	_p += dt
	_apply(_p)
	while _next < _ev.size() and float(_ev[_next][0]) <= _p:
		_fire(_ev[_next][1], _ev[_next][2])
		_next += 1
	for i in range(race.logic.runners.size()):
		var r: Runner = race.logic.runners[i]
		var f := race._foxy_of(i)
		f.visible = not r.out and race.data.apart(r.s, race.logic.runners[_v].s if _v >= 0 else race.runner.s) < 60.0
		f.set_process(f.visible)
		if f.visible:
			race._pose_foxy(f, r)
			f.set_flash(false)
	_camera(dt)
	race._update_fx(dt)
	race.view.update_hammers(race.runner.time)
	if not filming and _over():
		_again()


## انتهى المقطع؟
func _over() -> bool:
	return _p > minf(float(_top[0]) + (HIT_AFTER if _v >= 0 else AFTER), float(_fr[-1][0]) - 0.02)


## يعيدها من أولها حتى يختار اللاعب.
func _again() -> void:
	_calm_down()
	_p = maxf(float(_top[0]) - BEFORE, 0.05)
	_next = 0
	while _next < _ev.size() and float(_ev[_next][0]) < _p:
		_next += 1
	_lift = -1.0
	_cf = Vector3.INF
	_apply(_p)


func _apply(at: float) -> void:
	var lo := 0
	var hi := _fr.size() - 1
	while lo < hi - 1:
		var m := (lo + hi) / 2
		if float(_fr[m][0]) <= at:
			lo = m
		else:
			hi = m
	var a: Array = _fr[lo]
	var b: Array = _fr[hi]
	var u := clampf((at - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
	for i in range(race.logic.runners.size()):
		_put(race.logic.runners[i], a[2][i], b[2][i], u, a[3][i], lerpf(a[1], b[1], u))


func _put(r: Runner, a: PackedFloat32Array, b: PackedFloat32Array, u: float, out: bool, time: float) -> void:
	var q := 4
	for k in Runner.NET_F:
		r.set(k, a[q])
		q += 1
	for k in Runner.NET_I:
		r.set(k, int(a[q]))
		q += 1
	var bits := int(a[q])
	for k in range(Runner.NET_B.size()):
		r.set(Runner.NET_B[k], (bits & (1 << k)) != 0)
	if absf(b[4] - a[4]) < 7.0:      # s ثم x ثم y ثم vy
		r.s = lerpf(a[4], b[4], u)
		r.x = lerpf(a[5], b[5], u)
		r.y = lerpf(a[6], b[6], u)
		r.vy = lerpf(a[7], b[7], u)
	if r._grounded and r.state != Runner.State.FALLING and not (r.hopping or r.winging or r.boating or r.swing >= 0 or r.grind >= 0 or r.carting):
		r.y = r.track.deck_h(r.s, r.x)
	r.out = out
	r.time = time
	r.track.now = time


func _fire(kind: String, a: Array) -> void:
	var f := race._foxy_of(int(a[0])) if not a.is_empty() else null
	match kind:
		"punch":
			f.start_punch(a[1], a[2], a[3], a[4])
			_sfx(int(a[0]), "swing", -7.0)
		"wind": f.start_wind(a[1])
		"jump": f.notify_jump()
		"land": f.notify_land(a[1])
		"stumble":
			if a[2]:
				race.logic.runners[int(a[0])].down = true
				f.start_down()
			else:
				f.notify_hit(a[1])
		"hit":
			f.notify_hit(a[2], a[3])
			if int(a[0]) == _v and f is FoxyGLB:      # رأسه بعيد عن الكاميرا كي يُرى وجهه وهو ساقط
				(f as FoxyGLB)._down_d = -signf(_n.x)
			Snd.voice(race.char_of(int(a[0])), "hurt", -2.0, 0)
			race.fx.impact(f, (race._foxy_of(int(a[1])).global_position - f.global_position) * 0.35 + Vector3(0, 1.15, 0), a[2] > 1.2, true)
			race.fx.shrink(0.5)      # الكاميرا قريبة: لا يغطي الانفجار من سقط
			_sfx(int(a[0]), "punch", 0.0)
		"parry":
			f.start_block()
			var r: Runner = race.logic.runners[int(a[0])]
			race.fx.ring(Transform3D(race.data.frame(r.s).basis, race.data.world(r.s, r.x, race.data.deck_h(r.s, r.x))), Color("3ae0ff"), 2.4)
			_sfx(int(a[0]), "shield", 0.0)
		"ability": race.ab_fx.burst(int(a[0]), a[1])
		"item": f.notify_hit(1.3)
		"win":
			for c in race._confetti:
				c.restart()
				c.emitting = true
			Snd.sfx("cheer", -5.0, 1.0, 0.0)


func _sfx(i: int, k: String, db: float) -> void:
	var far := race.data.apart(race.logic.runners[i].s, race.runner.s)
	if far < 14.0:
		Snd.sfx(k, db - far * 0.8)


## أمام المتسابق تنظر إليه وإلى من خلفه، ثم تلتف إلى جانبه مع اللحظة نفسها. تبقى فوق الطريق.
var _lift := -1.0


## أعلى أرض تحت نقطة: طريق المتسابق نفسه والطريق المجاور له، ثم جانبا الطريق. ما فوق رأسه (جسر أو سقف) لا يُحسب.
func _floor(at: Vector3, me: Runner, top: float) -> float:
	var d := race.data
	var h := -INF
	var from := [me.s]
	if me.s >= TrackData.BR:
		from.append(d.prog(me.s))
	else:
		for k in range(d.branches.size()):
			var b: Dictionary = d.branches[k]
			if me.s > float(b.s0) - 8.0 and me.s < float(b.s1) + 8.0 and not b.warp:
				from.append(TrackData.br_s(k, clampf((me.s - float(b.s0)) / (float(b.s1) - float(b.s0)), 0.01, 0.99) * float(b.len)))
	for s0 in from:
		var s: float = s0
		var lo := 0.1
		var hi := TrackData.FINISH_S + 30.0
		if s >= TrackData.BR:
			lo = TrackData.BR * floorf(s / TrackData.BR) + 0.1
			hi = lo + float(d.branches[TrackData.br_of(s)].len) - 0.3
		for i in range(4):
			s = clampf(s + (at - d.center(s)).dot(d.forward(s)), lo, hi)
		var rel := at - d.center(s)
		if absf(rel.dot(d.forward(s))) > 2.0:
			continue
		var x := rel.dot(d.right_flat(s))
		var w := d.half_w(s) + 0.9
		var y := -INF
		if absf(x) < w:
			for dx in [-0.7, 0.0, 0.7]:
				var xx := clampf(x + float(dx), -w + 1.0, w - 1.0)
				y = maxf(y, d.world(s, xx, d.deck_h(s, xx)).y)
		elif s < TrackData.BR and absf(x) < 14.0 and TrackData.is_kit():
			y = TrackData.art()._g(d, s, x).y
		if y < top + 2.6:
			h = maxf(h, y)
	return h


## لا تحت الطريق ولا خلف حافته: ترتفع الكاميرا بنعومة حتى يخلو الخط بينها وبين ما تنظر إليه.
func _clear(focus: Vector3, want: Vector3, me: Runner, top: float, dt: float) -> Vector3:
	var need := 0.0
	for k in [1.0, 0.8, 0.6, 0.4]:
		var at := focus.lerp(want, k)
		need = maxf(need, (_floor(at, me, top) + 0.30 + 0.35 * k - at.y) / k)
	_lift = need if _lift < 0.0 else lerpf(_lift, need, 1.0 - exp(-dt * (16.0 if need > _lift else 3.0)))
	return want + Vector3.UP * minf(maxf(_lift, need - 0.35), 4.5)


# ------------------------------------------------------------------ الضربة
# كما طلبها علي: تبطئ الكاميرا، يتلقى المنافس الضربة ويسقط، ثم ينهض ويكمل السباق. كل ما يُعرض مسجّل من السباق نفسه.
const HIT_AFTER := 2.0

var _v := -1                  # من تلقى الضربة
var _a := -1                  # من ضربه
var _n := Vector3.RIGHT       # جهة الكاميرا، بمحاور الطريق (يمين، فوق، أمام)
var _cf := Vector3.ZERO


func _plan() -> void:
	_v = -1
	var o := int(_top[3])
	if not _top[2] in ["hit", "parry", "item"] or o < 0 or o >= race.logic.runners.size():
		return
	var me: Runner = race.runner
	var q: Runner = race.logic.runners[o]
	var d := race.data
	_apply(float(_top[0]))
	var pa := d.world(me.s, me.x, me.y)
	var pv := d.world(q.s, q.x, q.y)
	if q.state == Runner.State.FALLING or q.out or not d.solid_at(q.s, q.x):
		_apply(_p)
		return
	_v = o
	_a = race.logic.player
	var fw := d.forward(q.s)
	var rt := d.right_flat(q.s)
	# من الجهة التي فيها الضحية أقرب إلى الكاميرا، ومن الأمام قليلًا كي تُرى الوجوه، وفوق الطريق ما أمكن
	var best_n := 1e9
	for sd in [1.0, -1.0]:
		var n: Vector3 = (rt * float(sd) + fw * 0.62).normalized()
		var f := (pa + pv) * 0.5 + Vector3.UP
		var at := f + n * 4.4
		var cost := maxf(_floor(at, me, pv.y) + 0.6 - at.y, 0.0)
		cost += maxf(absf((at - d.center(me.s)).dot(rt)) - d.half_w(me.s), 0.0) * 0.35
		cost -= signf((pv - pa).dot(rt)) * float(sd) * clampf(absf((pv - pa).dot(rt)), 0.0, 1.0) * 0.8
		if cost < best_n:
			best_n = cost
			_n = Vector3(float(sd), 0.0, 0.62).normalized()
	_cf = Vector3.INF
	_apply(_p)


func _calm_down() -> void:
	if _v < 0:
		return
	for i in [_v, _a]:
		var f := race._foxy_of(i)
		if f is FoxyGLB:
			(f as FoxyGLB)._star_t = 0.0
			(f as FoxyGLB)._end_down()


## الاثنان في الصورة حتى الضربة، ثم تبقى مع الساقط حتى ينهض ويركض.
func _hit_cam(dt: float) -> void:
	var d := race.data
	var q: Runner = race.logic.runners[_v]
	var h := _p - float(_top[0])
	var pv := race._foxy_of(_v).global_position
	var pa := race._foxy_of(_a).global_position
	var with := 0.45 * (1.0 - smoothstep(0.10, 0.60, h)) * (1.0 - smoothstep(4.0, 9.0, pa.distance_to(pv)))
	var focus := pv.lerp(pa, with) + Vector3.UP * lerpf(1.05, 0.80, smoothstep(0.2, 0.7, h))
	if _cf == Vector3.INF:
		_cf = focus
	_cf = _cf.lerp(focus, 1.0 - exp(-dt * 16.0))
	var side := d.right_flat(q.s) * _n.x + d.forward(q.s) * _n.z
	var dist := lerpf(6.2, 4.1, smoothstep(-1.4, -0.1, h)) + 0.9 * smoothstep(0.7, 1.6, h)
	var want := _cf + side * dist + Vector3.UP * lerpf(1.0, 0.45, smoothstep(-1.2, -0.1, h))
	race.cam.global_position = _clear(_cf, want, race.runner if absf(race.runner.s - q.s) < 30.0 else q, pv.y, dt)
	race.cam.look_at(_cf, Vector3.UP)
	race.cam.fov = lerpf(56.0, 47.0, smoothstep(-0.8, -0.05, h))
	race.sun.global_position = pv + Vector3(0, 30, 0)


func _camera(dt: float) -> void:
	if _v >= 0:
		_hit_cam(dt)
		return
	var me: Runner = race.runner
	var p := race.foxy.global_position
	_basis = _basis.orthonormalized().slerp(race.data.frame_at(me.s, me.x).basis.orthonormalized(), 1.0 - exp(-dt * 5.0))
	var focus := p + Vector3.UP * 1.0
	var o := int(_top[3])
	if o >= 0 and o < race.logic.runners.size():
		var q := race._foxy_of(o).global_position
		var near := 1.0 - smoothstep(3.0, 7.0, q.distance_to(p))
		focus = focus.lerp(q + Vector3.UP * 1.0, 0.32 * near)
	var u := clampf((_p - (float(_top[0]) - BEFORE)) / (BEFORE + AFTER), 0.0, 1.0)
	var an := deg_to_rad(lerpf(26.0, 128.0, smoothstep(0.12, 0.95, u))) * _side
	var dir := (-_basis.z).rotated(Vector3.UP, -an)
	var dist := lerpf(5.4, 3.9, smoothstep(0.2, 0.6, u))
	var want := focus + dir * dist + Vector3.UP * lerpf(0.9, 0.35, smoothstep(0.1, 0.6, u))
	want.y = maxf(want.y, p.y - (me.y - race.data.deck_h(me.s, me.x)) + 0.55)
	want = _clear(focus, want, me, p.y, dt)
	race.cam.global_position = want
	race.cam.look_at(focus, Vector3.UP)
	race.cam.fov = lerpf(56.0, 46.0, smoothstep(0.2, 0.6, u))
	race.sun.global_position = p + Vector3(0, 30, 0)
	race.runner.time = race.runner.time


# ------------------------------------------------------------------ الواجهة
func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 40
	add_child(_ui)
	var vp := get_viewport().get_visible_rect().size
	var k := vp.y / 720.0
	for y in [0.0, vp.y - 58.0 * k]:
		var bar := ColorRect.new()
		bar.color = Color(0.01, 0.02, 0.08, 0.92)
		bar.position = Vector2(0, y)
		bar.size = Vector2(vp.x, 58.0 * k)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(bar)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/hud/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(14, 6) * k
	logo.size = Vector2(230, 120) * k
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(logo)
	var l := UiKit.bold_label(Loc.t(TITLE.get(_top[2], "خط النهاية!")), int(54 * k), Color("ffe45a"), Color("4a1a00"), int(10 * k))
	l.size = Vector2(vp.x, 80 * k)
	l.position = Vector2(0, 52 * k)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.pivot_offset = l.size * 0.5
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(l)
	_btns = Control.new()
	_btns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_btns)
	if filming:
		return
	var back := UiKit.button(Loc.t("رجوع"), UiKit.C_BLUE_TOP, UiKit.C_BLUE_BOT, Vector2(230, 78) * k, int(34 * k))
	back.position = Vector2(vp.x * 0.5 - (260.0 if Play.on() else 115.0) * k, vp.y - 104 * k)
	back.pressed.connect(stop)
	_btns.add_child(back)
	if Play.on():
		var sh := UiKit.button(Loc.t("شارك المقطع"), UiKit.C_GREEN_TOP, UiKit.C_GREEN_BOT, Vector2(300, 78) * k, int(34 * k))
		sh.position = Vector2(vp.x * 0.5 - 10.0 * k, vp.y - 104 * k)
		sh.pressed.connect(func():
			_close_ui()
			_finish_view()
			play(true))
		_btns.add_child(sh)


func _close_ui() -> void:
	if _ui:
		_ui.queue_free()
		_ui = null


func _finish_view() -> void:
	_calm_down()
	playing = false
	filming = false
	Engine.time_scale = 1.0
	Engine.max_fps = int(_was.fps)
	for i in range(race.logic.runners.size()):
		_put(race.logic.runners[i], _keep[2][i], _keep[2][i], 0.0, _keep[3][i], _keep[1])
	race.cam.global_transform = _was.cam
	race.cam.fov = _was.fov
	race.hud.visible = _was.hud


func stop() -> void:
	if not playing:
		return
	_close_ui()
	_finish_view()
	Snd.duck(false)
	ended.emit()


# ------------------------------------------------------------------ الفيديو
const CLIP := "user://clips/crazy_rush.mp4"
const LINK := "https://play.google.com/store/apps/details?id=com.crazyrush.game"


## المقطع يُعرض مرة واحدة ويُصوَّر إطارًا إطارًا بخطوات متساوية، فيخرج ناعمًا مهما كان الهاتف بطيئًا.
func _film() -> void:
	DirAccess.make_dir_recursive_absolute("user://clips")
	var vs := get_viewport().get_texture().get_size()
	var h := 480
	var w := clampi(int(round(h * vs.x / vs.y / 16.0)) * 16, 640, 1152)
	var ok := Play.film_start(CLIP, w, h, FPS)
	Engine.max_fps = FPS
	var n := 0
	while playing and not _over() and n < 240:
		var k := _rate()
		Engine.time_scale = k
		_advance(k / FPS)
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or not playing:
			return
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(w, h, Image.INTERPOLATE_BILINEAR)
		ok = ok and Play.film_frame(im.get_data())
		n += 1
		await get_tree().process_frame
	ok = Play.film_end() and ok
	stop()
	var text := "%s\n%s" % [Loc.t("شاهد أجمل لقطة لي في Crazy Rush! هل تسبقني؟"), LINK]
	if not ok or not Play.share_file(CLIP, "video/mp4", text):
		Share.text(text)
	print("FILM ", ok, " frames=", n, " ", w, "x", h)
