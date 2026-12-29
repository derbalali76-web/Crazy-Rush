extends Node
## إعدادات اللعبة (تُحفظ في user://settings.cfg) وتطبيق مستويات الجودة.

signal quality_changed

enum Quality { LOW, MEDIUM, HIGH }

const PATH := "user://settings.cfg"

var quality: int = Quality.MEDIUM
var steer_sensitivity: float = 1.0      # 0.5 .. 1.5
var pace: int = 2                    # سرعة السباق: 0 هادئة، 1 متوسطة، 2 سريعة
const PACE := [0.76, 0.86, 1.0]      # السرعات الثابتة في النسخ السابقة (لتحويل الأزمنة القديمة)؛ الحالية في Pace.gd
var control: int = 0               # القيادة: 0 لمس الجانبين، 1 إبهام واحد، 2 إمالة الهاتف
var control_set: bool = false      # اختارها اللاعب بنفسه (شاشة الاختيار قبل أول سباق)
var lane_mode: bool = true          # سحبة = مسار (الافتراضي)، أو توجيه حر
var sfx_volume: float = 0.8
var music_volume: float = 0.7
var show_fps: bool = false
var auto_quality: bool = true
var res_k: float = 1.0            # تخفيض تلقائي لدقة المشهد على هذا الهاتف
var chosen: bool = false          # اختارها اللاعب بنفسه: لا نرفعها
var ups: int = 4                  # محاولات استعادة الجودة الباقية
var slow: bool = false            # هاتف ضعيف جدًا: دقة أقل، مسافة أقصر، أربعة متسابقين
var fps_cap: int = 0               # 30 على هاتف لا يلحق بستين: ثابتة أنعم من متأرجحة
var hd: bool = false              # دقة الشاشة الكاملة وحواف أنعم (للأجهزة القوية)
var vibration: bool = true
var haptic_state: int = 0          # حالة الاهتزاز الدقيق على هذا الهاتف (Haptics)
var waterfall_track: bool = true # حلبة الشلالات الجديدة (10 مقاطع، تجريبية)
var branch_track: bool = false    # حلبة التفرعات متعددة الارتفاعات (Graybox تجريبي)
var nature3d: bool = true        # نباتات وصخور ثلاثية الأبعاد (اختبار A/B)
var premium_track: bool = false   # حلبة الغابة التجريبية (بريميوم): تخطيط متعرج + ديكور حقيقي
var selected_character: String = "fox"   # الشخصية المختارة (انظر Characters.gd)
var best_time: float = 0.0        # أفضل زمن في وادي الشلالات (الحلبة الأولى)
var best_times: Dictionary = {}   # لبقية الحلبات: معرّف -> زمن
var track: String = "waterfalls"  # آخر حلبة مختارة
var difficulty: int = 1           # 0 سهل، 1 متوسط، 2 صعب
var laps: int = 1                 # كم لفة في السباق (للبركان: كم مرة تُقطع لفاته الثلاث)
var elim: bool = false            # نوع السباق: إقصاء
var room_max: int = 4             # حجم غرفة الأصدقاء
var perf_log: Array = []          # آخر السباقات: [حلبة، إطارات، p95، إعداد] لتقرير الأداء
var ghost: bool = true            # سابق طيفك: أفضل زمن لك يركض معك
var times: Dictionary = {}        # وقت كل حلبة (DayTime): معرّف -> رقم الاختيار
var tutorial_done: bool = false
var parry_tip: bool = false       # شُرح له زر الدرع
var assist: bool = true           # مساعد القيادة: يتفادى العوائق حين يرتاح الإصبع، ويقفز وحده في المستوى السهل
## العملات والجواهر تُخزَّن في الذاكرة مموّهة: برامج البحث عن الأرقام في الذاكرة لا تجدها.
var _mk := randi() | 1
var _c := _mk
var _g := _mk + 77
var total_coins: int:
	get: return _c ^ _mk
	set(v): _c = v ^ _mk
var gems: int:
	get: return (_g - 77) ^ _mk
	set(v): _g = (v ^ _mk) + 77
var receipts: Array = []          # مشتريات سُلّمت جواهرها (كي لا تُسلَّم مرتين)
var paying: bool = false          # بدأ شراءً لم تصل جواهره بعد: نسأل المتجر عنه عند الفتح
var bell: bool = true             # تذكير يومي واحد
var bell_asked: bool = false
var rated_at: int = 0
var xp: int = 0
var language: String = "ar"
var player_name: String = "ALI"
var races_played: int = 0
var wins: int = 0


func _ready() -> void:
	Safe.migrate()
	load_settings()


func load_settings() -> void:
	var cf := ConfigFile.new()
	if Safe.read(cf, PATH) != OK:
		_guess()
		language = Loc.guess()      # أول تشغيل: لغة الهاتف
		Loc.set_lang(language)
		return
	quality = clampi(int(cf.get_value("gfx", "quality", Quality.MEDIUM)), 0, 2)
	auto_quality = bool(cf.get_value("gfx", "auto_quality", true))
	hd = bool(cf.get_value("gfx", "hd", false))
	res_k = clampf(float(cf.get_value("gfx", "res_k", 1.0)), RES_MIN, 1.0)
	slow = bool(cf.get_value("gfx", "slow", false))
	fps_cap = 30 if int(cf.get_value("gfx", "fps_cap", 0)) == 30 else 0
	if int(cf.get_value("gfx", "perf_v", 0)) < 4:      # 1.1.2 أخف كثيرًا: ما خُفّض من قبل يُقاس من جديد، مرة واحدة
		if auto_quality:
			_guess()
		slow = slow and quality == Quality.LOW
		fps_cap = 0
		res_k = 1.0
	if fps_cap == 30 and int(cf.get_value("gfx", "perf_v", 0)) < 5:      # قبل 1.1.3 بقيت الدقة في أدنى حد بعد التثبيت على 30
		res_k = 1.0
	chosen = bool(cf.get_value("gfx", "chosen", false))
	ups = int(cf.get_value("gfx", "ups", 4))
	show_fps = bool(cf.get_value("gfx", "show_fps", false))
	steer_sensitivity = clampf(float(cf.get_value("controls", "sensitivity", 1.0)), 0.4, 1.8)
	control = clampi(int(cf.get_value("controls", "scheme", 0)), 0, 2)
	control_set = bool(cf.get_value("controls", "scheme_set", false))
	pace = clampi(int(cf.get_value("controls", "pace", 2)), 0, 2)
	if not cf.has_section_key("controls", "pace_v"):      # من 1.0.2 «سريعة» هي الافتراضية: من حُفظت له السرعة الافتراضية السابقة ينتقل إليها مرة واحدة
		if pace == 1:
			pace = 2
	vibration = bool(cf.get_value("controls", "vibration", true))
	haptic_state = int(cf.get_value("controls", "haptic_state", 0))
	premium_track = bool(cf.get_value("gfx", "premium_track", false))
	nature3d = bool(cf.get_value("gfx", "nature3d", true))
	branch_track = bool(cf.get_value("gfx", "branch_track", false))
	waterfall_track = bool(cf.get_value("gfx", "waterfall_track", true))
	sfx_volume = clampf(float(cf.get_value("audio", "sfx", 0.8)), 0.0, 1.0)
	music_volume = clampf(float(cf.get_value("audio", "music", 0.7)), 0.0, 1.0)
	selected_character = str(cf.get_value("progress", "character", "fox"))
	best_time = float(cf.get_value("progress", "best_time", 0.0))
	best_times = cf.get_value("progress", "best_times", {})
	if not cf.has_section_key("controls", "pace"):      # أزمنة قديمة سُجلت بالسرعة السابقة: تُحوّل كي تبقى قابلة للتحطيم
		best_time /= PACE[1]
		for k in best_times:
			best_times[k] = float(best_times[k]) / PACE[1]
	track = str(cf.get_value("progress", "track", "waterfalls"))
	difficulty = clampi(int(cf.get_value("progress", "difficulty", 1)), 0, 2)
	laps = clampi(int(cf.get_value("progress", "laps", 1)), 1, 3)
	assist = bool(cf.get_value("controls", "assist", true))
	ghost = bool(cf.get_value("progress", "ghost", true))
	elim = bool(cf.get_value("progress", "elim", false))
	room_max = 6 if int(cf.get_value("progress", "room_max", 4)) == 6 else 4
	perf_log = cf.get_value("gfx", "perf_log", [])
	times = cf.get_value("progress", "times", {})
	tutorial_done = bool(cf.get_value("progress", "tutorial_done", int(cf.get_value("progress", "races", 0)) > 0))
	receipts = cf.get_value("progress", "receipts", [])
	paying = bool(cf.get_value("ui", "paying", false))
	bell = bool(cf.get_value("ui", "bell", true))
	bell_asked = bool(cf.get_value("ui", "bell_asked", false))
	rated_at = int(cf.get_value("ui", "rated_at", 0))
	parry_tip = bool(cf.get_value("progress", "parry_tip", false))
	total_coins = int(cf.get_value("progress", "coins", 0))
	gems = int(cf.get_value("progress", "gems", 0))
	xp = int(cf.get_value("progress", "xp", int(cf.get_value("progress", "races", 0)) * 50 + int(cf.get_value("progress", "wins", 0)) * 100 + total_coins))      # كان يُحسب من العملات فيهبط المستوى عند الشراء
	language = str(cf.get_value("ui", "lang", "ar"))
	Loc.set_lang(language)
	player_name = str(cf.get_value("progress", "name", "ALI"))
	races_played = int(cf.get_value("progress", "races", 0))
	wins = int(cf.get_value("progress", "wins", 0))


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("gfx", "quality", quality)
	cf.set_value("gfx", "auto_quality", auto_quality)
	cf.set_value("gfx", "hd", hd)
	cf.set_value("gfx", "res_k", res_k)
	cf.set_value("gfx", "slow", slow)
	cf.set_value("gfx", "fps_cap", fps_cap)
	cf.set_value("gfx", "perf_v", 5)
	cf.set_value("gfx", "chosen", chosen)
	cf.set_value("gfx", "ups", ups)
	cf.set_value("gfx", "show_fps", show_fps)
	cf.set_value("controls", "sensitivity", steer_sensitivity)
	cf.set_value("controls", "scheme", control)
	cf.set_value("controls", "scheme_set", control_set)
	cf.set_value("controls", "pace", pace)
	cf.set_value("controls", "pace_v", 2)
	cf.set_value("controls", "vibration", vibration)
	cf.set_value("controls", "haptic_state", haptic_state)
	cf.set_value("gfx", "premium_track", premium_track)
	cf.set_value("gfx", "nature3d", nature3d)
	cf.set_value("gfx", "branch_track", branch_track)
	cf.set_value("gfx", "waterfall_track", waterfall_track)
	cf.set_value("audio", "sfx", sfx_volume)
	cf.set_value("audio", "music", music_volume)
	cf.set_value("progress", "character", selected_character)
	cf.set_value("progress", "best_time", best_time)
	cf.set_value("progress", "best_times", best_times)
	cf.set_value("progress", "track", track)
	cf.set_value("progress", "difficulty", difficulty)
	cf.set_value("progress", "laps", laps)
	cf.set_value("progress", "ghost", ghost)
	cf.set_value("progress", "elim", elim)
	cf.set_value("progress", "room_max", room_max)
	cf.set_value("gfx", "perf_log", perf_log)
	cf.set_value("progress", "times", times)
	cf.set_value("progress", "tutorial_done", tutorial_done)
	cf.set_value("progress", "receipts", receipts)
	cf.set_value("ui", "paying", paying)
	cf.set_value("ui", "bell", bell)
	cf.set_value("ui", "bell_asked", bell_asked)
	cf.set_value("ui", "rated_at", rated_at)
	cf.set_value("progress", "parry_tip", parry_tip)
	cf.set_value("controls", "assist", assist)
	cf.set_value("progress", "coins", total_coins)
	cf.set_value("progress", "gems", gems)
	cf.set_value("progress", "xp", xp)
	cf.set_value("ui", "lang", language)
	cf.set_value("progress", "name", player_name)
	cf.set_value("progress", "races", races_played)
	cf.set_value("progress", "wins", wins)
	Safe.write(cf, PATH)


func reset_defaults() -> void:
	_guess()
	steer_sensitivity = 1.0
	lane_mode = true
	control = 0
	pace = 2
	sfx_volume = 0.8
	music_volume = 0.7
	show_fps = false
	auto_quality = true
	hd = false
	vibration = true
	premium_track = false
	branch_track = false
	waterfall_track = true
	save_settings()
	quality_changed.emit()


const RES_MIN := 0.7


## سقف الإطارات: شاشات 90 و120 هرتز ترسم ضعف العمل بلا داعٍ فتسخن وتفرغ البطارية. القوائم أهدأ من السباق.
func fps(menu := false) -> int:
	if fps_cap == 30 or menu and slow:
		return 30
	# نطلب من الشاشة نفسها 60 (سقف 60 على شاشة 90 يعطي إطارات متفاوتة 11 ثم 22 مللي ثانية)
	if Engine.has_singleton("CrazyPlay"):
		Engine.get_singleton("CrazyPlay").screenRate(0.0 if quality == Quality.HIGH and not menu else 60.0)
	return 0


## الجودة الأولى حسب الهاتف، والتخفيف التلقائي يتكفل بالباقي.
func _guess() -> void:
	quality = Quality.LOW if weak_phone() else Quality.MEDIUM
	slow = very_weak()
	fps_cap = 0
	res_k = 1.0
	hd = false


## خطوة تخفيف حسب ما يحققه الهاتف فعلًا: كلما ابتعد عن الهدف كانت القفزة أكبر بدل انتظار خطوات صغيرة. تعيد نوع الخطوة أو "".
func step_down(fps: float, racing := true) -> String:
	if not racing:      # المشهد الافتتاحي يجهّز الشيدرات والمعالج لم يرفع سرعته: لا نحكم على الهاتف منه إلا بالدقة
		return "" if hd or slow or fps_cap == 30 else step_res(fps)
	if fps_cap == 30:
		if fps >= 26.0:
			return ""
	elif fps >= 53.0:
		return ""
	if hd:
		if fps >= 44.0:
			return ""
		hd = false
		return "hd"
	if quality > Quality.LOW and fps < 34.0:
		quality = Quality.LOW
		slow = slow or fps < 24.0
		res_k = 1.0
		return "quality"
	if quality == Quality.LOW and not slow and fps < 34.0:
		slow = true
		res_k = 1.0
		return "slow"
	if res_k > RES_MIN + 0.02:
		res_k = maxf(res_k - (0.15 if fps < 45.0 else 0.08), RES_MIN)
		return "res"
	if quality > Quality.LOW:
		if fps >= 46.0:
			return ""
		quality -= 1
		res_k = 1.0
		return "quality"
	if not slow and fps < 46.0:
		slow = true
		res_k = 1.0
		return "slow"
	if fps < 42.0 and fps_cap != 30:
		fps_cap = 30
		res_k = 1.0      # نصف الإطارات يعني ضعف الوقت لكل إطار: تعود الدقة، وتنزل من جديد فقط إن لم يلحق
		return "cap"
	return ""


## الجودة التي اختارها اللاعب تبقى بظلالها وألوانها، والدقة وحدها تنزل قليلًا حتى يرتاح الهاتف.
func step_res(fps: float) -> String:
	if fps >= 53.0 or res_k <= 0.56:
		return ""
	res_k = maxf(res_k - (0.15 if fps < 45.0 else 0.08), 0.55)
	return "res"


## بعد سباق مرتاح تمامًا: هاتف نزل بسبب بطء عابر يستعيد جودته خطوة خطوة، ومحاولات قليلة حتى لا يتأرجح.
func step_up(fps: float, p95_ms: float) -> bool:
	if ups <= 0 or fps_cap == 30 or fps < 58.0 or p95_ms > 18.5:
		return false
	if not auto_quality:
		if res_k >= 1.0:
			return false
		res_k = minf(res_k + 0.08, 1.0)
	elif slow or res_k < 1.0:
		slow = false
		res_k = 1.0
	elif quality == Quality.LOW and not chosen and not weak_phone():
		quality = Quality.MEDIUM
	else:
		return false
	ups -= 1
	return true


static func ram_gb() -> float:
	if Engine.has_singleton("CrazyPlay"):      # جودو لا يعرف ذاكرة الهاتف على أندرويد
		return float(Engine.get_singleton("CrazyPlay").ramMb()) / 1024.0
	return float(OS.get_memory_info().get("physical", -1)) / 1073741824.0


static func very_weak() -> bool:
	if OS.get_name() != "Android":
		return false
	var ram := ram_gb()
	return ram > 0.0 and ram < 2.3 or OS.get_processor_count() <= 4 or feeble_gpu(RenderingServer.get_video_adapter_name())


static func feeble_gpu(n: String) -> bool:
	n = n.to_lower()
	for k in ["mali-t", "mali-4", "g31", "ge8", "videocore"]:
		if k in n:
			return true
	return "adreno" in n and _digits(n) > 0 and _digits(n) < 509


static func _digits(n: String) -> int:
	var d := ""
	for ch in n:
		if ch >= "0" and ch <= "9":
			d += ch
	return int(d)


## هاتف ضعيف؟ ذاكرة قليلة أو معالج رسوم قديم. لأول تشغيل فقط، واللاعب يغيّرها متى شاء.
static func weak_phone() -> bool:
	if OS.get_name() != "Android":
		return false
	var ram := ram_gb()
	return ram > 0.0 and ram < 3.9 or OS.get_processor_count() <= 4 or weak_gpu(RenderingServer.get_video_adapter_name())


static func weak_gpu(n: String) -> bool:
	n = n.to_lower()
	if "mali" in n:
		for k in ["mali-t", "mali-4", "g31", "g51", "g52", "g57 mc1"]:
			if k in n:
				return true
	if "adreno" in n:
		return _digits(n) > 0 and _digits(n) < 618
	return "powervr" in n or "videocore" in n


static func rec_id(id: String, n: int) -> String:
	return id if n <= 1 else "%s*%d" % [id, n]


func best_of(id: String) -> float:
	return best_time if id == "waterfalls" else float(best_times.get(id, 0.0))


func set_best(id: String, t: float) -> void:
	if id == "waterfalls":
		best_time = t
	else:
		best_times[id] = t


func set_quality(q: int) -> void:
	quality = clampi(q, 0, 2)
	chosen = true
	ups = 4
	res_k = 1.0
	slow = false      # اختيار اللاعب: نبدأ القياس من جديد
	fps_cap = 0
	auto_quality = quality == Quality.LOW      # ما يختاره اللاعب بنفسه لا تنزله اللعبة أبدًا (والمنخفضة قد تُخفَّف أكثر على هاتف ضعيف جدًا)
	quality_changed.emit()


## معاملات الجودة تُقرأ من مكان واحد.
func profile() -> Dictionary:
	var p := _profile()
	p.scale *= res_k
	return p


## دقة رسم المشهد: عدد أسطر يكفي العين مع مرشّح الحدّة (Sharp)، لا كل نقاط الشاشة. شاشة 1224 سطرًا كانت ترسم ضعف العمل بلا فرق يُرى.
static func lines(k: float, n: float) -> float:
	var h := float(DisplayServer.window_get_size().y)
	return minf(k, n / maxf(h, 1.0))


func _profile() -> Dictionary:
	match quality:
		Quality.LOW:
			if slow:
				return {"scale": lines(0.80, 720.0) if hd else 0.52, "msaa": 0, "shadows": false, "density": 0.2, "view": 150.0, "outline": false, "fog": true}
			return {"scale": lines(1.0, 900.0) if hd else 0.62, "msaa": 0, "shadows": false, "density": 0.3, "view": 150.0, "outline": false, "fog": true}
		Quality.HIGH:
			return {"scale": lines(1.0, 1080.0) if hd else lines(0.86, 800.0), "msaa": 2, "shadows": true, "density": 1.0, "view": 260.0, "outline": true, "fog": true}
		_:
			# الوضع المميز أثقل على البكسل (خامات PBR): دقة أقل على الشاشات عالية الدقة
			return {"scale": lines(1.0, 1080.0) if hd else 0.70 if premium_track else lines(0.80, 756.0), "msaa": 2 if hd else 0, "shadows": true, "density": 0.65, "view": 200.0, "outline": true, "fog": true}


func quality_name() -> String:
	return Loc.t(["منخفضة", "متوسطة", "عالية"][quality])


## تطبيق إعدادات المنفذ (Viewport) على الشاشة الحالية.
func apply_to_viewport(vp: Viewport, light: DirectionalLight3D = null) -> void:
	var p := profile()
	vp.scaling_3d_scale = p.scale
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.mesh_lod_threshold = 6.0 if quality == Quality.LOW else 3.0 if quality != Quality.HIGH else 2.0      # تبسيط المجسمات البعيدة بالبكسل
	match int(p.msaa):
		2: vp.msaa_3d = Viewport.MSAA_2X
		4: vp.msaa_3d = Viewport.MSAA_4X
		_: vp.msaa_3d = Viewport.MSAA_DISABLED
	if light:
		light.shadow_enabled = bool(p.shadows)
