class_name RaceLogic
extends RefCounted
## منطق السباق متعدد المتسابقين (بلا رسوميات): اللاعب + 7 آليين، ضرب متبادل، ترتيب.

signal racer_hit(victim: int, attacker: int)

const RACERS := 4  # مبدئيًا 4 (للأداء)؛ نرفعها لاحقًا
const NAMES := ["بومبو", "زيكو", "روبو", "لولو", "دينو", "بيبو", "بطبوط"]   # تطابق Characters.ROSTER
const HUES := [2.1, -2.0, 1.0, -0.9, 3.1, 0.45, -1.45]   # دوران صبغة فراء كل منافس (راديان)

var runners: Array[Runner] = []
var ais: Array = []            # RacerAI أو null للاعب
var player := 0
var _order_cache: Array = []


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
			var r := Runner.new(TrackData.new())
			var sk := rng.randf_range(0.62, 0.95)
			var ag := rng.randf_range(0.25, 0.85)
			r.speed_scale = lerpf(0.965, 1.0, sk)
			runners.append(r)
			ais.append(RacerAI.new(sk, ag, seed_v + 31 * (ai_i + 1)))
			ai_i += 1
		runners[i].x = grid[i].x
		runners[i].s = grid[i].y
		if ais[i] != null:
			ais[i].lane_x = grid[i].x
	for i in range(RACERS):
		runners[i].punch_strike.connect(_on_strike.bind(i))


## شبكة انطلاق بصفّين: 4 أعمدة بتباعد 3 م، والصف الأمامي أمام الخلفي بـ ROW_GAP.
## الخانة -> (عمود، صف) حيث الصف 0 أمامي. الخانة 3 (اللاعب افتراضيًا) في الصف الأمامي.
const GRID_COLS := [-4.5, -1.5, 1.5, 4.5]
const ROW_GAP := 2.2
const SLOT_CELLS := [[3, 1], [0, 1], [2, 1], [1, 0], [2, 0], [0, 0], [3, 0], [1, 1]]


## Vector2(x جانبي، s على المسار) لكل خانة. الجميع يصل إلى خط النهاية نفسه، فالصف الخلفي يقطع ROW_GAP أكثر.
static func _grid() -> Array:
	var out := []
	for i in range(RACERS):
		var cell: Array = SLOT_CELLS[i]
		out.append(Vector2(GRID_COLS[cell[0]], ROW_GAP if cell[1] == 0 else 0.0))
	return out


func start() -> void:
	for r in runners:
		r.start_race()


func step(dt: float) -> void:
	var player_r := runners[player]
	for i in range(RACERS):
		var ai = ais[i]
		if ai != null:
			var r := runners[i]
			# تعويض خفيف: المتأخر يلحق والمتقدم جدًا يهدأ
			var gap := r.s - player_r.s
			var rubber := 1.0
			if gap > 14.0:
				rubber = 0.965
			elif gap < -14.0:
				rubber = 1.05
			r.speed_scale = clampf(lerpf(0.965, 1.0, ai.skill) * rubber * (1.03 if ai.chasing else 1.0), 0.9, 1.08)
			ai.update(dt, r, runners)
		runners[i].step(dt)
	_separate(dt)


## فصل ناعم بين المتسابقين المتداخلين (يمنع تراكب النماذج).
const SEP_DS := 1.3
const SEP_DX := 1.3
const SEP_SPEED := 14.0

func _separate(dt: float) -> void:
	for i in range(RACERS):
		var a := runners[i]
		if a.state == Runner.State.FINISHED or a.state == Runner.State.FALLING:
			continue
		for j in range(i + 1, RACERS):
			var b := runners[j]
			if b.state == Runner.State.FINISHED or b.state == Runner.State.FALLING:
				continue
			if absf(a.s - b.s) < SEP_DS and absf(a.x - b.x) < SEP_DX and absf(a.y - b.y) < 1.0:
				var dir := signf(a.x - b.x)
				if dir == 0.0:
					dir = 1.0 if (i + j) % 2 == 0 else -1.0
				var push := (SEP_DX - absf(a.x - b.x)) * minf(1.0, SEP_SPEED * dt) * 0.5
				a.x = clampf(a.x + dir * push, -Runner.RAIL, Runner.RAIL)
				b.x = clampf(b.x - dir * push, -Runner.RAIL, Runner.RAIL)


func _on_strike(attacker: int) -> void:
	var a := runners[attacker]
	var got := false
	for j in range(RACERS):
		if j == attacker:
			continue
		var v := runners[j]
		var ds := v.s - a.s
		var dx := v.x - a.x
		if ds > -0.9 and ds < a.punch_range() + 0.3 and absf(dx) < a.punch_reach_x():
			if v.take_hit():
				got = true
				v.shove(signf(dx) if absf(dx) > 0.15 else (1.0 if (attacker + j) % 2 == 0 else -1.0), Runner.SUPER_SHOVE if a.super_punch else 6.0)
				racer_hit.emit(j, attacker)
	if got:
		a.mark_rival_hit()


## جهة اللكمة (+1 يمين، -1 يسار): نحو أقرب منافس ضمن مدى الإصابة، وإلا اليمين.
func punch_side(attacker: int) -> float:
	var a := runners[attacker]
	var best := 99.0
	var side := 1.0
	for j in range(RACERS):
		if j == attacker:
			continue
		var v := runners[j]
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
		var fa := ra.state == Runner.State.FINISHED
		var fb := rb.state == Runner.State.FINISHED
		if fa and fb:
			return ra.finish_time < rb.finish_time
		if fa != fb:
			return fa
		return ra.s > rb.s)
	return idx


func rank_of(i: int) -> int:
	return standings().find(i) + 1
