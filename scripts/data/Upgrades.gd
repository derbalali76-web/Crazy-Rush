class_name Upgrades
extends RefCounted
## الترقية بعملات اللعبة: قدرة كل شخصية تُشحن أسرع، وأثر كل أداة يدوم أطول. لا تزيد سرعة الركض أبدًا.
## لا أثر لها في غرفة الأصدقاء ولا في سباق الصدارة (on = false): هناك يتساوى الجميع.

const PATH := "user://upgrades.cfg"
const MAX := 5
const GAIN := [0.0, 0.05, 0.10, 0.15, 0.20]              # أثر المستوى 1..5
const COST_ABILITY := [0, 400, 900, 1800, 3500]          # سعر الوصول إلى المستوى
const COST_ITEM := [0, 300, 700, 1400, 2600]
## الأدوات بالترتيب المعروض: المشتركة ثم أداتا كل حلبة
const ITEMS := ["bubble", "chili", "cloud", "coconut", "balloon", "bees", "mush", "twister", "melon", "tyre", "gum", "snowball", "ice", "lava", "ash"]

static var on := true
static var _d := {}
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_d = {}
	var cf := ConfigFile.new()
	if Safe.read(cf, PATH) == OK:
		for k in cf.get_section_keys("u") if cf.has_section("u") else PackedStringArray():
			_d[k] = clampi(int(cf.get_value("u", k, 1)), 1, MAX)


static func reset_for_tests() -> void:
	_loaded = true
	_d = {}
	on = true


static func save() -> void:
	var cf := ConfigFile.new()
	for k in _d:
		cf.set_value("u", k, _d[k])
	Safe.write(cf, PATH)


static func is_item(k: String) -> bool:
	return k in ITEMS


## مستوى قدرة شخصية أو أداة (1 إلى 5).
static func level(k: String) -> int:
	_load()
	return int(_d.get(k, 1))


static func gain(k: String) -> float:
	return float(GAIN[level(k) - 1])


## معامل الأثر في السباق الجاري: 1 حين تكون الترقية معطلة.
static func mul(k: String) -> float:
	return 1.0 + gain(k) if on else 1.0


## سعر المستوى التالي، أو 0 إن اكتملت.
static func cost(k: String) -> int:
	var lv := level(k)
	return 0 if lv >= MAX else int((COST_ITEM if is_item(k) else COST_ABILITY)[lv])


static func can(k: String) -> bool:
	var st = Rewards._st()
	return cost(k) > 0 and st != null and st.total_coins >= cost(k)


## يعيد 0 عند النجاح، أو عدد العملات الناقصة، أو -1 إن كانت مكتملة.
static func buy(k: String) -> int:
	var c := cost(k)
	if c == 0:
		return -1
	var st = Rewards._st()
	var have: int = st.total_coins if st else 0
	if have < c:
		return c - have
	st.total_coins -= c
	st.save_settings()
	_d[k] = level(k) + 1
	save()
	return 0
