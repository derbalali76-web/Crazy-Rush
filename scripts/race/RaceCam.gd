class_name RaceCam
extends RefCounted
## كاميرا السباق: تركب خلف المتسابق نفسه (لا خلف نقطة متأخرة عنه)، فيبقى قرب وسط الشاشة دائمًا، وما يتحرك هو العالم.
## كل حركة نابض حرج التخميد بحل دقيق: لا بداية مفاجئة ولا ارتداد، والنتيجة واحدة عند 30 و60 إطارًا.
## - تنظر إلى حيث يذهب الطريق (تسبق المنعطف)، وتلتفت وتميل قليلًا مع توجيهك.
## - تميل مع الصعود والهبوط، ولا تتمايل مع كل قفزة صغيرة.
## - الاهتزاز دوران قصير يخبو، لا إزاحة عشوائية.

const DIST := 4.85
const HEIGHT := 2.62            # يرى ما أمام المتسابق من فوق رأسه: لا يختبئ الصندوق خلفه
const PITCH := 0.160             # نحو 10.4 درجات إلى أسفل
const FOV := 60.0
const FOLLOW_X := 0.80           # قرب حافة الطريق تبقى الكاميرا أقرب قليلًا إلى الوسط
const LOOK_BACK := 2.0
const LOOK_FAR := 9.0            # متر: من هنا يؤخذ اتجاه الطريق
const LEAD := 0.0070             # التفات مع التوجيه (راديان لكل م/ث): نحو 3.5 درجات في أقصى سرعة جانبية
const TOP := 0.16                # أعلى موضع للمتسابق: 9 درجات فوق وسط الشاشة
const ASIDE := 1.35              # بجانب ممشى عالٍ: تبتعد عن جداره كي لا يغطي الصخر المتسابق
const LEAN := 0.0036             # ميل مع التوجيه: نحو درجتين

var d: TrackData
var pos := Vector3.ZERO
var look := Vector3.ZERO
var trauma := 0.0
var _f := {}                     # الاسم -> [القيمة، السرعة، آخر هدف]
var _px := 0.0
var _ps := 0.0
var _pa := Vector3.ZERO
var _cut := false
var _lock := -1                  # الطريق الذي سيدخله: تنظر إليه قبل أن يصل
var _t := 0.0
var _an := Vector3.ZERO           # النقطة التي تركب عليها، والمتسابق، في الإطار السابق
var _hr := Vector3.ZERO
var _bl := Vector3.ZERO           # بين طريقين متباعدي الاتجاه: فرق صغير يذوب بدل قفزة


## نابض حرج التخميد نحو هدف يتحرك بسرعة ثابتة خلال الإطار. feed: كم يعرف من سرعة الهدف (0 يتأخر عنه، 1 لا يتأخر).
func _sp(k: String, to: float, w: float, dt: float, feed := 0.5, step := 1e9) -> float:
	if not _f.has(k) or dt <= 0.0:
		if not _f.has(k):
			_f[k] = [to, 0.0, to]
		return _f[k][0]
	var q: Array = _f[k]
	var v: float = (to - q[2]) / dt
	var t0: float = q[2]
	if _cut or absf(to - q[2]) > step:      # قفزة في الهدف نفسه: يلحقها النابض دون أن يعدّها سرعة
		v = 0.0
		t0 = to
	var lag := 2.0 * v * (1.0 - feed) / w
	var y: float = q[0] - (t0 - lag)
	var yv: float = q[1] - v
	var e := exp(-w * dt)
	var c := (yv + w * y) * dt
	q[0] = to - lag + (y + c) * e
	q[1] = v + (yv - w * c) * e
	q[2] = to
	return q[0]


func _angle(k: String, to: float, w: float, dt: float, feed: float) -> float:
	if _f.has(k):      # أقصر التفاف
		to = _f[k][2] + wrapf(to - _f[k][2], -PI, PI)
	return _sp(k, to, w, dt, feed, 0.5)


## نقطة على الطريق بعد k متر من s: تكمل مستقيمة بعد طرف الطريق البديل، وعند البوابات التي ينقطع عندها الطريق.
func _pt(s: float, k: float) -> Vector3:
	var o := s + k
	var a := d.center(s)
	if s >= TrackData.BR:
		var b0 := TrackData.BR * floorf(s / TrackData.BR)
		var ln := float(d.branches[TrackData.br_of(s)].len) - 0.01
		var l := clampf(o - b0, 0.0, ln)
		var p := d.center(b0 + l)
		p.y += d.base_h(b0 + l, 0.0)
		var br: Dictionary = d.branches[TrackData.br_of(s)]
		if o - b0 > ln and not br.warp:      # بعد نهايته: الطريق الرئيسي الذي يلتحم به
			var m := float(br.s1) + o - b0 - ln
			var q := d.center(m) + d.right_flat(m) * float(br.x1)
			q.y += d.base_h(m, 0.0)
			return q
		return p + d.forward(b0 + l) * (o - b0 - l)
	if _lock >= 0 and o > float(d.branches[_lock].s0) and k > 0.0:
		var bl := TrackData.br_s(_lock, o - float(d.branches[_lock].s0))
		var bp := d.center(bl) - d.right_flat(bl) * float(d.branches[_lock].x0)
		bp.y += d.base_h(bl, 0.0)
		return bp
	var e := d.center(o)
	if (e - a).length() > absf(k) * 1.25 + 0.5:
		e = a + d.forward(s) * k
		e.y += d.base_h(s, 0.0)
		return e
	e.y += d.base_h(maxf(o, 0.0), 0.0)
	return e


func snap() -> void:
	_f.clear()
	_bl = Vector3.ZERO
	_an = Vector3.INF


## الطريق ينعطف والكاميرا خلف المتسابق: كانت تدخل جدار الممشى العالي بجانبه فتظهر الصورة من داخل الصخر. تُدفع إلى خارجه.
func _wall(r: Runner, s: float, dist: float, p: Vector3, deck: float, dt: float) -> Vector3:
	var push := 0.0
	var sb := maxf(s - dist, 0.0)
	var rt := d.right_flat(sb if s < TrackData.BR else s)
	if d.has_heights and s < TrackData.BR:
		var xc := (p - d.center(sb)).dot(rt)
		var c := TrackData.col_of(r.x)
		for dir in [-1, 1]:
			var nb: int = c + dir
			if nb < 0 or nb > 2:
				continue
			for q in [1.5, 0.0, -1.5, -3.0]:
				if d.deck_h(maxf(sb - float(q), 0.0), TrackData.COLX[nb]) > maxf(p.y - d.center(sb).y - 1.2, deck + 1.0):
					var lim: float = (TrackData.COLX[c] + TrackData.COLX[nb]) * 0.5 - dir * WALL_GAP
					if (xc - lim) * dir > 0.0:
						push = lim - xc
					break
	return rt * _sp("wall", push, 9.0, dt, 0.6)


const WALL_GAP := 1.35


## جدار ممشى عالٍ على يمين المتسابق أو يساره قريبًا منه: إلى أين تزاح الكاميرا (بين جدارين لا تزاح).
func _aside(r: Runner) -> float:
	if not d.has_heights or r.s >= TrackData.BR or r.state == Runner.State.FALLING:
		return 0.0
	var c := TrackData.col_of(r.x)
	var h := d.deck_h(r.s, r.x)
	var out := 0.0
	for dir in [-1, 1]:
		var nb: int = c + dir
		if nb < 0 or nb > 2:
			continue
		for q in [-4.0, 0.0, 5.0]:
			var ss := r.s + float(q)
			if ss > 0.0 and d.deck_h(ss, TrackData.COLX[nb]) - h > 1.5 and d.deck_h(ss, r.x) - h < 0.7:
				out -= ASIDE * dir
				break
	return out


var dodge := 0.0                 # انزياح جانبي حين يصطف المطارد خلف اللاعب تمامًا، كي لا يغطيه
var chase := 0.0                 # 0..1 خلفه من سيلكمه: تبتعد وترتفع ليظهر المطارد على الشاشة
var calm := false                # للقياس


func shake(v: float) -> void:
	if calm:
		return
	trauma = maxf(trauma, clampf(v * 1.7, 0.0, 1.0))


## boost 0..1، pull إضافة للمسافة (لقطة النهاية)، zoom إضافة لزاوية العدسة.
func update(r: Runner, dt: float, boost := 0.0, pull := 0.0, zoom := 0.0) -> Transform3D:
	_t += dt
	var s := r.s
	var here := d.world(s, r.x, 0.0)
	here += r.join_off
	var spot := here + Vector3.UP * d.deck_h(s, r.x)      # مع ارتفاع السطح: كانت الكاميرا تقفز عند كل مفترق يختلف فيه ارتفاع الطريقين
	if (spot - _pa).length() > 60.0 * dt + 2.5:      # انتقل عبر بوابة: لقطة جديدة لا طيران
		snap()
	_pa = spot
	var down := r.state == Runner.State.FALLING and not r.rescue
	# الجانب
	if absf(r.x - _px) > 1.2 or (s >= TrackData.BR) != (_ps >= TrackData.BR):      # تغيّر الطريق فتغيّر معنى x لا مكان المتسابق
		if _f.has("x"):
			_f.x[0] += r.x - _px
			_f.x[2] = r.x
	_cut = (s >= TrackData.BR) != (_ps >= TrackData.BR)      # الهدف قفز لأن اسم الطريق تغيّر: لا تُحسب القفزة سرعة
	_px = r.x
	_ps = s
	_lock = r.lock_k if s < TrackData.BR else -1
	var off := _sp("off", r.x * (1.0 - FOLLOW_X), 5.0, dt, 0.5, 0.3)
	var cx := _sp("x", r.x, 10.0, dt, 0.62) - off
	cx += _sp("aside", _aside(r), 3.6, dt, 0.0) + _sp("dodge", dodge, 4.5, dt, 0.0)
	var vx := clampf((r.side_v() - r.shove_v) * r.rate, -9.0, 9.0)
	var steer := 0.0 if r.state in [Runner.State.FINISHED, Runner.State.WAIT, Runner.State.FALLING] else vx
	var lead := _sp("lead", steer * LEAD, 5.5, dt, 0.0)
	# الاتجاه والانحدار: من قاطع طويل على الطريق أمامه
	var a := _pt(s, -LOOK_BACK)
	var b := _pt(s, LOOK_FAR)
	var v := b - a
	var flat := Vector2(v.x, v.z).length()
	var yaw := _angle("yaw", atan2(-v.x, -v.z), 7.5, dt, 0.45) - lead
	var ck := d.curl(s) * CityTrack.TUBE_R if TrackData.is_city() and s < TrackData.BR else 0.0
	var slope := _sp("slope", clampf(atan2(v.y, flat), -0.36, 0.36) * 0.86, 4.5, dt, 0.4)
	# الارتفاع: الأرض تحته بنعومة، والقفزة العادية لا ترفع الكاميرا إلا قليلًا
	var deck := d.deck_h(s, r.x)
	var rel := r.y - deck
	if rel < 0.0:
		rel = 0.0 if r.is_grounded() else maxf(rel, -0.2 if r.rescue else -0.9) * 0.3
	else:
		rel = minf(rel, 1.5) * 0.28 + maxf(rel - 1.5, 0.0) * 0.92
	if down:
		rel = minf(rel, 0.0)
	var hop := _sp("hop", rel, 8.0, dt, 0.4)
	var gy := _sp("gy", here.y + deck, 9.0, dt, 0.95, 0.6)
	var an := d.world(s, cx, 0.0) + r.join_off
	an.y = gy + hop
	_bl *= exp(-4.0 * dt)
	if _cut and _an != Vector3.INF:
		_bl = _an + here - _hr - an
		_bl.y = 0.0
		_bl = _bl.limit_length(1.2)
	an += _bl
	_an = an
	_hr = here
	var up := Vector3.UP
	if ck > 0.01:      # الأنبوب: فوق المتسابق على جداره
		an = an.lerp(d.world(s, cx, deck + hop), ck)
		up = Vector3.UP.lerp(d.frame_at(s, cx).basis.y, ck * 0.82).normalized()
	var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
	dir = (dir - up * dir.dot(up)).normalized()
	var rt := dir.cross(up).normalized()
	var fwd := dir * cos(slope) + up * sin(slope)
	var over := fwd.rotated(rt, PI * 0.5)
	var air := 1.0 if r.winging else 0.0
	var ride := 1.0 if r.mounted else 0.0
	var spd := clampf((r.speed - Runner.BASE_SPEED) * 0.09, -0.35, 0.7)
	var dist := _sp("dist", DIST + spd + boost * 0.55 + air * 0.7 + ride * 0.5 + pull, 5.0, dt, 0.0)
	var high := _sp("high", HEIGHT + air * 0.5 + ride * 0.7 + (0.18 if r.state == Runner.State.SLIDE else 0.0), 5.0, dt, 0.0)
	var ch := _sp("chase", chase, 3.6, dt, 0.0)
	dist += ch * 2.0
	high += ch * 1.9      # من فوق رأس المطارد: لا يحجب اللاعب ولا الطريق
	var p := an - fwd * dist + over * high
	# لا تحت سطح الطريق خلفه، ولا فوق سقف النفق
	var need := 0.0
	if not down and ck < 0.3:
		need = maxf(_pt(s, -dist).y + 1.65 - p.y, 0.0)
	p.y += _sp("lift", need, 9.0, dt, 0.8)
	if d.has_heights:
		var cl := d.ceiling_at(s, r.x)
		if cl < INF:
			p.y = minf(p.y, d.center(s).y + cl - 0.8)
	if not down and ck < 0.01:
		p += _wall(r, s, dist, p, deck, dt)
	# ينظر أمامه بزاوية ثابتة عن الطريق: لا تتأرجح مع القفزات
	var gaze := fwd.rotated(rt, -PITCH - ch * 0.125)
	# في القفزات الكبيرة ترفع رأسها كي لا يخرج المتسابق من أعلى الشاشة
	var seen := (d.world(s, r.x, r.y + 1.0) - p).normalized()
	var high_up := asin(clampf(seen.dot(gaze.cross(-rt).normalized()), -1.0, 1.0))
	gaze = gaze.rotated(rt, _sp("aim", maxf(high_up - TOP, 0.0) if not down else 0.0, 11.0, dt, 0.85))
	var bs := Basis.looking_at(gaze, up)
	var lean := _sp("lean", -steer * LEAN, 6.0, dt, 0.0) - _sp("bank", d.bank_at(s) * 0.5 * (1.0 - clampf(ck, 0.0, 1.0)), 5.0, dt, 0.5)
	var sh := Vector3.ZERO
	if trauma > 0.0:
		var q := trauma * trauma
		trauma = maxf(trauma - dt * 1.9, 0.0)
		sh = Vector3(sin(_t * 71.0) + 0.5 * sin(_t * 113.0 + 1.0), sin(_t * 83.0 + 2.0) + 0.5 * sin(_t * 127.0), sin(_t * 61.0 + 4.0)) * q * Vector3(0.024, 0.018, 0.030)
	bs = bs * Basis.from_euler(Vector3(sh.x, sh.y, lean + sh.z))
	pos = p
	look = p + gaze * (dist + 7.0)
	fov = _sp("fov", FOV + clampf(r.speed - Runner.BASE_SPEED, 0.0, 9.0) * 0.35 + boost * 5.0 + zoom, 5.5, dt, 0.0)
	return Transform3D(bs, p)


var fov := FOV
