class_name Rewards
extends RefCounted
## نظام المكافآت: جائزة المركز بعد كل سباق، صندوق النجوم، هدية يومية (٧ أيام)، جوائز المستوى، وخزانة الأزياء (شراء ولبس).

const PATH := "user://rewards.cfg"
const COSTUMES_N := 6
const PRICES := [0, 3500, 3000, 4000, 3500, 5000, 4500]      # سعر كل زي (0 الأساسي مجاني)
const RANK_COINS := [120, 80, 50, 30, 20, 10]
const RANK_STARS := [3, 2, 1, 1, 1, 1]
const RANK_XP := [60, 40, 25, 10, 10, 10]
const LEVEL_MUL := [1.0, 1.25, 1.5]          # صعوبة المنافسين
const STARS_PER_CHEST := 10
const CHEST_GEMS := 10                       # صندوق اليوم: مكشوف المحتوى، مرة في اليوم
const BOX := ["trail", "", "costume", "emote", "", "trail", "costume"]      # ما يرافق العملات في كل يوم
const BOX_COINS := [200, 350, 200, 200, 400, 200, 250]
const XP_PER_LEVEL := 500
const DAILY := [{"coins": 100}, {"coins": 150}, {"gems": 2}, {"coins": 250}, {"gems": 4}, {"coins": 400}, {"chest": 1, "gems": 5}]

static var _d := {}
static var _loaded := false
static var now_override := -1.0              # للاختبارات


static func _st():
	var ml := Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null("Settings") if ml is SceneTree else null


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_d = _fresh()
	var cf := ConfigFile.new()
	if Safe.read(cf, PATH) == OK:
		for k in _d:
			_d[k] = cf.get_value("r", k, _d[k])


static func _fresh() -> Dictionary:
	return {"owned": {}, "worn": {}, "stars": 0, "chests": 0, "day": -1, "streak": 0, "level": 1, "opened": 0, "trails": [], "emotes": [], "trail": 0, "emote": 0, "box": {}, "box_got": -1}


static func reset_for_tests() -> void:
	_loaded = true
	_d = _fresh()


static func save() -> void:
	var cf := ConfigFile.new()
	for k in _d:
		cf.set_value("r", k, _d[k])
	Safe.write(cf, PATH)


static func give(coins: int, gems := 0) -> void:
	var st = _st()
	if st:
		st.total_coins += coins
		st.gems += gems
		st.save_settings()


# ------------------------------------------------------------------ الأزياء
static func owns(id: String, k: int) -> bool:
	_load()
	return k == 0 or k in (_d.owned.get(id, []) as Array)


static func worn(id: String) -> int:
	_load()
	return int(_d.worn.get(id, 0))


static func wear(id: String, k: int) -> void:
	if owns(id, k):
		_d.worn[id] = k
		save()


static func unlock(id: String, k: int) -> void:
	if not owns(id, k):
		var a: Array = _d.owned.get(id, [])
		a.append(k)
		_d.owned[id] = a
		save()


static func price(k: int) -> int:
	return int(PRICES[k])


## يشتري الزي ويلبسه. يعيد 0 عند النجاح، أو عدد العملات الناقصة.
static func buy(id: String, k: int) -> int:
	if owns(id, k):
		wear(id, k)
		return 0
	var st = _st()
	if st == null:
		return price(k)
	if st.total_coins < price(k):
		return price(k) - st.total_coins
	st.total_coins -= price(k)
	st.save_settings()
	unlock(id, k)
	wear(id, k)
	return 0


static func owned_count(id: String) -> int:
	_load()
	return (_d.owned.get(id, []) as Array).size()


# ------------------------------------------------------------------ الآثار والتعابير (kind = "trail" أو "emote")
static func has_extra(kind: String, k: int) -> bool:
	_load()
	return k == 0 or k in (_d[kind + "s"] as Array)


static func equipped(kind: String) -> int:
	_load()
	return clampi(int(_d[kind]), 0, Extras.list(kind).size() - 1)


static func equip(kind: String, k: int) -> void:
	if has_extra(kind, k):
		_d[kind] = k
		save()


static func unlock_extra(kind: String, k: int) -> void:
	if not has_extra(kind, k):
		(_d[kind + "s"] as Array).append(k)
		save()


## يعيد 0 عند النجاح (ويُفعَّل فورًا)، أو عدد العملات الناقصة.
static func buy_extra(kind: String, k: int) -> int:
	if not has_extra(kind, k):
		var pr := int(Extras.list(kind)[k].price)
		var st = _st()
		if st == null or st.total_coins < pr:
			return pr - (int(st.total_coins) if st else 0)
		st.total_coins -= pr
		st.save_settings()
		unlock_extra(kind, k)
	equip(kind, k)
	return 0


static func random_extra(rng: RandomNumberGenerator) -> Dictionary:
	var pool := []
	for kind in ["trail", "emote"]:
		for k in range(1, Extras.list(kind).size()):
			if not has_extra(kind, k):
				pool.append({"t": kind, "k": k})
	return {} if pool.is_empty() else pool[rng.randi_range(0, pool.size() - 1)]


# ------------------------------------------------------------------ بعد السباق
## يحسب ويسلّم جوائز السباق. rank من 1.
static func race(rank: int, coins: int, level := 1, new_best := false, laps := 1) -> Dictionary:
	_load()
	var i := clampi(rank - 1, 0, 5)
	var bonus := int(round(RANK_COINS[i] * float(LEVEL_MUL[clampi(level, 0, 2)]) * (1.0 + 0.7 * (laps - 1)) / 5.0)) * 5
	var gems := (1 + (1 if level == 2 else 0) if rank == 1 else 0) + (1 if new_best else 0)
	var stars: int = RANK_STARS[i]
	_d.stars = int(_d.stars) + stars
	while int(_d.stars) >= STARS_PER_CHEST:
		_d.stars = int(_d.stars) - STARS_PER_CHEST
		_d.chests = int(_d.chests) + 1
	var xp: int = 40 + int(RANK_XP[i]) + coins / 2
	var before := player_level()
	var st = _st()
	if st:
		st.xp += xp
	give(coins + bonus, gems)
	save()
	return {"coins": coins, "bonus": bonus, "gems": gems, "stars": stars, "xp": xp, "level_up": player_level() > before}


static func stars() -> int:
	_load()
	return int(_d.stars)


static func chests() -> int:
	_load()
	return int(_d.chests)


# ------------------------------------------------------------------ الصندوق
## يفتح صندوق النجوم (يُكسب باللعب فقط) ويسلّم ما فيه: [{"t": "coins"/"gems"/"costume", ...}]
static func open_chest(rng: RandomNumberGenerator = null) -> Array:
	_load()
	if int(_d.chests) <= 0:
		return []
	_d.chests = int(_d.chests) - 1
	return _loot(rng, false)


## صندوق اليوم: يرى اللاعب ما فيه قبل أن يدفع. الجواهر تُشترى بالمال، فلا شيء عشوائي يُباع بها أبدًا (تصنيف العمر).
static func box() -> Array:
	_load()
	var d := today()
	var b: Dictionary = _d.box
	var i := posmod(d, BOX.size())
	if int(b.get("day", -1)) != d or not box_done() and _have(b.get("it", {})):      # يوم جديد، أو حصل على ما فيه بطريق آخر
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var it := {}
		if BOX[i] == "costume":
			it = random_costume(rng)
			if not it.is_empty():
				it["t"] = "costume"
		if it.is_empty() and BOX[i] != "":
			it = random_extra(rng)
		_d.box = {"day": d, "it": it, "n": BOX_COINS[i] if BOX[i] == "" or not it.is_empty() else 400}
		save()
	var out := []
	if not (_d.box.it as Dictionary).is_empty():
		out.append((_d.box.it as Dictionary).duplicate())
	out.append({"t": "coins", "n": int(_d.box.n)})
	return out


static func _have(it: Dictionary) -> bool:
	return not it.is_empty() and (owns(it.id, it.k) if it.t == "costume" else has_extra(it.t, it.k))


static func box_done() -> bool:
	_load()
	return int(_d.box_got) >= today()


## يسلّم المعروض نفسه بالضبط.
static func buy_box() -> Array:
	var st = _st()
	if st == null or box_done() or st.gems < CHEST_GEMS:
		return []
	var out := box()
	st.gems -= CHEST_GEMS
	_d.box_got = today()
	for it in out:
		if it.t == "costume":
			unlock(it.id, it.k)
		elif it.t in ["trail", "emote"]:
			unlock_extra(it.t, it.k)
	give(int(_d.box.n))
	save()
	return out


static func _loot(rng: RandomNumberGenerator, sure_costume: bool) -> Array:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	_d.opened = int(_d.opened) + 1
	var out := []
	# زي مضمون كل 8 صناديق إن لم يصادفه قبلها
	if sure_costume or rng.randf() < 0.12 or int(_d.opened) % 8 == 0:
		var c := random_costume(rng)
		if not c.is_empty():
			unlock(c.id, c.k)
			out.append({"t": "costume", "id": c.id, "k": c.k})
	elif rng.randf() < 0.20:      # أو أثر / تعبير
		var e := random_extra(rng)
		if not e.is_empty():
			unlock_extra(e.t, e.k)
			out.append(e)
	var coins := rng.randi_range(12, 32) * 10
	var gems := rng.randi_range(1, 3) if rng.randf() < 0.7 else 0
	out.append({"t": "coins", "n": coins})
	if gems > 0:
		out.append({"t": "gems", "n": gems})
	give(coins, gems)
	save()
	return out


## زي لا يملكه اللاعب: غالبًا للشخصية التي يلعب بها.
static func random_costume(rng: RandomNumberGenerator) -> Dictionary:
	var st = _st()
	var mine: String = st.selected_character if st else "fox"
	for ids in [[mine] if rng.randf() < 0.6 else [], Characters.LIST.keys()]:
		var pool := []
		for id in ids:
			if not Legends.open(id):      # لا زي لشخصية لا يستطيع اللعب بها
				continue
			for k in range(1, COSTUMES_N + 1):
				if not owns(id, k):
					pool.append({"id": id, "k": k})
		if not pool.is_empty():
			return pool[rng.randi_range(0, pool.size() - 1)]
	return {}


# ------------------------------------------------------------------ الهدية اليومية
static func today() -> int:
	var t := Time.get_unix_time_from_system() if now_override < 0.0 else now_override
	return int((t + int(Time.get_time_zone_from_system().get("bias", 0)) * 60) / 86400.0)


static func daily_ready() -> bool:
	_load()
	return today() > int(_d.day)


## اليوم الحالي في السلسلة (0..6): يعود إلى البداية إن فات يوم.
static func daily_index() -> int:
	_load()
	if today() - int(_d.day) > 1 and int(_d.day) >= 0:
		return 0
	return int(_d.streak) % 7


## كم يومًا من هذه السلسلة استُلم
static func daily_done() -> int:
	var i := daily_index()
	if daily_ready():
		return i
	return 7 if i == 0 and int(_d.streak) > 0 else i


static func claim_daily(rng: RandomNumberGenerator = null) -> Array:
	if not daily_ready():
		return []
	var i := daily_index()
	var g: Dictionary = DAILY[i]
	_d.day = today()
	_d.streak = i + 1
	var out := []
	if g.has("chest"):
		out = _loot(rng, true)
	if g.has("coins"):
		out.append({"t": "coins", "n": g.coins})
	if g.has("gems"):
		out.append({"t": "gems", "n": g.gems})
	give(int(g.get("coins", 0)), int(g.get("gems", 0)))
	save()
	return out


# ------------------------------------------------------------------ المستوى
static func player_level() -> int:
	var st = _st()
	return (int(st.xp) / XP_PER_LEVEL + 1) if st else 1


static func level_progress() -> Array:
	var st = _st()
	return [player_level(), (int(st.xp) if st else 0) % XP_PER_LEVEL, XP_PER_LEVEL]


## المستوى التالي الذي لم تُستلم جائزته
static func next_level() -> int:
	_load()
	return int(_d.level) + 1


static func level_ready() -> bool:
	return player_level() >= next_level()


static func level_reward(lv: int) -> Dictionary:
	var r := {"coins": mini(100 + 20 * lv, 500)}
	if lv % 10 == 0:
		r["costume"] = 1
	if lv % 5 == 0:
		r["gems"] = 5
	return r


static func claim_level(rng: RandomNumberGenerator = null) -> Array:
	if not level_ready():
		return []
	var lv := next_level()
	var r := level_reward(lv)
	_d.level = lv
	var out := []
	if r.has("costume"):
		if rng == null:
			rng = RandomNumberGenerator.new()
			rng.randomize()
		var c := random_costume(rng)
		if not c.is_empty():
			unlock(c.id, c.k)
			out.append({"t": "costume", "id": c.id, "k": c.k})
	out.append({"t": "coins", "n": r.coins})
	if r.has("gems"):
		out.append({"t": "gems", "n": r.gems})
	give(int(r.coins), int(r.get("gems", 0)))
	save()
	return out


## عدد ما ينتظر الاستلام (شارة القائمة)
static func waiting() -> int:
	return int(daily_ready()) + chests() + int(level_ready())
