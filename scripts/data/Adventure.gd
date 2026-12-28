class_name Adventure
extends RefCounted
## المغامرة: ستة عوالم، في كل عالم ست مراحل قصيرة وزعيم. كل مرحلة بثلاث نجوم، والنجوم تفتح العالم التالي.
## المقاطع والأزمنة مقيسة بالمحاكاة (tools/segs.gd). الإيقاع سريع دائمًا والترقية تعمل هنا.

const PATH := "user://adventure.cfg"
const WORLDS := ["waterfalls", "forest", "desert", "city", "snow", "volcano"]
const NEED := [0, 8, 17, 27, 38, 50]                       # نجوم تفتح كل عالم (في كل عالم 21)
const BOSSES := ["bombo", "lulu", "dino", "robo", "arthur", "sosu"]
const PER := 7
const LV := [0, 0, 1, 1, 1, 1]                              # مستوى المنافسين في كل عالم
## المقطع: [من، إلى، زمن متوسط، عملات متوسطة]
const SEGS := {
	"waterfalls": [[0, 330, 24.5, 9], [0, 825, 55.3, 24], [750, 1425, 47.3, 26]],
	"forest": [[1020, 1560, 35.6, 18], [0, 750, 52.9, 11], [730, 1465, 50.4, 14]],
	"desert": [[0, 520, 37.1, 12], [900, 1560, 45.7, 13], [490, 1090, 44.2, 9]],
	"city": [[1035, 1585, 37.7, 18], [800, 1580, 52.9, 18], [0, 1050, 68.6, 27]],
	"snow": [[0, 560, 34.4, 27], [890, 1500, 35.4, 31], [0, 940, 60.0, 31]],
	"volcano": [[0, 610, 41.0, 28], [1230, 1865, 40.2, 35], [600, 1555, 57.8, 42]],
}
## نوع كل مرحلة ومقطعها وعدد المتسابقين
const PLAN := [
	[["race", 0, 4], ["coins", 1, 4], ["race", 2, 4], ["time", 1, 4], ["hits", 2, 6], ["elim", 1, 4], ["boss", 2, 2]],
	[["race", 0, 4], ["coins", 2, 4], ["duel", 1, 2], ["time", 0, 4], ["race", 1, 6], ["elim", 2, 4], ["boss", 1, 2]],
	[["race", 0, 6], ["time", 1, 4], ["hits", 1, 6], ["coins", 1, 4], ["duel", 0, 2], ["elim", 1, 4], ["boss", 2, 2]],
	[["time", 0, 4], ["race", 1, 6], ["coins", 0, 4], ["duel", 1, 2], ["hits", 2, 6], ["elim", 2, 4], ["boss", 1, 2]],
	[["race", 1, 6], ["coins", 0, 4], ["time", 1, 4], ["hits", 2, 6], ["duel", 0, 2], ["elim", 2, 4], ["boss", 2, 2]],
	[["race", 0, 6], ["time", 1, 4], ["coins", 2, 4], ["hits", 2, 6], ["duel", 1, 2], ["elim", 2, 4], ["boss", 2, 2]],
]
const NAMES := {"race": "سباق", "coins": "جمع العملات", "time": "ضد الوقت", "duel": "مبارزة", "hits": "معركة", "elim": "إقصاء", "boss": "الزعيم"}
const STAR_COINS := [40, 80, 150]                            # عملات كل نجمة (الأولى فالثانية فالثالثة)، وتزيد ثلثًا مع كل عالم

static var _d := {}                                         # رقم المرحلة -> نجومها
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_d = {}
	var cf := ConfigFile.new()
	if Safe.read(cf, PATH) == OK:
		var v: Variant = cf.get_value("a", "stars", {})
		if v is Dictionary:
			for k in v:
				_d[int(k)] = clampi(int(v[k]), 0, 3)


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("a", "stars", _d)
	Safe.write(cf, PATH)


static func reset_for_tests() -> void:
	_loaded = true
	_d = {}


static func total() -> int:
	return WORLDS.size() * PER


static func stars(n: int) -> int:
	_load()
	return int(_d.get(n, 0))


static func all_stars() -> int:
	_load()
	var s := 0
	for k in _d:
		s += int(_d[k])
	return s


static func world_stars(w: int) -> int:
	var s := 0
	for i in range(PER):
		s += stars(w * PER + i)
	return s


static func world_open(w: int) -> bool:
	return w == 0 or all_stars() >= int(NEED[w]) and stars(w * PER - 1) > 0      # النجوم وهزيمة الزعيم السابق


static func open(n: int) -> bool:
	return world_open(n / PER) and (n % PER == 0 or stars(n - 1) > 0)


## المرحلة التالية التي ينبغي لعبها.
static func current() -> int:
	for n in range(total()):
		if stars(n) == 0:
			return n if open(n) else maxi(n - 1, 0)
	return total() - 1


## كل ما يحتاجه السباق: {n, w, k, track, from, to, racers, level, elim, boss, goals: [ثلاثة أرقام]}
static func stage(n: int) -> Dictionary:
	var w := n / PER
	var i := n % PER
	var p: Array = PLAN[w][i]
	var g: Array = SEGS[WORLDS[w]][p[1]]
	var k: String = p[0]
	var goals := [4 if int(p[2]) > 4 else 3, 2, 1]                                    # المركز
	match k:
		"time":
			goals = [snappedf(g[2] * 1.12, 0.5), snappedf(g[2] * 1.03, 0.5), snappedf(g[2] * 0.96, 0.5)]
		"coins":
			goals = [int(round(g[3] * 0.8)), int(round(g[3] * 1.3)), int(round(g[3] * 1.9))]
		"hits":
			goals = [1, 3, 5]
		"duel":
			goals = [0.0, 1.0, 2.5]
		"boss":
			goals = [0.0, 0.8, 2.0]
	return {"n": n, "w": w, "k": k, "track": WORLDS[w], "from": g[0], "to": g[1], "racers": p[2], "elim": k == "elim",
		"level": mini(LV[w] + (1 if k == "boss" else 0), 2), "boss": BOSSES[w] if k == "boss" else "", "goals": goals}


## نجوم النتيجة. m: {rank, time, coins, hits, margin}
static func score(st: Dictionary, m: Dictionary) -> int:
	var out := 0
	for g in st.goals:
		var ok := false
		match str(st.k):
			"time": ok = float(m.time) <= float(g)
			"coins": ok = int(m.coins) >= int(g)
			"hits": ok = int(m.hits) >= int(g)
			"duel", "boss": ok = int(m.rank) == 1 and float(m.margin) >= float(g)
			_: ok = int(m.rank) <= int(g)
		if ok:
			out += 1
	return out


static func goal_text(st: Dictionary, i: int) -> String:
	var g = st.goals[i]
	match str(st.k):
		"time": return Loc.t("أنهِ في %s ث") % ("%.1f" % g)
		"coins": return Loc.t("اجمع %d عملة") % g
		"hits": return Loc.t("اضرب %d منافسين") % g if g > 1 else Loc.t("اضرب منافسًا واحدًا")
		"duel", "boss": return Loc.t("اهزمه") if g <= 0.0 else Loc.t("اهزمه بفارق %s ث") % ("%.1f" % g)
	return Loc.t("المركز الأول") if g == 1 else Loc.t("ضمن أول %d") % g


## عملات النجمة رقم i (من 0) في العالم w.
static func star_coins(w: int, i: int) -> int:
	return int(round(STAR_COINS[i] * (1.0 + w / 3.0) / 10.0)) * 10


## يحفظ أفضل نتيجة ويسلّم جائزة النجوم الجديدة وحدها: {stars, fresh, coins, gems, world: عالم فُتح الآن أو -1}
static func finish(n: int, got: int) -> Dictionary:
	_load()
	var w := n / PER
	var was := stars(n)
	var had := w + 1 < WORLDS.size() and world_open(w + 1)
	var fresh := maxi(got - was, 0)
	if fresh > 0:
		_d[n] = got
		save()
	var boss_first := n % PER == PER - 1 and was == 0 and got > 0
	var coins := 400 + 150 * w if boss_first else 0
	for i in range(was, got):
		coins += star_coins(w, i)
	var gems := 5 if boss_first else 0
	if coins > 0 or gems > 0:
		Rewards.give(coins, gems)
	return {"stars": got, "fresh": fresh, "coins": coins, "gems": gems, "world": w + 1 if w + 1 < WORLDS.size() and not had and world_open(w + 1) else -1}
