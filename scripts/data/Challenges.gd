class_name Challenges
extends RefCounted
## التحديات: تحدٍّ خاص بأسلوب كل حلبة، على ثلاث درجات (نجوم). يُحسب أفضل ما تحقق في سباق واحد. تُحفظ في user://challenges.cfg

const PATH := "user://challenges.cfg"
const REWARD := [100, 250, 600]
const LIST := [
	{"track": "waterfalls", "kind": "coins", "text": "اجمع %d عملة في سباق واحد", "goals": [25, 40, 55]},
	{"track": "forest", "kind": "bounce", "text": "%d قفزات مثالية على الفطر", "goals": [3, 6, 9]},
	{"track": "desert", "kind": "flutter", "text": "رفرف بالنعامة %d مرات", "goals": [3, 5, 7]},
	{"track": "city", "kind": "ring", "text": "مرّ من %d حلقات طيران", "goals": [5, 9, 13]},
	{"track": "snow", "kind": "gate", "text": "مرّ من %d بوابات تعرّج", "goals": [6, 11, 16]},
	{"track": "volcano", "kind": "win", "text": "اربح على البركان: المستوى %d من 3", "goals": [1, 2, 3]},
]

static var tier: Array = [0, 0, 0, 0, 0, 0]      # الدرجات المستلمة
static var best: Array = [0, 0, 0, 0, 0, 0]
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if Safe.read(cf, PATH) == OK:
		tier = cf.get_value("c", "tier", tier)
		best = cf.get_value("c", "best", best)


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("c", "tier", tier)
	cf.set_value("c", "best", best)
	Safe.write(cf, PATH)


static func reset_for_tests() -> void:
	_loaded = true
	tier = [0, 0, 0, 0, 0, 0]
	best = [0, 0, 0, 0, 0, 0]


static func index_of(track: String) -> int:
	for i in range(LIST.size()):
		if LIST[i].track == track:
			return i
	return -1


static func finished(i: int) -> bool:
	_load()
	return int(tier[i]) >= 3


static func goal(i: int) -> int:
	_load()
	return LIST[i].goals[mini(int(tier[i]), 2)]


static func progress(i: int) -> int:
	_load()
	return mini(int(best[i]), goal(i))


static func done(i: int) -> bool:
	return not finished(i) and progress(i) >= goal(i)


## قيمة سباق واحد. تعيد true إن تحقق الهدف الحالي الآن أول مرة.
static func report(track: String, value: int) -> bool:
	var i := index_of(track)
	if i < 0:
		return false
	_load()
	var was := done(i) or finished(i)
	if value > int(best[i]):
		best[i] = value
		save()
	return not was and done(i)


static func claim(i: int) -> int:
	if not done(i):
		return 0
	var r: int = REWARD[int(tier[i])]
	tier[i] = int(tier[i]) + 1
	save()
	Ranking._pay(r, 2 if int(tier[i]) == 3 else 0)
	return r
