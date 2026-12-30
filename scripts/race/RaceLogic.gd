class_name RaceLogic
extends RefCounted
## منطق السباق متعدد المتسابقين (بلا رسوميات): اللاعب + 5 آليين، ضرب متبادل، ترتيب.

signal racer_hit(victim: int, attacker: int)
signal ability_used(who: int)
signal racer_slowed(victim: int, by: int)
signal avalanche_started
signal avalanche_hit(who: int)
signal trap_sprung(victim: int)
signal eliminated(who: int, gate: int)          # خرج عند البوابة
signal gate_passed(who: int, gate: int)
signal said(who: int, k: int)                  # عبارة من متفرج
signal parried(who: int, by: int)              # who صد ضربة by القادمة من خلفه
signal punch_won(winner: int, loser: int)      # لكمتان متقابلتان: الأسبق فاز والأخرى أُلغيت

const FULL := 6               # سباق عادي: حيوي دائمًا وبلا زحام (قيس بـ tools/pack.gd)
static var RACERS := FULL    # مع الأصدقاء من اثنين إلى ستة
static var elim := false      # سباق إقصاء: عند كل بوابة يخرج الأخير
const PUNCH_SHOVE := 8.0         # ≈1.8 م: دفعة واضحة للعين
const STOMP_R := 9.0            # دوسة دينو
const STORM_R := 10.0           # عاصفة آرثر
const TRAP_LIFE := 9.0
const TRAP_X := 1.5
const HUES := [2.1, -2.0, 1.0, -0.9, 3.1, 0.45, -1.45]   # دوران صبغة فراء كل منافس (راديان)

var runners: Array[Runner] = []
var ais: Array = []            # RacerAI أو null للاعب
var player := 0
var ava_s := -1.0             # مقدمة الانهيار الثلجي (‎-1 لم يبدأ)
var ava_t := 0.0
var ava_lap := 0
static var level := 1            # 0 سهل، 1 متوسط، 2 صعب
## [أدنى مهارة، أعلى مهارة، عدوانية دنيا، عليا، سرعة أساس دنيا، عليا، حين يتقدم، حين يتأخر، أقصى مضاعف]
const LEVELS := [[0.30, 0.55, 0.08, 0.35, 0.905, 0.930, 0.955, 1.02, 1.0], [0.62, 0.95, 0.25, 0.85, 0.945, 0.980, 0.965, 1.05, 1.08], [0.94, 1.0, 0.65, 1.0, 1.000, 1.016, 0.99, 1.07, 1.12]]
var fair := false               # للموازنة: بلا تعويض ولا فرق مهارة
var items: ItemLogic            # أدوات السباق (null في الحلبات القديمة)
var _order_cache: Array = []
var traps: Array = []          # {s, x, owner, t} فخاخ لولو


## player_runner يملك TrackData الخاص به (يُعرض بصريًا)؛ لكل آلي نسخته المنفصلة لأن العوائق تحمل حالة.
func _init(player_runner: Runner, player_slot := 3, seed_v := 1234) -> void:
	player = player_slot
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var grid := _grid()
	var ai_i := 0
	for i in range(RACERS):
		if i == player_slot:
			runners.append(player_runner)
			ais.append(null)
		else:
			var r := Runner.new(TrackData.copy_of(player_runner.track))
			var lv: Array = LEVELS[level]
			var sk := rng.randf_range(lv[0], lv[1])
			var ag := rng.randf_range(lv[2], lv[3])
			r.speed_scale = lerpf(lv[4], lv[5], sk)
			runners.append(r)
			ais.append(RacerAI.new(sk, ag, seed_v + 31 * (ai_i + 1)))
			ai_i += 1
		runners[i].x = grid[i].x
		runners[i].s = grid[i].y + TrackData.start_s
		if ais[i] != null:
			ais[i].lane_x = grid[i].x
	for i in range(RACERS):
		runners[i].human = ais[i] == null
		runners[i].punch_strike.connect(_on_strike.bind(i))
		runners[i].dashed.connect(_on_ability.bind(i))
	if elim:
		_place_gates()
	if not runners[player].track.boxes.is_empty():
		items = ItemLogic.new(self, seed_v)


## خط انطلاق متعرج: كلٌّ في مكانه بعرض الطريق فلا يقف أحد خلف أحد، والصف الأمامي يتقدم بـ ROW_GAP.
const GRID_W := 9.4             # بين الأول والأخير
const GRID_ORDER := {2: [0, 1], 3: [0, 2, 1], 4: [3, 0, 2, 1], 5: [4, 0, 2, 1, 3], 6: [5, 0, 3, 2, 4, 1]}      # الخانة -> موضعها من اليسار
## لثمانية متسابقين (غير مستعمل في اللعبة): صفّان بأربعة أعمدة
const GRID_COLS := [-4.5, -1.5, 1.5, 4.5]
const ROW_GAP := 1.3
const SLOT_CELLS := [[3, 1], [0, 1], [2, 1], [1, 0], [2, 0], [0, 0], [3, 0], [1, 1]]


## Vector2(x جانبي، s على المسار) لكل خانة. الجميع يصل إلى خط النهاية نفسه، فالصف الخلفي يقطع ROW_GAP أكثر.
static func _grid() -> Array:
	var out := []
	if GRID_ORDER.has(RACERS):
		for i in range(RACERS):
			var k: int = GRID_ORDER[RACERS][i]
			var w := minf(GRID_W, 3.0 * (RACERS - 1))
			out.append(Vector2(-w * 0.5 + w * k / (RACERS - 1), ROW_GAP if k % 2 == 0 else 0.0))
		return out
	for i in range(RACERS):
		var cell: Array = SLOT_CELLS[i]
		out.append(Vector2(GRID_COLS[cell[0]], 2.2 if cell[1] == 0 else 0.0))
	return out


func hash_skill(i: int) -> float:
	return fposmod(sin(float(i) * 12.9 + float(ais[i].skill) * 157.0) * 43758.5, 1.0)


func start() -> void:
	for i in range(RACERS):
		runners[i].start_race()
		# المنافس الماهر يصيب توقيت الانطلاق أحيانًا
		if ais[i] != null and hash_skill(i) < float(ais[i].skill) * 0.45:
			runners[i].rocket_start()


func step(dt: float) -> void:
	var ref := _ref_prog()
	_find_duel(ref)
	t_sim += dt
	for i in range(RACERS):
		if is_remote(i):
			runners[i].net_step(dt)
			continue
		var ai = ais[i]
		if ai != null:
			var r := runners[i]
			var chase: bool = i == duel[0] or i == duel[1]
			r.speed_scale = 1.0 if fair else clampf(lerpf(LEVELS[level][4], LEVELS[level][5], ai.skill) * rubber(r.prog() - ref, chase) * (1.03 if ai.chasing and level > 0 else 1.0), 0.88, LEVELS[level][8] + (DUEL[level] if chase else 0.0))
			ai.update(dt, r, runners)
		if items:
			items.pre_step(i, dt)
		runners[i].step(dt)
		if online():
			runners[i].net_track(dt)
	_threats()
	if elim:
		_elim_step()
	if items:
		items.step(dt)
	if TrackData.is_snow():
		_avalanche(dt)
	_separate(dt)
	_leap_over()
	_update_traps(dt)
	_update_draft(dt)


## تعويض متدرج بلا قفزة: من تأخر يلحق حتى يصل إلى كتفك ثم يسابقك بمهارته وحدها، ومن ابتعد يهدأ.
## أقرب اثنين خلفك يطاردانك أكثر من غيرهما: لا يركض المتصدر وحده، ولا يتكدس الجميع عليه.
const DUEL := [0.03, 0.08, 0.08]
var duel := [-1, -1]

static func rubber(gap: float, chase: bool) -> float:
	var lv: Array = LEVELS[level]
	if gap > 6.0:
		return lerpf(1.0, lv[6], minf((gap - 6.0) / 12.0, 1.0))
	if gap < -4.0:
		return lerpf(1.0, lv[7] + (DUEL[level] if chase else 0.0), minf((-gap - 4.0) / 12.0, 1.0))
	return 1.0


# ------------------------------------------------------------------ الإقصاء
## بوابات بعدد المتسابقين إلا واحدًا على مسافات متساوية، وآخرها خط النهاية. البوابة مكان لا مؤقت: يمر الجميع ويخرج من بقي خلفها.
## كل هاتف يبلّغ بلحظة عبور متسابقه، والمضيف وحده يعلن من خرج.
var gates: PackedFloat32Array = []      # بمسافة السباق كله (prog)
var out_at: PackedInt32Array = []       # خانة -> البوابة التي خرج عندها (‎-1 ما زال يركض)
var gate := 0                           # البوابة القادمة
var judge := true                       # هذا الهاتف يعلن
var _nx: PackedInt32Array = []          # بوابة كل متسابق التالية
var _gt := {}                           # بوابة -> {خانة: لحظة العبور}
var _close_t := -1.0
const GATE_GRACE := 0.4                 # ننتظر رسالة عبور في الطريق من هاتف آخر


## عدد اللفات المناسب: بوابة كل نصف دقيقة تقريبًا.
static func elim_laps(layout: int, n: int) -> int:
	return 2 if n > 4 and layout != 6 else 1


func _place_gates() -> void:
	var t := runners[player].track
	var total := TrackData.race_len()
	for k in range(1, RACERS):
		var g := TrackData.from_s() + (total - TrackData.from_s()) * k / (RACERS - 1)
		gates.append(total if k == RACERS - 1 else _clear_spot(t, g))
	out_at.resize(RACERS)
	out_at.fill(-1)
	_nx.resize(RACERS)
	_nx.fill(0)


## أقرب موضع بلا طريق بديل ولا حفرة ولا نقل، كي يرى الجميع البوابة ويمروا بها.
static func _clear_spot(t: TrackData, g: float) -> float:
	for q in range(0, 45):
		for sg in [1.0, -1.0]:
			var p: float = g + sg * q * 2.0
			var at := spot_of(p)
			var s := at.y
			if s < TrackData.start_s + TrackData.GATE_S + 20.0 or s > TrackData.FINISH_S - 25.0:
				continue
			var ok := true
			for b in t.branches:
				if s > float(b.s0) - 6.0 and s < float(b.s1) + 6.0:
					ok = false
			for w in t.warps:
				if absf(s - float(w)) < 14.0:
					ok = false
			for x in [-4.0, 0.0, 4.0]:
				for d in [-3.0, 0.0, 3.0]:
					if ok and not t.solid_at(s + d, x):
						ok = false
			if ok:
				return p
	return g


## مسافة السباق -> (اللفة، s على المسار).
static func spot_of(p: float) -> Vector2:
	var l := 0
	while l < TrackData.LAPS - 1 and p >= TrackData.FINISH_S:
		p -= TrackData.lap_len()
		l += 1
	return Vector2(l, p)


func alive() -> Array:
	return range(RACERS).filter(func(i): return out_at.is_empty() or out_at[i] < 0)


func _elim_step() -> void:
	for i in range(RACERS):
		if is_remote(i) or out_at[i] >= 0 or _nx[i] >= gates.size():
			continue
		var r := runners[i]
		var last := _nx[i] == gates.size() - 1
		if (r.state == Runner.State.FINISHED) if last else (r.prog() >= gates[_nx[i]]):
			var at := r.finish_time if last else t_sim
			if online():
				outbox.call(i, ["gt", _nx[i], at], -1)
			_cross(i, _nx[i], at)
	if judge and gate < gates.size():
		_judge()


func _cross(i: int, k: int, t: float) -> void:
	if k < 0 or k >= gates.size() or out_at[i] >= 0:
		return
	if not _gt.has(k):
		_gt[k] = {}
	if _gt[k].has(i):
		return
	_gt[k][i] = t
	_nx[i] = maxi(_nx[i], k + 1)
	gate_passed.emit(i, k)


func _judge() -> void:
	var left := alive()
	var got: Dictionary = _gt.get(gate, {})
	var passed := left.filter(func(i): return got.has(i))
	if left.size() < 2 or passed.size() < left.size() - 1:
		_close_t = -1.0
		return
	if _close_t < 0.0:
		_close_t = t_sim
	if online() and t_sim - _close_t < GATE_GRACE:
		return
	var who := -1
	for i in left:
		if not got.has(i):
			who = i
		elif who < 0 or got.has(who) and float(got[i]) > float(got[who]):
			who = i
	if online():
		outbox.call(player, ["out", who, gate], -1)
	_throw_out(who, gate)


func _throw_out(i: int, k: int) -> void:
	if i < 0 or i >= RACERS or out_at[i] >= 0:
		return
	out_at[i] = k
	gate = k + 1
	_close_t = -1.0
	runners[i].eliminate()
	eliminated.emit(i, k)


func _find_duel(ref: float) -> void:
	duel = [-1, -1]
	var g0 := -1e9
	var g1 := -1e9
	for i in range(RACERS):
		var g := runners[i].prog() - ref
		if ais[i] == null or g > 0.0 or runners[i].state == Runner.State.FINISHED:
			continue
		if g > g0:
			duel[1] = duel[0]
			g1 = g0
			duel[0] = i
			g0 = g
		elif g > g1:
			duel[1] = i
			g1 = g


## الانهيار الثلجي: يبدأ حين يدخل أولهم المنحدر، ومن يلحق به يحمله معه (المتأخر يُحمل أطول، فيلحق بالسباق).
func _avalanche(dt: float) -> void:
	if ava_s < 0.0:
		for r in runners:
			if r.lap == ava_lap and r.lap_prog() > float(SnowTrack.AVA[0]) and r.lap_prog() < float(SnowTrack.AVA[1]) and r.state != Runner.State.FINISHED:
				ava_s = float(SnowTrack.AVA[0]) - 34.0
				ava_t = 0.0
				avalanche_started.emit()
				return
		return
	ava_t += dt
	if ava_s > float(SnowTrack.AVA[1]) + 30.0:
		if ava_lap < TrackData.LAPS - 1:      # انهيار جديد في اللفة التالية
			ava_lap += 1
			ava_s = -1.0
		return
	ava_s += dt * (22.5 if ava_t > 1.0 else 14.0)
	if ava_s > float(SnowTrack.AVA[1]):
		return
	for i in range(RACERS):
		var r := runners[i]
		var p := r.lap_prog()
		if r.lap == ava_lap and not is_remote(i) and not r.surfed and p < ava_s + 0.5 and p > float(SnowTrack.AVA[0]) and r.state != Runner.State.FALLING:
			r.surfed = true
			r.t_surf = 1.5 + 0.35 * (rank_of(i) - 1)
			r.t_boost = maxf(r.t_boost, r.t_surf)
			r.t_invuln = maxf(r.t_invuln, r.t_surf)
			r.trick.emit("surf")
			avalanche_hit.emit(i)


func _update_draft(dt: float) -> void:
	for i in range(RACERS):
		var a := runners[i]
		if a.state == Runner.State.FINISHED or a.state == Runner.State.WAIT or is_remote(i):
			continue
		var behind := false
		for j in range(RACERS):
			var b := runners[j]
			var ds := b.s - a.s
			if j != i and not b.out and ds > 1.6 and ds < 8.5 and absf(b.x - a.x) < 1.1 and b.state != Runner.State.FALLING:
				behind = true
		a.draft_step(behind, dt)


func _on_ability(i: int) -> void:
	if online():
		outbox.call(i, ["ab", runners[i].s, runners[i].x], -1)
	_do_ability(i)


func _do_ability(i: int) -> void:
	var a := runners[i]
	match a.ability:
		"dino":
			_slow_near(i, STOMP_R, 1.3)
		"arthur":
			_slow_near(i, STORM_R, 1.1)
		"lulu":
			var ts := a.s - 1.6
			if a.track.solid_at(ts, a.x):
				traps.append({"s": ts, "x": a.x, "owner": i, "t": TRAP_LIFE})
	ability_used.emit(i)


func _slow_near(i: int, radius: float, dur: float) -> void:
	for j in range(RACERS):
		var v := runners[j]
		if j == i or is_remote(j) or v.state == Runner.State.FINISHED or v.state == Runner.State.FALLING or v.shove_proof():
			continue
		if absf(v.s - runners[i].s) < radius:
			v.t_slow = maxf(v.t_slow, dur * (0.4 if v.ability == "arthur" else 1.0))
			racer_slowed.emit(j, i)


func _update_traps(dt: float) -> void:
	for k in range(traps.size() - 1, -1, -1):
		var tr: Dictionary = traps[k]
		tr.t -= dt
		for j in range(RACERS):
			var v := runners[j]
			if v.t_bubble > 0.0 or v.out or is_remote(j):
				continue
			if j != int(tr.owner) and v.is_grounded() and v.t_slip <= 0.0 and absf(v.s - float(tr.s)) < 1.0 and absf(v.x - float(tr.x)) < TRAP_X:
				if tr.has("k"):      # من أدوات الحلبة
					items.trap_hit(j, tr)
					continue
				v.t_slip = 1.3
				v.shove(1.0 if (j + int(tr.s)) % 2 == 0 else -1.0, 5.0)
				trap_sprung.emit(j)
		if tr.t <= 0.0:
			traps.remove_at(k)


## فصل ناعم بين المتسابقين المتداخلين (يمنع تراكب النماذج).
const SEP_DS := 1.3
const SEP_DX := 1.3
const SEP_SPEED := 14.0
const CART_GAP := 2.5

## من قفز فوق ساقط أمامه ينال دفعة صغيرة: السقوط شيء يراه من خلفه ويلعب معه.
var _over := {}                  # "قافز>ساقط" لا تُحسب مرتين

func _leap_over() -> void:
	for j in range(RACERS):
		var v := runners[j]
		if not v.is_down():
			continue
		for i in range(RACERS):
			var r := runners[i]
			if i == j or r.out or is_remote(i) or r.is_grounded() or r.state != Runner.State.AIR or absf(r.s - v.s) > 0.8 or absf(r.x - v.x) > 1.2 or r.y - v.y < 0.5:
				continue
			var k := i * RACERS + j
			if r.time - float(_over.get(k, -9.0)) < 2.0:
				continue
			_over[k] = r.time
			r.t_boost = maxf(r.t_boost, 0.5)
			r.trick.emit("over")


func _separate(dt: float) -> void:
	for i in range(RACERS):
		runners[i].rail_k = 1.0
	for i in range(RACERS):
		var a := runners[i]
		if a.state == Runner.State.FINISHED or a.state == Runner.State.FALLING:
			continue
		for j in range(i + 1, RACERS):
			var b := runners[j]
			if b.state == Runner.State.FINISHED or b.state == Runner.State.FALLING:
				continue
			if a.carting and b.carting:      # عربتان على سكة واحدة: الخلفية تتباطأ حتى تنفصلا، فلا تتداخلان
				if absf(a.s - b.s) < CART_GAP and absf(a.x - b.x) < 1.5 and absf(a.y - b.y) < 1.4:
					var front := a if a.s > b.s or a.s == b.s and i < j else b
					var rear := b if front == a else a
					var near := 1.0 - absf(a.s - b.s) / CART_GAP
					front.rail_k = maxf(front.rail_k, 1.0 + 0.12 * near)
					rear.rail_k = minf(rear.rail_k, minf(0.98, front.speed / maxf(rear.speed, 1.0)) - 0.24 * near)
				continue
			if absf(a.s - b.s) < SEP_DS and absf(a.x - b.x) < SEP_DX and absf(a.y - b.y) < 1.0:
				var dir := signf(a.x - b.x)
				if dir == 0.0:
					dir = 1.0 if (i + j) % 2 == 0 else -1.0
				var push := (SEP_DX - absf(a.x - b.x)) * minf(1.0, SEP_SPEED * dt) * 0.5
				# اللاعب على نظام المسارات لا يُزاح (كان يرتجف حين يلامسه منافس): يبتعد الآخر وحده
				if not a.lanes and not is_remote(i):
					a.x = clampf(a.x + dir * push * (2.0 if b.lanes else 1.0), a.lims().x, a.lims().y)
				if not b.lanes and not is_remote(j):
					b.x = clampf(b.x - dir * push * (2.0 if a.lanes else 1.0), b.lims().x, b.lims().y)


## هل خلف لاعب هذا الهاتف من يهمّ بضربه؟ عندها يصبح زر اللكم درعًا.
const PARRY_AI := [0.04, 0.10, 0.18]      # احتمال أن يصد المنافس ضربتك من خلفه، والزعيم أكثر
static var ai_parry := true                # الاختبارات توقفه: لا حظ في قياس اللكمات
var parry_more := 0.0                     # زيادة الزعيم


func _threats() -> void:
	var r := runners[player]
	r.threat = 0
	if r.out or r.time < r.peace or r.t_invuln > 0.0 or r.state in [Runner.State.FALLING, Runner.State.FINISHED, Runner.State.STUMBLE]:
		return
	for j in range(RACERS):
		var v := runners[j]
		if j == player or v.out:
			continue
		var ds := r.s - v.s
		if ds < 0.1 or ds > v.punch_range() + 0.7 or absf(r.x - v.x) > v.punch_reach_x() + 0.3:
			continue
		if v.punching():
			r.threat = 2
			return
		if online() and human[j]:
			r.threat = 1
	if r.threat == 1:      # صديق قريب خلفه، لكن أمامه من يلكمه: الزر يبقى لكمة
		for j in range(RACERS):
			var ds2 := runners[j].s - r.s
			if j != player and not runners[j].out and ds2 > 0.0 and ds2 < Runner.PUNCH_RANGE + 0.5 and absf(runners[j].x - r.x) < Runner.PUNCH_REACH_X:
				r.threat = 0


## المضروب v صد ضربة by القادمة من خلفه؟
func _parries(v: int, by: int) -> bool:
	var r := runners[v]
	if r.s - runners[by].s < 0.1 or r.t_invuln > 0.0:
		return false
	if r.t_parry > 0.0:
		return true
	if ai_parry and ais[v] != null and r.t_parry_cd <= 0.0 and r.state == Runner.State.RUN and runners[by].human and randf() < PARRY_AI[level] + parry_more:
		r.t_parry_cd = 7.0
		return true
	return false


func _on_strike(attacker: int) -> void:
	if online():
		_net_strike(attacker)
		return
	var a := runners[attacker]
	var got := false
	for j in range(RACERS):
		if j == attacker:
			continue
		var v := runners[j]
		var ds := v.s - a.s
		var dx := v.x - a.x
		if ds > -0.9 and ds < a.punch_range() + 0.3 and absf(dx) < a.punch_reach_x():
			var dir := signf(dx) if absf(dx) > 0.15 else (1.0 if (attacker + j) % 2 == 0 else -1.0)
			if v.guarding() and v.t_invuln <= 0.0:
				# دفاع كونغ: الضربة ترتد على صاحبها
				if a.take_hit():
					a.shove(-dir, PUNCH_SHOVE)
					racer_hit.emit(attacker, j)
				continue
			if _parries(j, attacker):
				v.parry_ok()
				parried.emit(j, attacker)
				if a.take_hit():
					a.shove(-dir, PUNCH_SHOVE)
					racer_hit.emit(attacker, j)
				continue
			var clash := v.punching()
			if v.take_hit():
				got = true
				if clash:
					punch_won.emit(attacker, j)
				v.shove(dir, (Runner.SUPER_SHOVE if a.super_punch else PUNCH_SHOVE) * a.k_power)
				racer_hit.emit(j, attacker)
	if got:
		a.mark_rival_hit()


## هدف اللكمة: (فرق جانبي، فرق أمامي) إلى أقرب منافس في المدى، أو ZERO إن لم يوجد.
func punch_target(attacker: int) -> Vector2:
	var a := runners[attacker]
	var best := 99.0
	var out := Vector2.ZERO
	for j in range(RACERS):
		var v := runners[j]
		var d := Vector2(v.x - a.x, v.s - a.s)
		if j != attacker and not v.out and v.time >= v.peace and d.y > -0.9 and d.y < a.punch_range() + 0.6 and absf(d.x) < a.punch_reach_x() + 0.4 and d.length() < best:
			best = d.length()
			out = d if d != Vector2.ZERO else Vector2(0.1, 0.1)
	return out


## جهة اللكمة (+1 يمين، -1 يسار): نحو أقرب منافس ضمن مدى الإصابة، وإلا اليمين.
func punch_side(attacker: int) -> float:
	var a := runners[attacker]
	var best := 99.0
	var side := 1.0
	for j in range(RACERS):
		if j == attacker:
			continue
		var v := runners[j]
		if v.out:
			continue
		var ds := v.s - a.s
		var dx := v.x - a.x
		if ds > -0.9 and ds < Runner.PUNCH_RANGE + 1.2 and absf(dx) < Runner.PUNCH_REACH_X + 0.6:
			var d := absf(ds) + absf(dx)
			if d < best:
				best = d
				side = signf(dx) if absf(dx) > 0.15 else 1.0
	return side


## الترتيب: من أنهى السباق بحسب الزمن ثم الباقي بحسب المسافة.
func standings() -> Array:
	var idx := range(RACERS)
	idx.sort_custom(func(a: int, b: int) -> bool:
		var ra := runners[a]
		var rb := runners[b]
		if elim and out_at[a] != out_at[b]:      # من خرج أخيرًا أسبق، ومن ما زال يركض قبل الجميع
			return out_at[a] < 0 or out_at[b] >= 0 and out_at[a] > out_at[b]
		var fa := ra.state == Runner.State.FINISHED
		var fb := rb.state == Runner.State.FINISHED
		if fa and fb:
			return ra.finish_time < rb.finish_time
		if fa != fb:
			return fa
		return ra.prog() > rb.prog())
	return idx


func rank_of(i: int) -> int:
	return standings().find(i) + 1


# ------------------------------------------------------------------ السباق مع الأصدقاء
## كل هاتف يحاكي متسابقه، والمضيف يحاكي منافسي الحاسوب، والبقية نسخ تتبع ما يصل من أصحابها.
## المهاجم يرى أنه أصاب فيسأل صاحب المصاب، وهذا وحده يقرر (حماية، فقاعة، درع) ثم يخبر الجميع.
var remote: Array = []           # خانة -> true إن كان يحاكيها هاتف آخر
var human: Array = []            # خانة -> يقودها لاعب حقيقي
var outbox := Callable()         # (خانة المرسِل، الرسالة، خانة المستلم أو -1 للجميع)
var t_sim := 0.0                 # زمن السباق المشترك


func online() -> bool:
	return outbox.is_valid()


func is_remote(i: int) -> bool:
	return i < remote.size() and remote[i]


## bots[i]: يقوده الحاسوب. host: هذا الهاتف هو من يحاكي منافسي الحاسوب.
func go_online(bots: Array, host: bool, out: Callable) -> void:
	outbox = out
	judge = host
	for i in range(RACERS):
		human.append(not bots[i])
		remote.append(i != player and not (bots[i] and host))
		if remote[i]:
			ais[i] = null
			runners[i].puppet = true
		var r := runners[i]
		r.punch_started.connect(func(): _tell(i, ["a", 0, r.super_punch]))
		r.jumped.connect(func(): _tell(i, ["a", 1, false]))
		r.landed.connect(func(hard: bool): _tell(i, ["a", 2, hard]))
		r.stumbled.connect(func(kind: String): _tell(i, ["a", 3, kind]))
		r.punch_cancelled.connect(func(): _tell(i, ["a", 4, false]))
		r.winding.connect(func(t: float): _tell(i, ["a", 5, t]))
		r.parry_started.connect(func(): _tell(i, ["a", 6, false]))
		r.human = human[i]
		r.parry_win = Runner.PARRY_WIN + 0.15
	if items:
		items.hit.connect(func(v: int, by: int, k: String): _tell(v, ["ih", by, k]))
		items.blocked.connect(func(v: int, k: String): _tell(v, ["ib", k]))


func _tell(i: int, ev: Array) -> void:
	if not is_remote(i):
		outbox.call(i, ev, -1)


## مرجع تعويض منافسي الحاسوب: اللاعب، أو متوسط الأصدقاء كي لا يُحابى أحدهم.
func _ref_prog() -> float:
	if elim and (runners[player].out or not human.is_empty()):
		var left := alive().filter(func(i): return i < human.size() and human[i])
		if left.is_empty():      # لم يبق إلا الحاسوب: يتسابقون بلا تعويض تقريبًا
			var top := -1e9
			for i in alive():
				top = maxf(top, runners[i].prog())
			return top - 5.0
	if human.is_empty():
		return runners[player].prog()
	var sum := 0.0
	var n := 0
	for i in range(RACERS):
		if human[i] and not runners[i].out:
			sum += runners[i].prog()
			n += 1
	return sum / maxf(n, 1.0) if n > 0 else runners[player].prog()


## حالة كل متسابق يحاكيه هذا الهاتف: [[خانة، بيانات]...]
func pack_states() -> Array:
	var out := []
	for i in range(RACERS):
		if not is_remote(i):
			out.append([i, runners[i].net_pack(t_sim)])
	return out


func net_state(i: int, st: PackedFloat32Array) -> void:
	if is_remote(i):
		runners[i].net_apply(st, t_sim)


## يتولى هذا الهاتف المتسابق i بالحاسوب (غادر صاحبه).
func take_over(i: int) -> void:
	if i >= RACERS or not is_remote(i):
		return
	remote[i] = false
	human[i] = false
	runners[i].human = false
	var ai := RacerAI.new(0.8, 0.5, 977 + i * 31)
	ai.lane_x = runners[i].x
	ais[i] = ai
	runners[i].net_release()


## انتقل متسابق غادر صاحبه إلى المضيف (يبقى نسخة هنا).
func now_bot(i: int) -> void:
	if i < human.size():
		human[i] = false
		runners[i].human = false


func humans_done() -> bool:
	if elim:      # حتى يُعلن الخارج الأخير، أو لا يبقى إلا الحاسوب
		return gate >= gates.size() or range(human.size()).all(func(i): return not human[i] or runners[i].out)
	for i in range(human.size()):
		if human[i] and runners[i].state != Runner.State.FINISHED:
			return false
	return true


func _net_strike(attacker: int) -> void:
	var a := runners[attacker]
	for j in range(RACERS):
		if j == attacker:
			continue
		var v := runners[j]
		var ds := v.s - a.s
		var dx := v.x - a.x
		if ds > -0.9 and ds < a.punch_range() + 0.3 and absf(dx) < a.punch_reach_x():
			var dir := signf(dx) if absf(dx) > 0.15 else (1.0 if (attacker + j) % 2 == 0 else -1.0)
			_hit_or_ask(j, attacker, dir, (Runner.SUPER_SHOVE if a.super_punch else PUNCH_SHOVE) * a.k_power, true)


func _hit_or_ask(v: int, by: int, dir: float, power: float, first: bool) -> void:
	var t0 := t_sim - Runner.PUNCH_HIT_AT      # متى رُفعت القبضة
	if is_remote(v):
		if first:
			_claims["%d>%d" % [by, v]] = t0
		outbox.call(by, ["hq", v, dir, power, first, t0], v)
	else:
		_take_hit(v, by, dir, power, first, t0)


var _claims := {}                # "ضارب>مصاب" -> متى بدأت لكمته (بانتظار رد صاحب المصاب)


## لكمتان متقابلتان على هاتفين: كل هاتف يعرف اللكمتين، والأسبق تفوز عند الاثنين.
func _beaten_to_it(v: int, by: int, t0: float) -> bool:
	var mine: float = _claims.get("%d>%d" % [v, by], -9.0)
	return t_sim - mine < 0.9 and (mine < t0 - 0.0001 or absf(mine - t0) <= 0.0001 and v < by)


## يُنفَّذ عند من يحاكي المصاب. first = ضربة أصلية لا مرتدة.
func _take_hit(v: int, by: int, dir: float, power: float, first: bool, t0 := 0.0) -> void:
	var r := runners[v]
	if first and _beaten_to_it(v, by, t0):
		return
	if first and r.guarding() and r.t_invuln <= 0.0:      # دفاع كونغ: ترتد إلى صاحبها
		_hit_or_ask(by, v, -dir, PUNCH_SHOVE, false)
		return
	if first and _parries(v, by):
		r.parry_ok()
		parried.emit(v, by)
		outbox.call(v, ["pa", by], -1)
		_hit_or_ask(by, v, -dir, PUNCH_SHOVE, false)
		return
	var clash := r.punching()
	if not r.take_hit():
		return
	r.shove(dir, clampf(power, 0.0, 24.0))
	outbox.call(v, ["hit", by, r.shove_v, first, clash], -1)
	_hit_done(v, by, first, clash)


func _hit_done(v: int, by: int, first: bool, clash := false) -> void:
	racer_hit.emit(v, by)
	if clash:
		punch_won.emit(by, v)
	if first and not is_remote(by):
		runners[by].mark_rival_hit()


## رسالة من صاحب الخانة i.
func net_event(i: int, ev: Array) -> void:
	if i < 0 or i >= RACERS or not is_remote(i) or ev.is_empty():
		return
	var r := runners[i]
	match ev[0]:
		"gt":
			if elim:
				_cross(i, int(ev[1]), float(ev[2]))
		"out":
			if elim and not judge and int(ev[2]) >= gate and int(ev[2]) < gates.size():
				_throw_out(int(ev[1]), int(ev[2]))
		"say":
			said.emit(i, int(ev[1]))
		"a":
			match int(ev[1]):
				5:
					r.t_wind = clampf(float(ev[2]), 0.0, 1.0) + Runner.PUNCH_HIT_AT
					r.winding.emit(float(ev[2]))
				6:
					r.parry_started.emit()
				0:
					r.t_wind = maxf(r.t_wind, Runner.PUNCH_HIT_AT)
					r.super_punch = bool(ev[2])
					r.kicking = r.can_kick()
					r.punch_started.emit()
				1:
					r.jumped.emit()
				2:
					r.landed.emit(bool(ev[2]))
				3:
					r.down = str(ev[2]) == "down"
					r.stumbled.emit(str(ev[2]))
				4:
					r.t_wind = 0.0
					r.punch_cancelled.emit()
		"ab":
			r.net_place(float(ev[1]), float(ev[2]))
			_do_ability(i)
		"hq":
			var v := int(ev[1])
			if v >= 0 and v < RACERS and v != i and not is_remote(v):
				_take_hit(v, i, signf(float(ev[2])), float(ev[3]), bool(ev[4]), float(ev[5]))
		"pa":
			if int(ev[1]) >= 0 and int(ev[1]) < RACERS:
				parried.emit(i, int(ev[1]))
		"hit":
			var by := int(ev[1])
			if by >= 0 and by < RACERS and by != i:
				r.shove_v = float(ev[2])
				_hit_done(i, by, bool(ev[3]), bool(ev[4]))
		_:
			if items:
				items.net_event(i, ev)
