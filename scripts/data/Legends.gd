class_name Legends
extends RefCounted
## الشخصيات الأسطورية: تُفتح للأبد بالعملات (غالية)، أو بالإعلانات على سبعة أيام:
## الإعلانات تزيد كل يوم: 1، 2، 3، 4، 6، 8، 10 (المجموع 34). كل يوم يفتحها 24 ساعة ثم تُقفل، والسابع = للأبد.
## التقدم لا يضيع: من غاب أيامًا يكمل من حيث توقف، ومن شاهد بعض إعلانات اليوم لا يعيدها.

const PATH := "user://legends.cfg"
const PRICES := {"kung": 20000, "sosu": 25000, "zain": 30000, "arthur": 40000}
const STEPS := 7
const ADS := [1, 2, 3, 4, 6, 8, 10]      # إعلانات كل يوم
const DAY := 86400.0

static var _d := {}
static var _loaded := false
static var now_override := -1.0      # للاختبارات


static func _fresh() -> Dictionary:
	return {"owned": [], "step": {}, "got": {}, "until": {}, "seen": 0.0, "bonus_day": -1, "bonus_n": 0}


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_d = _fresh()
	var cf := ConfigFile.new()
	if Safe.read(cf, PATH) == OK:
		for k in _d:
			_d[k] = cf.get_value("l", k, _d[k])


static func reset_for_tests() -> void:
	_loaded = true
	_d = _fresh()


static func save() -> void:
	if now_override >= 0.0:
		return
	var cf := ConfigFile.new()
	for k in _d:
		cf.set_value("l", k, _d[k])
	Safe.write(cf, PATH)


## الساعة لا تعود إلى الوراء: تأخير ساعة الهاتف لا يطيل اليوم.
static func now() -> float:
	_load()
	var t := Time.get_unix_time_from_system() if now_override < 0.0 else now_override
	if t > float(_d.seen):
		_d.seen = t
	elif float(_d.seen) - t > DAY * 2.0:      # كانت الساعة خاطئة في المستقبل ثم صُححت: لا نحبس اللاعب
		var gap := float(_d.seen) - t
		for id in _d.until:
			_d.until[id] = float(_d.until[id]) - gap
		_d.seen = t
	return float(_d.seen)


static func is_legend(id: String) -> bool:
	return PRICES.has(id)


static func price(id: String) -> int:
	return int(PRICES.get(id, 0))


static func owned(id: String) -> bool:
	_load()
	return not is_legend(id) or id in (_d.owned as Array)


## كم ثانية بقيت من يومها المفتوح.
static func left(id: String) -> float:
	_load()
	return maxf(float(_d.until.get(id, 0.0)) - now(), 0.0)


static func open(id: String) -> bool:
	return owned(id) or left(id) > 0.0


## كم يومًا أُنجز (0..7).
static func step(id: String) -> int:
	_load()
	return STEPS if is_legend(id) and owned(id) else int(_d.step.get(id, 0))


## إعلانات المرة القادمة، وما شوهد منها.
static func need(id: String) -> int:
	return ADS[mini(step(id), STEPS - 1)]


static func got(id: String) -> int:
	_load()
	return int(_d.got.get(id, 0))


## انتهى إعلان كاملًا: "more" بقي غيره، "day" فُتحت يومًا، "forever" للأبد، "" لا شيء يُفتح الآن.
static func watched(id: String) -> String:
	if open(id):
		return ""
	var g := got(id) + 1
	if g < need(id):
		_d.got[id] = g
		save()
		return "more"
	_d.got[id] = 0
	_d.step[id] = step(id) + 1
	if int(_d.step[id]) >= STEPS:
		_d.owned.append(id)
		_d.until.erase(id)
		save()
		return "forever"
	_d.until[id] = now() + DAY
	save()
	return "day"


## جائزة إعلان انتهى. ثابتة لا تتبع أي شاشة: إن أُغلقت النافذة أثناء الإعلان لا تضيع.
static var last := ""


static func grant(id: String) -> void:
	last = watched(id)
	if last in ["day", "forever"]:
		_select(id)


static func _select(id: String) -> void:
	var st = _st()
	if st:
		st.selected_character = id
		st.save_settings()


static func _st():
	var ml := Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null("Settings") if ml is SceneTree else null


## يشتريها للأبد. يعيد 0 عند النجاح، أو عدد العملات الناقصة.
static func buy(id: String) -> int:
	if owned(id):
		return 0
	var st = _st()
	if st == null:
		return price(id)
	if st.total_coins < price(id):
		return price(id) - st.total_coins
	st.total_coins -= price(id)
	st.save_settings()
	_d.owned.append(id)
	_d.until.erase(id)
	save()
	return 0


## إن انتهى يوم الشخصية المختارة يعود اللاعب إلى فوكسي. يعيد معرّف التي أُقفلت، أو "".
static func check_selected() -> String:
	var st = _st()
	if st == null or open(st.selected_character):
		return ""
	var was: String = st.selected_character
	st.selected_character = Characters.DEFAULT
	st.save_settings()
	return was


## «إعلانين»، «4 إعلانات»، «16 إعلانًا».
static func ads_text(n: int) -> String:
	if Loc.lang == "ar":
		return "إعلانًا واحدًا" if n == 1 else "إعلانين" if n == 2 else "%d إعلانات" % n if n <= 10 else "%d إعلانًا" % n
	return "%d %s" % [n, Loc.t("إعلان") if n == 1 else Loc.t("إعلانات")]


static func left_text(id: String) -> String:
	var m := int(ceil(left(id) / 60.0))
	return Loc.t("متبقٍ %s") % ("%d:%02d" % [m / 60, m % 60])


# ------------------------------------------------------------------ مكافأة الإعلان في المتجر: عدد محدود في اليوم
const BONUS_MAX := 5
const BONUS_COINS := 150
const BONUS_GEMS := 3


static func bonus_left() -> int:
	_load()
	return BONUS_MAX if int(_d.bonus_day) != Rewards.today() else maxi(BONUS_MAX - int(_d.bonus_n), 0)


static func bonus_take(gems: bool) -> void:
	if bonus_left() <= 0:
		return
	if int(_d.bonus_day) != Rewards.today():
		_d.bonus_day = Rewards.today()
		_d.bonus_n = 0
	_d.bonus_n = int(_d.bonus_n) + 1
	save()
	Rewards.give(0 if gems else BONUS_COINS, BONUS_GEMS if gems else 0)
