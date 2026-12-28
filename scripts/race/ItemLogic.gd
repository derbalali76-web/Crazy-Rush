class_name ItemLogic
extends RefCounted
## أدوات السباق: صناديق هدايا على الطريق، أداة واحدة في اليد، وإطلاقها على المتسابقين. منطق بحت بلا رسوم.

signal picked(who: int, item: String)
signal used(who: int, item: String)
signal hit(victim: int, by: int, item: String)
signal blocked(victim: int, item: String)
signal splashed(s: float, x: float)

signal burst(k: String, s: float, x: float)

const NAMES := {
	"bubble": "فقاعة واقية", "chili": "فلفل حار", "cloud": "سحابة الرعد",
	"coconut": "جوزة هند", "balloon": "بالون ماء", "bees": "سرب النحل", "mush": "فطر نطّاط",
	"twister": "زوبعة رمل", "melon": "بطيخة متفجرة", "tyre": "إطار مرتد", "gum": "علكة لاصقة",
	"snowball": "كرة ثلج", "ice": "بقعة جليد", "lava": "صخرة متوهجة", "ash": "نفخة رماد",
}
## ثلاث أدوات مشتركة في كل الحلبات، وأداتان خاصتان بكل حلبة (رقم المضمار -> الأداتان).
const SHARED := ["bubble", "chili", "cloud"]
const KITS := {4: ["coconut", "balloon"], 9: ["bees", "mush"], 8: ["twister", "melon"], 7: ["tyre", "gum"], 5: ["snowball", "ice"], 6: ["lava", "ash"]}
const TRAPS := ["mush", "gum", "ice"]      # تُترك على الطريق خلف صاحبها
const THROWN := ["coconut", "balloon", "bees", "twister", "melon", "tyre", "snowball", "lava", "ash"]
## فرص كل أداة حسب المركز: المتصدر يأخذ دفاعًا، والمتأخر يأخذ ما يعيده إلى المنافسة. مجموع كل حلبة متقارب.
const W_SHARED := [{"bubble": 38, "chili": 6}, {"bubble": 17, "chili": 14, "cloud": 2}, {"bubble": 9, "chili": 22, "cloud": 6}, {"chili": 28, "cloud": 20}]
const W_TRAP := [36, 15, 7, 3]
const W_SHOT := [11, 27, 28, 24]
const W_BEES := [0, 18, 30, 32]


static func kit(layout := -1) -> Array:
	return KITS.get(TrackData.layout if layout < 0 else layout, KITS[4])


static func all_items() -> Array:
	return SHARED + kit()


static func odds(rank: int) -> Dictionary:
	var q := clampi(rank, 0, W_TRAP.size() - 1)
	var o: Dictionary = W_SHARED[q].duplicate()
	for k in kit():
		o[k] = W_TRAP[q] if k in TRAPS else W_BEES[q] if k == "bees" else W_SHOT[q]
	return o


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
	var o := odds(rank)
	var total := 0
	for k in o:
		total += int(o[k])
	var q := rng.randi() % total
	for k in o:
		q -= int(o[k])
		if q < 0:
			return k
	return "bubble"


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
		"coconut", "twister", "melon", "tyre", "snowball", "lava":
			var j := _ahead(i, 30.0)
			if j >= 0 and logic.runners[j].battered() and th.y > -4.0:
				return
			go = go or (j >= 0 and absf(logic.runners[j].x - r.x) < 3.2)
		"balloon", "ash":
			var j := _ahead(i, 34.0)
			if j >= 0 and logic.runners[j].battered() and th.y > -4.0:
				return
			go = go or j >= 0
		"bees", "cloud":
			var j := _ahead(i, 400.0, false)
			if r.item == "bees" and j >= 0 and logic.runners[j].battered() and th.y > -4.0:
				return
			go = go or j >= 0
		"mush", "gum", "ice":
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


## أداة رقّاها اللاعب: أثرها أطول. المنافسون بلا ترقية، وفي غرفة الأصدقاء والصدارة لا أثر لها.
func pw(i: int, k: String) -> float:
	return Upgrades.mul(k) if i == logic.player else 1.0


func _launch(i: int, r: Runner, k: String) -> void:
	match k:
		"coconut", "twister", "melon", "tyre", "snowball", "lava":
			shots.append({"k": k, "s": r.s + 1.2, "x": r.x, "h": 0.5, "t": ROLL_T[k], "owner": i, "target": _ahead(i, 45.0), "lap": r.lap,
				"age": 0.0, "vx": 9.0 if _rng.randf() < 0.5 else -9.0, "cx": r.x, "n": 0})
		"bees":
			shots.append({"k": k, "s": r.s + 1.0, "x": r.x, "h": 1.6, "t": 7.0, "owner": i, "target": _ahead(i, 9999.0, false), "lap": r.lap})
		"balloon", "ash":
			var j := _ahead(i, 36.0 if k == "balloon" else 42.0)
			var s1 := r.s + 20.0
			var x1 := r.x
			if j >= 0:      # نحو موضع الخصم بعد زمن الطيران
				s1 = logic.runners[j].s + logic.runners[j].speed * LOB_T
				x1 = logic.runners[j].x
			shots.append({"k": k, "s": r.s, "x": r.x, "h": 1.4, "t": LOB_T, "owner": i, "target": j, "s0": r.s, "x0": r.x, "s1": s1, "x1": x1})
		"mush", "gum", "ice":
			for q in [-1.5, 1.5]:
				var ts := r.s - 1.8
				if r.track.solid_at(ts, clampf(r.x + q, -5.0, 5.0)):
					logic.traps.append({"s": ts, "x": r.x + q, "owner": i, "t": TRAP_T, "k": k})
		"chili":
			r.t_boost = maxf(r.t_boost, 2.3 * pw(i, k))
			r.t_chili = 2.3 * pw(i, k)
		"bubble":
			r.t_bubble = 7.0 * pw(i, k)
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
				if k in ["balloon", "ash"] and not q.has_all(["s0", "x0", "s1", "x1"]):
					continue
				shots.append(q)
			for q in _tidy(ev[3], ["s", "x", "t"], i):
				if not k in TRAPS:
					continue
				q["k"] = k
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


const ITEM_KINDS := ["coconut", "bees", "balloon", "cloud", "mush", "twister", "melon", "tyre", "gum", "snowball", "ice", "lava", "ash"]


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
	var m := pw(by, k)
	if k == "cloud" or k == "ash":      # لا تمر بـ take_hit فتُحسب هنا
		v.got_hit()
	if k == "cloud":
		v.t_slow = maxf(v.t_slow, 1.7 * m)
		hit.emit(j, by, k)
	elif k == "ash":      # اللاعب لا يرى الطريق لحظات (Hud.splat)، والآلي يبطئ كأنه لا يرى
		v.t_slow = maxf(v.t_slow, (1.5 if logic.ais[j] != null else 0.5) * m)
		hit.emit(j, by, k)
	elif v.take_hit():
		v.t_stumble *= m
		if k == "balloon":
			v.t_slip = 1.0 * m
		elif k == "melon":
			v.t_slip = 0.7 * m
		elif k == "snowball" or k == "lava":
			v.t_slow = maxf(v.t_slow, 0.9 * m)
		elif k == "twister" or k == "tyre":
			v.shove(1.0 if _rng.randf() < 0.5 else -1.0, 6.5 if k == "twister" else 5.0)
		elif k == "bees":
			v.t_slow = maxf(v.t_slow, 1.2 * m)
		hit.emit(j, by, k)
	else:
		blocked.emit(j, k)


## داس فخًا من أدوات الحلبة: الفطر يقذفه، والعلكة تمسكه، والجليد يزلقه.
func trap_hit(j: int, tr: Dictionary) -> void:
	var v := logic.runners[j]
	if v.t_item_safe > 0.0 or v.time < v.peace or v.shove_proof():
		return
	var k := str(tr.k)
	v.t_item_safe = SAFE
	var m := pw(int(tr.owner), k)
	match k:
		"mush":
			v.t_slow = maxf(v.t_slow, 0.9 * m)
			v.bounce(11.5)
		"gum":
			v.t_slow = maxf(v.t_slow, 2.0 * m)
		"ice":
			v.t_slip = 1.7 * m
			v.shove(1.0 if (j + int(tr.s)) % 2 == 0 else -1.0, 5.5)
	hit.emit(j, int(tr.owner), k)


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
			"coconut", "twister", "melon", "tyre", "snowball", "lava":
				gone = _move_rolling(p, dt) or gone
				if gone and p.k in ["melon", "lava", "snowball"]:
					burst.emit(p.k, p.s, p.x)
					if p.k == "melon":
						_blast(p, 3.2)
			"bees":
				gone = _move_bees(p, dt) or gone
			"balloon", "ash":
				var u := 1.0 - maxf(p.t, 0.0) / LOB_T
				p.s = lerpf(p.s0, p.s1, u)
				p.x = lerpf(p.x0, p.x1, u)
				p.h = 1.4 * (1.0 - u) + sin(u * PI) * 5.0
				if gone:
					if p.k == "ash":
						burst.emit("ash", p.s, p.x)
					else:
						splashed.emit(p.s, p.x)
					_blast(p, 3.2 if p.k == "balloon" else 3.6)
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


## كل من في دائرة الانفجار إلا صاحبه.
func _blast(p: Dictionary, rad: float) -> void:
	for j in range(RaceLogic.RACERS):
		var v := logic.runners[j]
		if j != int(p.owner) and absf(v.s - float(p.s)) < rad and absf(v.x - float(p.x)) < rad:
			_strike(j, p.owner, p.k)


const TRAP_T := 14.0
const ROLL_T := {"coconut": 2.8, "twister": 4.2, "melon": 2.6, "tyre": 3.4, "snowball": 3.2, "lava": 3.0}
const ROLL_V := {"coconut": COCO_V, "twister": 27.0, "melon": 29.0, "tyre": 31.0, "snowball": 29.0, "lava": 30.0}
const HOMING := {"coconut": 5.5, "twister": 4.0, "melon": 5.0, "snowball": 4.0, "lava": 5.5}
const HOP_T := 0.62            # زمن قفزة الصخرة المتوهجة


## نصف قطر كرة الثلج: تكبر كلما تدحرجت.
static func ball_r(p: Dictionary) -> float:
	return lerpf(0.45, 1.35, clampf(float(p.get("age", 0.0)) / 1.6, 0.0, 1.0))


## كل ما يتدحرج على الطريق. لكل أداة طبعها: الزوبعة تتمايل، والإطار يرتد بين الجانبين، والكرة تكبر، والصخرة تقفز.
func _move_rolling(p: Dictionary, dt: float) -> bool:
	var k: String = p.k
	_advance(p, float(ROLL_V[k]) * dt)
	p.age = float(p.get("age", 0.0)) + dt
	var tr := logic.runners[0].track
	var rl := tr.rails(p.s)
	var aim: float = p.x if k != "twister" else float(p.get("cx", p.x))
	if k == "tyre":
		var vx := float(p.get("vx", 9.0))
		var g := logic.runners[p.target] if int(p.target) >= 0 else null
		if g and int(p.get("last", -1)) != int(p.target) and g.s > p.s and g.s - p.s < 8.0:      # ينحرف نحو هدفه في آخر أمتار
			aim = move_toward(aim, g.x, 9.0 * dt)
		else:
			aim += vx * dt
		if aim < rl.x + 0.5 or aim > rl.y - 0.5:
			p.vx = absf(vx) if aim < rl.x + 0.5 else -absf(vx)
	elif int(p.target) >= 0:
		var g := logic.runners[p.target]
		if g.s > p.s:
			aim = move_toward(aim, g.x, float(HOMING[k]) * dt)
	aim = clampf(aim, rl.x, rl.y)
	p.x = aim
	if k == "twister":
		p.cx = aim
		p.x = clampf(aim + sin(float(p.age) * 7.0) * 1.3, rl.x, rl.y)
	var low := 0.5 if tr.solid_at(p.s, p.x) else 1.0
	var rx := 1.0
	var reach := 1.2
	if k == "lava":
		p.h = low + absf(sin(float(p.age) * PI / HOP_T)) * 1.9
		if int(p.target) >= 0:      # تهبط على هدفها
			var gap: float = logic.runners[p.target].s - float(p.s)
			if gap > -1.0 and gap < 5.0:
				p.h = minf(p.h, low + maxf(gap - 1.0, 0.0) * 0.45)
		rx = 1.2
	else:
		p.h = move_toward(p.h, low, 3.0 * dt)
		if k == "snowball":
			rx = 0.55 + ball_r(p)
			reach = 0.6 + ball_r(p)
		elif k == "twister":
			rx = 1.5
	for j in range(RaceLogic.RACERS):
		var v := logic.runners[j]
		if j == int(p.owner) or absf(v.s - float(p.s)) >= reach or absf(v.x - float(p.x)) >= rx:
			continue
		var up := v.y - tr.deck_h(v.s, v.x)
		if (k == "lava" and up + 1.7 < float(p.h) - 0.4) or up > (1.5 if k != "twister" else 2.6):      # يمر فوقه أو يقفز من فوقها
			continue
		if k == "twister" or k == "tyre":      # تكمل طريقها، حتى إصابتين
			if v.t_item_safe > 0.0 and int(p.get("last", -1)) == j:
				continue
			p.last = j
			p.n = int(p.get("n", 0)) + 1
			_strike(j, p.owner, k)
			if int(p.n) >= 2:
				return true
			continue
		if k != "melon":
			_strike(j, p.owner, k)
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
