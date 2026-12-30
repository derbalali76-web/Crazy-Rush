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
	if _c >= 0.0:
		return 1.0
	var d := absf(_p - float(_top[0]) - 0.08)
	return lerpf(SLOW, 1.0, smoothstep(0.22, 0.55, d))


## تستدعيه Race كل إطار بدل المحاكاة.
func step(delta: float) -> void:
	if not filming:
		Engine.time_scale = _rate()
		_advance(delta)


func _advance(dt: float) -> void:
	if _c >= 0.0:
		_comic(dt)
		return
	_p += dt
	_apply(_p)
	while _next < _ev.size() and float(_ev[_next][0]) <= _p:
		_fire(_ev[_next][1], _ev[_next][2])
		_next += 1
	for i in range(race.logic.runners.size()):
		var r: Runner = race.logic.runners[i]
		var f := race._foxy_of(i)
		f.visible = not r.out and race.data.apart(r.s, race.runner.s) < 60.0
		f.set_process(f.visible)
		if f.visible:
			race._pose_foxy(f, r)
	_camera(dt)
	race._update_fx(dt)
	race.view.update_hammers(race.runner.time)
	if _v >= 0 and _p >= float(_top[0]):
		_launch()
	elif not filming and _over():
		_again()


## انتهى المقطع؟
func _over() -> bool:
	return _c > C_END if _v >= 0 else _p > minf(float(_top[0]) + AFTER, float(_fr[-1][0]) - 0.02)


## يعيدها من أولها حتى يختار اللاعب.
func _again() -> void:
	_calm_down()
	_p = maxf(float(_top[0]) - BEFORE, 0.05)
	_next = 0
	while _next < _ev.size() and float(_ev[_next][0]) < _p:
		_next += 1
	_lift = -1.0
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
			f.start_punch(a[1], a[2], a[3])
			_sfx(int(a[0]), "swing", -7.0)
		"wind": f.start_wind(a[1])
		"jump": f.notify_jump()
		"land": f.notify_land(a[1])
		"stumble": f.notify_hit(a[1])
		"hit":
			f.notify_hit(a[2], a[3])
			race.fx.impact(f, (race._foxy_of(int(a[1])).global_position - f.global_position) * 0.35 + Vector3(0, 1.15, 0), a[2] > 1.2, true)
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


# ------------------------------------------------------------------ الضربة المضحكة
# كانت الكاميرا على جهة الضارب فتختبئ الضحية خلفه لحظة اللكمة ثم تخرج من الصورة. الآن الاثنان في الصورة من الجانب،
# يتجمّد العالم عند الضربة، وتطير الضحية متقلّبة ككرة، ترتطم وترتد وتدوخ، والضارب يحتفل خلفها. للعرض فقط: لا شيء من هذا يمس السباق.
const STOP := 0.42            # تجمّد الضربة
const FLY := 1.35             # الطيران
const C_END := 4.75
const FLY_H := 2.3
const FLY_D := 3.4

var _c := -1.0                # ساعة المشهد بعد الضربة
var _v := -1                  # من يطير
var _a := -1                  # من ضربه
var _near := true             # الضارب قريب (لكمة) لا رمية من بعيد
var _dir := Vector3.FORWARD   # اتجاه الطيران
var _n := Vector3.RIGHT       # جهة الكاميرا
var _p0 := Vector3.ZERO
var _p1 := Vector3.ZERO
var _b0 := Basis()
var _ba := Basis()
var _cp := Vector3.ZERO
var _cf := Vector3.ZERO
var _done := 0


func _plan() -> void:
	_v = -1
	_c = -1.0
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
	_near = pa.distance_to(pv) < 6.0
	var line := (pv - pa) if _near else fw
	line.y = 0.0
	line = line.normalized() if line.length() > 0.3 else fw
	# أين تقع: مع اتجاه الضربة، وما منعته حافة الطريق منه يذهب إلى الأمام
	var rl := d.rails(q.s)
	var x1 := clampf(q.x + line.dot(rt) * FLY_D, rl.x + 0.5, rl.y - 0.5)
	var ds := line.dot(fw)
	var left := sqrt(maxf(FLY_D * FLY_D - (x1 - q.x) * (x1 - q.x), 0.0))
	var s1 := q.s
	for k in [1.0, 0.7, -1.0, 0.4, -0.6, 0.0]:
		s1 = q.s + left * float(k) * (-1.0 if ds < -0.5 else 1.0)
		if s1 > 1.0 and TrackData.br_of(s1) == TrackData.br_of(q.s) and d.solid_at(s1, x1) and absf(d.deck_h(s1, x1) - d.deck_h(q.s, q.x)) < 1.6:
			break
	_p0 = pv
	_p1 = d.world(s1, x1, d.deck_h(s1, x1))
	_dir = _p1 - _p0
	_dir.y = 0.0
	_dir = _dir.normalized() if _dir.length() > 0.3 else line
	# من الجانب، ومن أمام المتسابقين إن أمكن كي تُرى الوجوه
	var best_n := 1e9
	for sd in [1.0, -1.0]:
		var n := Vector3.UP.cross(line) * float(sd)
		if absf(n.dot(fw)) < 0.6:      # يركضان واحدا خلف الآخر: من الجانب مع ميل إلى الأمام
			n = (n + fw * 0.55).normalized()
		var f := (pa + pv) * 0.5 + Vector3.UP
		var at := f + n * 4.2
		var cost := maxf(_floor(at, me, pv.y) + 0.6 - at.y, 0.0) - n.dot(fw) * 1.6
		var side_x := (at - d.center(me.s)).dot(rt)
		cost += maxf(absf(side_x) - d.half_w(me.s), 0.0) * 0.25
		if cost < best_n:
			best_n = cost
			_n = n
	_apply(_p)


func _launch() -> void:
	_c = 0.0
	_done = 0
	var f := race._foxy_of(_v)
	_b0 = f.global_transform.basis.orthonormalized()
	_ba = race._foxy_of(_a).global_transform.basis.orthonormalized()
	_p0 = f.global_position
	_cp = race.cam.global_position
	_cf = _mid()
	for i in range(race.logic.runners.size()):
		if i != _v and i != _a:
			race._foxy_of(i).set_process(false)


func _calm_down() -> void:
	if _c < 0.0:
		return
	_c = -1.0
	race._foxy_of(_a).stop_emote()
	var f := race._foxy_of(_v)
	if f is FoxyGLB:
		f._star_t = 0.0
		if f.face != null:
			f.face.dizzy = false


func _mid() -> Vector3:
	var pv := race._foxy_of(_v).global_position
	var pa := race._foxy_of(_a).global_position
	return (pv.lerp(pa, 0.42) if _near else pv) + Vector3.UP * 1.05


func _comic(dt: float) -> void:
	_c += dt
	var f := race._foxy_of(_v)
	var g := race._foxy_of(_a)
	var land := STOP + FLY
	var pos := _p0
	var rot := Basis.IDENTITY
	var sq := Vector3.ONE
	var pivot := 1.0
	f.visible = true
	f.run_speed = 0.0
	if _c < STOP:      # تجمّد: ينضغط ويرتجف
		var u := _c / STOP
		pos += _dir * (0.18 * u) + Vector3(sin(_c * 95.0), 0, cos(_c * 83.0)) * 0.05 * (1.0 - u)
		sq = Vector3(1.0 + 0.24 * sin(u * PI), 1.0 - 0.26 * sin(u * PI), 1.0 + 0.24 * sin(u * PI))
		f.anim = Foxy.Anim.STUMBLE
	elif _c < land:      # يطير متقلّبًا
		var u := (_c - STOP) / FLY
		pos = _p0.lerp(_p1, u) + Vector3.UP * FLY_H * 4.0 * u * (1.0 - u)
		var ax := Vector3.UP.cross(_dir).normalized()
		rot = Basis(ax, u * TAU * 2.0) * Basis(Vector3.UP, u * TAU)
		var st := 0.16 * (1.0 - absf(2.0 * u - 1.0))
		sq = Vector3(1.0 - st * 0.5, 1.0 + st, 1.0 - st * 0.5)
		f.anim = Foxy.Anim.FALL
		if _done < 1:
			_done = 1
			Snd.sfx("fall", -7.0, 1.25)
	else:      # يرتطم، يرتد مرة، ثم يدوخ واقفًا
		var u := _c - land
		var hop := maxf(sin(clampf(u / 0.42, 0.0, 1.0) * PI), 0.0) * 0.75 if u > 0.10 else 0.0
		pos = _p1 + Vector3.UP * hop
		var k := exp(-u * 4.2) * cos(u * 17.0)
		sq = Vector3(1.0 + 0.42 * k, 1.0 - 0.50 * k, 1.0 + 0.42 * k)
		var diz := smoothstep(0.4, 0.9, u)
		var eye_l := race.cam.global_basis.x
		eye_l.y = 0.0
		eye_l = eye_l.normalized()
		var eye_f := eye_l.cross(Vector3.UP)
		rot = Basis(eye_f, sin(u * 5.6) * 0.27 * diz) * Basis(eye_l, cos(u * 4.1) * 0.13 * diz)
		var fall := clampf((u - 1.75) / 0.30, 0.0, 1.0)      # ثم يسقط على ظهره كاللوح
		if fall > 0.0:
			var tip := fall * fall * 1.45
			if u > 2.05:
				tip -= absf(sin((u - 2.05) * 13.0)) * 0.20 * exp(-(u - 2.05) * 6.0)
			rot = rot.slerp(Basis(eye_l, -tip), fall)
			pos += Vector3.UP * 0.22 * fall
			if u > 2.05 and _done < 4:
				_done = 4
				race.fx.ring(Transform3D(Basis.IDENTITY, _p1), Color("ffe9b0"), 1.8)
				Snd.sfx("hit", -9.0, 0.8)
		pivot = 0.0
		f.anim = Foxy.Anim.IDLE
		if _done < 2:
			_done = 2
			f.notify_hit(1.6, 1.0)
			if f is FoxyGLB:
				f._star_t = 3.4
				if f.face != null:
					f.face.dizzy = true
			race.fx.ring(Transform3D(Basis.IDENTITY, _p1), Color("ffe9b0"), 2.6)
			race._spark(_p1 + Vector3.UP * 0.4)
			Snd.sfx("hit", -2.0)
			Snd.voice(race.char_of(_v), "hurt", -2.0, 0)
		if _done < 3 and u > 0.45:
			_done = 3
			g.start_emote()
			Snd.voice(race.char_of(_a), "laugh", -1.0, 0)
	# الوجه نحو الكاميرا بعد السقوط
	var face := _b0
	var to := race.cam.global_position - pos
	to.y = 0.0
	if to.length() > 0.5:
		var look := Basis.looking_at(to.normalized(), Vector3.UP)
		face = _b0.slerp(look, smoothstep(STOP, land, _c))
		if _near and _c > land:
			g.anim = Foxy.Anim.IDLE
			g.run_speed = 0.0
			var tg := race.cam.global_position - g.global_position
			tg.y = 0.0
			var ground := g.global_position
			ground.y = minf(ground.y, lerpf(ground.y, race.data.world(race.runner.s, race.runner.x, race.data.deck_h(race.runner.s, race.runner.x)).y, minf(dt * 12.0, 1.0)))
			g.global_transform = Transform3D(_ba.slerp(Basis.looking_at(tg.normalized(), Vector3.UP), smoothstep(land, land + 0.4, _c)), ground)
	g.set_process(_c < 0.16 or _c > land)      # يكتمل مدّ ذراعه ثم يتجمد
	f.set_process(true)
	var up := Vector3.UP * pivot
	f.global_transform = Transform3D(rot * face * Basis.from_scale(sq), pos + up - rot * up)
	race._update_fx(dt)
	_comic_cam(dt, pos, land)
	if not filming and _over():
		_again()


func _comic_cam(dt: float, pos: Vector3, land: float) -> void:
	var me: Runner = race.runner
	var pa := race._foxy_of(_a).global_position
	var focus := pos + Vector3.UP * 1.0
	var want := _cp
	var fov := 46.0
	var rate := 7.0
	if _c < STOP:      # تقترب من الوجه لحظة الضربة
		focus = _mid().lerp(focus, 0.65)
		want = focus + _n * 3.3 + Vector3.UP * 0.3
		fov = lerpf(46.0, 38.0, smoothstep(0.0, 0.16, _c))
		rate = 14.0
	elif _c < land:      # تتبعه في الهواء والضارب خلفه ما أمكن
		if _near:
			focus = focus.lerp(pa + Vector3.UP, 0.22)
		want = _p0.lerp(_p1, 0.5) + _n * 5.6 + _dir * 1.2 + Vector3.UP * 1.7
		fov = 54.0
		rate = 5.0
	else:      # الدائخ أمامنا والضاحك وراءه
		var back := (pos - pa)
		back.y = 0.0
		back = back.normalized() if _near and back.length() > 0.5 else _n
		want = _p1 + (back * 0.62 + _n * 0.78).normalized() * 3.7 + Vector3.UP * 1.25
		focus = _p1 + Vector3.UP * 1.05
		if _near:
			focus = focus.lerp(pa + Vector3.UP * 1.05, 0.18)
		fov = 47.0
		rate = 4.0
	_cf = _cf.lerp(focus, 1.0 - exp(-dt * rate * 1.6))
	_cp = _cp.lerp(want, 1.0 - exp(-dt * rate))
	var at := _clear(_cf, _cp, me, maxf(_p0.y, _p1.y), dt)
	if _c < 0.30:
		at += Vector3(sin(_c * 120.0), cos(_c * 97.0), 0) * 0.05 * (1.0 - _c / 0.30)
	var h := maxf(_c - land, 0.0)
	if h > 0.0 and h < 0.25:
		at.y += sin(h * 90.0) * 0.06 * (1.0 - h / 0.25)
	race.cam.global_position = at
	race.cam.look_at(_cf, Vector3.UP)
	race.cam.fov = lerpf(race.cam.fov, fov, 1.0 - exp(-dt * 9.0))
	race.sun.global_position = pos + Vector3(0, 30, 0)


func _camera(dt: float) -> void:
	if _v >= 0:      # قبل الضربة: الاثنان في الصورة من الجانب
		var u0 := clampf((_p - (float(_top[0]) - BEFORE)) / BEFORE, 0.0, 1.0)
		var f0 := _mid()
		var turn := lerpf(0.62, 0.0, smoothstep(0.0, 0.8, u0))
		var fwd := race.data.forward(race.runner.s)
		var n0 := _n.slerp((_n * 0.55 + fwd).normalized(), turn) if _n.dot(fwd) < 0.95 else _n
		var w0 := f0 + n0 * lerpf(6.4, 3.9, smoothstep(0.1, 0.9, u0)) + Vector3.UP * lerpf(1.1, 0.35, smoothstep(0.1, 0.9, u0))
		race.cam.global_position = _clear(f0, w0, race.runner, race.foxy.global_position.y, dt)
		race.cam.look_at(f0, Vector3.UP)
		race.cam.fov = lerpf(54.0, 46.0, smoothstep(0.3, 0.9, u0))
		race.sun.global_position = f0 + Vector3(0, 30, 0)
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
