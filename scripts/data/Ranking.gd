class_name Ranking
extends RefCounted
## التصنيفات (نقاط أسبوعية ودائمة) والبطولات (كؤوس بعدد سباقات). تُحفظ في user://compete.cfg

const PATH := "user://compete.cfg"
## منافسون ثابتون كما في التصميم (أسبوعي / دائم)
const RIVALS_WEEK := [12850, 11420, 10980, 8750, 6390, 4120]
const RIVALS_ALL := [98450, 91200, 85730, 70120, 64880, 52310]
## البطولات: سلسلة حلبات بالمنافسين أنفسهم ونقاط متراكمة. الجائزة كاملة للأول، وأقل لمن بعده
const CUPS := [
	{"races": 3, "reward": 500, "level": 0, "tracks": ["waterfalls", "forest", "snow"]},
	{"races": 5, "reward": 1200, "level": 1, "tracks": ["desert", "waterfalls", "city", "snow", "forest"]},
	{"races": 5, "reward": 2500, "level": 2, "tracks": ["forest", "volcano", "desert", "city", "snow"]},
	{"races": 8, "reward": 5000, "gems": 5, "level": 2, "tracks": ["waterfalls", "snow", "city", "desert", "forest", "volcano", "city", "volcano"]},
]
const CUP_PTS := [10, 7, 5, 3, 2, 1]
const CUP_SHARE := [1.0, 0.6, 0.35, 0.15, 0.10, 0.05]
const CUP_RIVALS := RaceLogic.FULL - 1
const AGAIN_SHARE := 0.25          # إعادة بطولة سبق استلام جائزتها

static var all_pts := 0
static var week_pts := 0
static var week_id := -1
static var active := -1
static var prog: Array = [0, 0, 0, 0]
static var claimed: Array = [false, false, false, false]
static var again: Array = [false, false, false, false]
static var tables: Array = [{}, {}, {}, {}]      # نقاط كل متسابق في البطولة ("me" = اللاعب)
static var in_cup := false                        # السباق الحالي ضمن البطولة النشطة
static var _loaded := false


static func _week_now() -> int:
	return int(int(Time.get_unix_time_from_system() / 86400.0) / 7)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		all_pts = int(cf.get_value("rank", "all", 0))
		week_pts = int(cf.get_value("rank", "week", 0))
		week_id = int(cf.get_value("rank", "week_id", -1))
		active = int(cf.get_value("cup", "active", -1))
		prog = cf.get_value("cup", "prog", [0, 0, 0, 0])
		claimed = cf.get_value("cup", "claimed", [false, false, false, false])
		again = cf.get_value("cup", "again", [false, false, false, false])
		tables = cf.get_value("cup", "tables", [{}, {}, {}, {}])
		for k in range(4):      # تقدم قديم بلا جدول نقاط: ابدأ من جديد
			if int(prog[k]) > 0 and (tables[k] as Dictionary).is_empty() and not claimed[k]:
				prog[k] = 0
	if week_id != _week_now():
		week_id = _week_now()
		week_pts = 0


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("rank", "all", all_pts)
	cf.set_value("rank", "week", week_pts)
	cf.set_value("rank", "week_id", week_id)
	cf.set_value("cup", "active", active)
	cf.set_value("cup", "prog", prog)
	cf.set_value("cup", "claimed", claimed)
	cf.set_value("cup", "again", again)
	cf.set_value("cup", "tables", tables)
	cf.save(PATH)


static func reset_for_tests() -> void:
	_loaded = true
	all_pts = 0
	week_pts = 0
	week_id = _week_now()
	active = -1
	prog = [0, 0, 0, 0]
	claimed = [false, false, false, false]
	again = [false, false, false, false]
	tables = [{}, {}, {}, {}]
	in_cup = false


static func points_for(rank: int, coins: int) -> int:
	return [100, 70, 50, 30, 20, 10][clampi(rank - 1, 0, 5)] + coins


## عند نهاية السباق
static func report_race(rank: int, coins: int) -> void:
	_load()
	var p := points_for(rank, coins)
	all_pts += p
	week_pts += p
	if in_cup and active >= 0 and prog[active] < int(CUPS[active]["races"]):
		prog[active] += 1
	save()


static func score(weekly: bool) -> int:
	_load()
	return week_pts if weekly else all_pts


## ترتيب اللاعب بين المنافسين الستة (وما بعدهم يُقدَّر بالنقاط المتبقية)
static func rank_of(weekly: bool) -> int:
	var s := score(weekly)
	var rv: Array = RIVALS_WEEK if weekly else RIVALS_ALL
	var above := 0
	for r in rv:
		if r > s:
			above += 1
	if above < rv.size():
		return above + 1
	var gap := float(rv[rv.size() - 1] - s)
	return rv.size() + 1 + int(gap / (300.0 if weekly else 1000.0))


static func cup_progress(i: int) -> int:
	_load()
	return mini(int(prog[i]), int(CUPS[i]["races"]))


static func cup_done(i: int) -> bool:
	return cup_progress(i) >= int(CUPS[i]["races"])


static func cup_claimed(i: int) -> bool:
	_load()
	return bool(claimed[i])


static func start_cup(i: int) -> void:
	_load()
	if claimed[i]:      # إعادة بعد الاستلام: جائزة أصغر
		claimed[i] = false
		again[i] = true
		prog[i] = 0
		tables[i] = {}
	if cup_done(i):
		return
	active = i
	in_cup = true
	save()


static func cup_track(i: int) -> String:
	return CUPS[i]["tracks"][mini(cup_progress(i), CUPS[i]["races"] - 1)]


## المنافسون أنفسهم طوال البطولة (خمسة ليس بينهم اللاعب عند بدايتها).
static func cup_rivals(i: int, player_id: String) -> Array:
	_load()
	var out: Array = []
	for k in tables[i]:
		if k != "me":
			out.append(k)
	if out.size() == CUP_RIVALS and not out.has(player_id):
		return out
	if out.size() > 0 and out.size() < CUP_RIVALS:      # بطولة بدأت بعدد أقل قبل التحديث: ينضم الباقون بنقاط آخرهم ولا يضيع تقدمك
		var low := 1 << 30
		for q in out:
			low = mini(low, int(tables[i][q]))
		for f in Characters.rivals_for(player_id, 11, randi() & 0x7fffffff):
			if out.size() < CUP_RIVALS and not out.has(f):
				tables[i][f] = low
				out.append(f)
		save()
		return cup_rivals(i, player_id)
	var fresh := Characters.rivals_for(player_id, CUP_RIVALS, randi() & 0x7fffffff)
	if out.size() == CUP_RIVALS:      # بدّل اللاعب شخصيته إلى أحدهم: تنتقل النقاط إلى بديل
		var pts = tables[i][player_id]
		tables[i].erase(player_id)
		for f in Characters.rivals_for(player_id, 11, 1):
			if not tables[i].has(f):
				tables[i][f] = pts
				break
	else:
		tables[i] = {"me": 0}
		for f in fresh:
			tables[i][f] = 0
	save()
	return cup_rivals(i, player_id)


## ترتيب الوصول: مصفوفة معرّفات، واللاعب "me".
static func report_cup(order: Array) -> void:
	_load()
	if not in_cup or active < 0:
		return
	var tb: Dictionary = tables[active]
	for k in range(order.size()):
		tb[order[k]] = int(tb.get(order[k], 0)) + int(CUP_PTS[mini(k, 5)])
	save()


## [[المعرّف، النقاط]...] من الأعلى؛ التعادل لصالح اللاعب.
static func cup_table(i: int) -> Array:
	_load()
	var out: Array = []
	for k in tables[i]:
		out.append([k, int(tables[i][k])])
	out.sort_custom(func(a, b): return a[1] > b[1] or a[1] == b[1] and a[0] == "me")
	return out


static func cup_rank(i: int) -> int:
	var tb := cup_table(i)
	for k in range(tb.size()):
		if tb[k][0] == "me":
			return k + 1
	return 1


static func cup_reward(i: int) -> int:
	return int(round(float(CUPS[i]["reward"]) * float(CUP_SHARE[clampi(cup_rank(i) - 1, 0, 5)]) * (AGAIN_SHARE if again[i] else 1.0)))


static func claim_cup(i: int) -> int:
	_load()
	if not cup_done(i) or claimed[i]:
		return 0
	claimed[i] = true
	if active == i:
		active = -1
	in_cup = false
	var r := cup_reward(i)
	_pay(r, int(CUPS[i].get("gems", 0)) if cup_rank(i) == 1 and not again[i] else 0)
	save()
	return r


static func _pay(coins: int, gems := 0) -> void:
	var ml := Engine.get_main_loop()
	var st = (ml as SceneTree).root.get_node_or_null("Settings") if ml is SceneTree else null
	if st:
		st.total_coins += coins
		st.gems += gems
		st.save_settings()
