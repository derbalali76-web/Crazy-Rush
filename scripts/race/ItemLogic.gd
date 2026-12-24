class_name ItemLogic
extends RefCounted
## أدوات السباق: صناديق هدايا على الطريق، أداة واحدة في اليد، وإطلاقها على المتسابقين. منطق بحت بلا رسوم.

signal picked(who: int, item: String)
signal used(who: int, item: String)
signal hit(victim: int, by: int, item: String)
signal blocked(victim: int, item: String)
signal splashed(s: float, x: float)

const NAMES := {
	"coconut": "جوزة هند", "bees": "سرب النحل", "balloon": "بالون ماء", "slime": "بركة لزجة",
	"chili": "فلفل حار", "bubble": "فقاعة واقية", "cloud": "سحابة الرعد",
}
## فرص كل أداة حسب المركز: المتصدر يأخذ دفاعًا، والمتأخر يأخذ ما يعيده إلى المنافسة.
const ODDS := [
	{"bubble": 34, "slime": 40, "balloon": 14, "coconut": 12},
	{"coconut": 28, "balloon": 20, "slime": 16, "bubble": 16, "chili": 12, "bees": 8},
	{"coconut": 22, "bees": 22, "chili": 20, "balloon": 18, "bubble": 10, "slime": 8},
	{"chili": 28, "bees": 25, "cloud": 20, "coconut": 16, "balloon": 11},
]
const BOX_R := 1.45
const BOX_R_FREE := 1.7        # للاعب الذي يتبع إصبعه: لا يمر بجانب الصندوق ملامسًا له دون أن يأخذه
const BOX_BACK := 3.5          # عودة الصندوق
const ROLL := 0.9              # دوران الأيقونات قبل ظهور الأداة
const COCO_V := 31.0
const BEE_V := 33.0
const LOB_T := 0.85
const SAFE := 3.0              # لا تصيب الأدوات المتسابق نفسه مرتين متقاربتين

var logic: RaceLogic
var boxes: Array = []          # {s, x, off}
var shots: Array = []          # {k, s, x, h, t, owner, target, s0, x0, s1, x1}
var storms: Array = []         # {target, by, t}
var enabled := true
var auto_player := false       # لأدوات التصوير
var _rng := RandomNumberGenerator.new()
var _think: Array = []         # للآليين: زمن قبل الاستعمال، ومهلة قصوى


func _init(p_logic: RaceLogic, seed_v: int) -> void:
	logic = p_logic
	_rng.seed = seed_v * 7 + 13
	for b in logic.runners[logic.player].track.boxes:
		boxes.append({"s": b.s, "x": b.x, "off": 0.0, "y": b.get("y", -1.0)})
	for i in range(RaceLogic.RACERS):
		_think.append(Vector2.ZERO)


var _box_bin := {}


## صناديق قريبة فقط بدل المرور على كل صناديق الحلبة لكل متسابق.
func _near_boxes(s: float) -> Array:
	if _box_bin.is_empty():
		for b in boxes:
			TrackData._put(_box_bin, float(b.s) - 2.0, float(b.s) + 2.0, b)
		if _box_bin.is_empty():
			_box_bin[-999999] = []
	return _box_bin.get(int(floorf(s / TrackData.BIN)), [])


func rank_of(i: int) -> int:
	return logic.standings().find(i)


static func pick(rank: int, rng: RandomNumberGenerator) -> String:
	var o: Dictionary = ODDS[clampi(rank, 0, ODDS.size() - 1)]
	var total := 0
	for k in o:
		total += int(o[k])
	var q := rng.randi() % total
	for k in o:
		q -= int(o[k])
		if q < 0:
			return k
	return "coconut"


## يُستدعى قبل خطوة كل متسابق: زر الأداة، والالتقاط، ودوران الأيقونات.
func pre_step(i: int, dt: float) -> void:
	var r := logic.runners[i]
	if not enabled or r.state == Runner.State.WAIT or r.state == Runner.State.FINISHED:
		return
	r.t_item_safe = maxf(r.t_item_safe - dt, 0.0)
	r.t_bubble = maxf(r.t_bubble - dt, 0.0)
	r.t_chili = maxf(r.t_chili - dt, 0.0)
	if r.t_roll > 0.0:
		r.t_roll -= dt
		if r.t_roll <= 0.0:
			r.item = r.next_item
			_think[i] = Vector2(_rng.randf_range(0.8, 3.0), _rng.randf_range(7.0, 11.0))
			picked.emit(i, r.item)
	if (r.item == "" and r.t_roll <= 0.0) or i == logic.player:
		for b in _near_boxes(r.s):
			if b.off <= 0.0 and absf(r.s - float(b.s)) < 1.2 and absf(r.x - float(b.x)) < (BOX_R_FREE if r.lanes else BOX_R) and (r.y - r.track.deck_h(r.s, r.x) < 2.6 if float(b.y) < 0.0 else absf(r.y - r.track.deck_h(r.s, r.x) + 0.6 - float(b.y)) < 1.7) and r.state != Runner.State.FALLING:
				b.off = BOX_BACK
				if logic.online():
					logic.outbox.call(i, ["bx", boxes.find(b)], -1)
				if r.item != "" or r.t_roll > 0.0:      # يده ممتلئة: الصندوق يُؤكل أيضًا ويعطي عملات
					r.coins_got += 3
					picked.emit(i, "full")
					break
				r.next_item = pick(rank_of(i), _rng)
				r.t_roll = ROLL
				picked.emit(i, "")
				break
	if r.item == "" or r.state == Runner.State.FALLING:
		r.input.item = false
		return
	if logic.ais[i] != null or auto_player:
		_ai(i, r, dt)
	if r.input.item:
		r.input.item = false
		use(i)


func _ahead(i: int, reach: float, same_route := true) -> int:
	var a := logic.runners[i]
	var best := -1
	var bd := reach
	for j in range(RaceLogic.RACERS):
		var v := logic.runners[j]
		if j == i or v.state == Runner.State.FINISHED:
			continue
		var ds := (v.s - a.s) if same_route else (v.prog() - a.prog())
		if ds > 1.0 and ds < bd:
			bd = ds
			best = j
	return best


func _ai(i: int, r: Runner, dt: float) -> void:
	var th: Vector2 = _think[i] - Vector2(dt, dt)
	_think[i] = th
	if th.x > 0.0 or r.state == Runner.State.STUMBLE:
		return
	var go := th.y <= 0.0
	match r.item:
		"coconut":
			var j := _ahead(i, 30.0)
			go = go or (j >= 0 and absf(logic.runners[j].x - r.x) < 3.0)
		"balloon":
			go = go or _ahead(i, 34.0) >= 0
		"bees", "cloud":
			go = go or _ahead(i, 400.0, false) >= 0
		"slime":
			for v in logic.runners:
				if v != r and r.s - v.s > 3.0 and r.s - v.s < 16.0:
					go = true
		"chili", "bubble":
			go = true
	if go:
		r.input.item = true


func use(i: int) -> void:
	var r := logic.runners[i]
	var k := r.item
	r.item = ""
	var made := [shots.size(), logic.traps.size(), storms.size()]
	_launch(i, r, k)
	if logic.online():      # ما أُطلق يظهر عند الجميع، وصاحب كل متسابق يقرر إصابته
		logic.outbox.call(i, ["use", k, shots.slice(made[0]), logic.traps.slice(made[1]), storms.slice(made[2])], -1)
	used.emit(i, k)


func _launch(i: int, r: Runner, k: String) -> void:
	match k:
		"coconut":
			shots.append({"k": k, "s": r.s + 1.2, "x": r.x, "h": 0.5, "t": 2.8, "owner": i, "target": _ahead(i, 45.0), "lap": r.lap})
		"bees":
			shots.append({"k": k, "s": r.s + 1.0, "x": r.x, "h": 1.6, "t": 7.0, "owner": i, "target": _ahead(i, 9999.0, false), "lap": r.lap})
		"balloon":
			var j := _ahead(i, 36.0)
			var s1 := r.s + 20.0
			var x1 := r.x
			if j >= 0:      # نحو موضع الخصم بعد زمن الطيران
				s1 = logic.runners[j].s + logic.runners[j].speed * LOB_T
				x1 = logic.runners[j].x
			shots.append({"k": k, "s": r.s, "x": r.x, "h": 1.4, "t": LOB_T, "owner": i, "target": j, "s0": r.s, "x0": r.x, "s1": s1, "x1": x1})
		"slime":
			for q in [-1.5, 1.5]:
				var ts := r.s - 1.8
				if r.track.solid_at(ts, clampf(r.x + q, -5.0, 5.0)):
					logic.traps.append({"s": ts, "x": r.x + q, "owner": i, "t": 14.0, "k": "slime"})
		"chili":
			r.t_boost = maxf(r.t_boost, 2.3)
			r.t_chili = 2.3
		"bubble":
			r.t_bubble = 7.0
		"cloud":
			for j in range(RaceLogic.RACERS):
				if j != i and logic.runners[j].prog() > r.prog() and logic.runners[j].state != Runner.State.FINISHED:
					storms.append({"target": j, "by": i, "t": 0.9})


## رسائل الأدوات من صاحب الخانة i (RaceLogic يستدعيها).
func net_event(i: int, ev: Array) -> void:
	match ev[0]:
		"bx":
			var b := int(ev[1])
			if b >= 0 and b < boxes.size():
				boxes[b].off = BOX_BACK
				picked.emit(i, "")
		"use":
			var k := str(ev[1])
			if not NAMES.has(k):
				return
			for q in _tidy(ev[2], ["s", "x", "h", "t", "target"], i):
				q["k"] = k
				if k == "balloon" and not q.has_all(["s0", "x0", "s1", "x1"]):
					continue
				shots.append(q)
			for q in _tidy(ev[3], ["s", "x", "t"], i):
				q["k"] = "slime"
				logic.traps.append(q)
			for q in _tidy(ev[4], ["target", "t"], i):
				q["by"] = i
				storms.append(q)
			used.emit(i, k)
		"ih":
			if ITEM_KINDS.has(str(ev[2])) and int(ev[1]) >= 0 and int(ev[1]) < RaceLogic.RACERS:
				hit.emit(i, int(ev[1]), str(ev[2]))
		"ib":
			if ITEM_KINDS.has(str(ev[1])):
				blocked.emit(i, str(ev[1]))


const ITEM_KINDS := ["coconut", "bees", "balloon", "cloud"]


## قوائم وصلت من الشبكة: لا نقبل إلا قواميس كاملة الحقول، والمالك هو المرسِل.
static func _tidy(list: Variant, need: Array, i: int) -> Array:
	var out := []
	if not list is Array:
		return out
	for q in (list as Array).slice(0, 6):
		if not q is Dictionary or not q.has_all(need):
			continue
		if q.has("target"):
			q["target"] = clampi(int(q.target), -1, RaceLogic.RACERS - 1)
			if q.size() < 5 and int(q.target) < 0:
				continue
		q["owner"] = i
		out.append(q)
	return out


func _strike(j: int, by: int, k: String) -> void:
	if logic.is_remote(j):      # صاحبه يقرر ويخبرنا
		return
	var v := logic.runners[j]
	if v.t_bubble > 0.0:
		v.t_bubble = 0.0
		v.t_item_safe = 1.2
		blocked.emit(j, k)
		return
	if v.t_item_safe > 0.0 or v.time < v.peace or v.state == Runner.State.FALLING:
		return
	v.t_item_safe = SAFE
	if k == "cloud":
		v.t_slow = maxf(v.t_slow, 1.7)
		hit.emit(j, by, k)
	elif v.take_hit():
		if k == "balloon":
			v.t_slip = 1.0
		elif k == "bees":
			v.t_slow = maxf(v.t_slow, 1.2)
		hit.emit(j, by, k)
	else:
		blocked.emit(j, k)


func step(dt: float) -> void:
	for b in boxes:
		b.off = maxf(b.off - dt, 0.0)
	for q in range(storms.size() - 1, -1, -1):
		storms[q].t -= dt
		if storms[q].t <= 0.0:
			_strike(storms[q].target, storms[q].by, "cloud")
			storms.remove_at(q)
	for q in range(shots.size() - 1, -1, -1):
		var p: Dictionary = shots[q]
		p.t -= dt
		var gone: bool = p.t <= 0.0
		match p.k:
			"coconut":
				gone = _move_coconut(p, dt) or gone
			"bees":
				gone = _move_bees(p, dt) or gone
			"balloon":
				var u := 1.0 - maxf(p.t, 0.0) / LOB_T
				p.s = lerpf(p.s0, p.s1, u)
				p.x = lerpf(p.x0, p.x1, u)
				p.h = 1.4 * (1.0 - u) + sin(u * PI) * 5.0
				if gone:
					splashed.emit(p.s, p.x)
					for j in range(RaceLogic.RACERS):
						var v := logic.runners[j]
						if j != int(p.owner) and absf(v.s - float(p.s)) < 3.2 and absf(v.x - float(p.x)) < 3.0:
							_strike(j, p.owner, "balloon")
		if gone:
			shots.remove_at(q)


## يتقدم على الطريق نفسه، ومن نهاية الطريق البديل إلى الرئيسي.
func _advance(p: Dictionary, ds: float) -> void:
	p.s += ds
	if p.s >= TrackData.BR:
		var tr := logic.runners[0].track
		var b: Dictionary = tr.branches[TrackData.br_of(p.s)]
		var l := fposmod(p.s, TrackData.BR)
		if l >= float(b.len):
			p.s = float(b.s1) + l - float(b.len)
			p.x += float(b.x1)
	elif p.s >= TrackData.FINISH_S and int(p.get("lap", 0)) < TrackData.LAPS - 1:
		p.s -= TrackData.lap_len()
		p.lap = int(p.get("lap", 0)) + 1


func _move_coconut(p: Dictionary, dt: float) -> bool:
	_advance(p, COCO_V * dt)
	var tr := logic.runners[0].track
	if int(p.target) >= 0:
		var v := logic.runners[p.target]
		if v.s > p.s:
			p.x = move_toward(p.x, v.x, 5.5 * dt)
	var rl := tr.rails(p.s)
	p.x = clampf(p.x, rl.x, rl.y)
	p.h = move_toward(p.h, 0.5 if tr.solid_at(p.s, p.x) else 1.0, 3.0 * dt)
	for j in range(RaceLogic.RACERS):
		var v := logic.runners[j]
		if j != int(p.owner) and absf(v.s - float(p.s)) < 1.2 and absf(v.x - float(p.x)) < 1.0 and v.y - tr.deck_h(v.s, v.x) < 1.5:
			_strike(j, p.owner, "coconut")
			return true
	return false


func _move_bees(p: Dictionary, dt: float) -> bool:
	if int(p.target) < 0:
		_advance(p, BEE_V * dt)
		return false
	var tr := logic.runners[0].track
	var v := logic.runners[p.target]
	if v.state == Runner.State.FINISHED:
		return true
	var was: float = p.s
	_advance(p, BEE_V * dt)
	# الطريق الذي سلكه الهدف
	if v.s >= TrackData.BR and p.s < TrackData.BR:
		var k := TrackData.br_of(v.s)
		if was < float(tr.branches[k].s0) and p.s >= float(tr.branches[k].s0):
			p.s = TrackData.br_s(k, p.s - float(tr.branches[k].s0))
			p.x -= float(tr.branches[k].x0)
	var gap := v.prog() - tr.prog(p.s) - int(p.get("lap", 0)) * TrackData.lap_len()
	if gap < 14.0:
		p.x = move_toward(p.x, v.x, 9.0 * dt)
	if gap < 1.2:
		_strike(p.target, p.owner, "bees")
		return true
	return false
