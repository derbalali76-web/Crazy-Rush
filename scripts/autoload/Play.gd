extends Node
## خدمات متجر Google Play عبر إضافة أندرويد CrazyPlay (ci/android): حزم الجواهر، الرمز المحفوظ، تذكير يومي واحد، بطاقة التقييم، ومقطع أجمل لقطة.
## على غير أندرويد لا يعمل شيء منها، وfake للاختبارات.

signal goods_changed
signal receipt(json: String, sig: String, token: String)
signal recalled(code: String)
signal buy_failed(why: String)      # cancel، wait (دفع نقدي ينتظر)، net...

const PACKS := ["gems_50", "gems_140", "gems_300", "gems_650", "gems_1400", "gems_3000"]

var prices := {}                    # المنتج -> سعره بعملة بلد اللاعب، كما يعطيه المتجر
var _p: Object = null
var _recall := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.has_singleton("CrazyPlay"):
		_p = Engine.get_singleton("CrazyPlay")
		_p.connect("ev", _on_ev)


func on() -> bool:
	return _p != null


func _on_ev(kind: String, data: String) -> void:
	match kind:
		"goods":
			var v: Variant = JSON.parse_string(data)
			prices = v if v is Dictionary else {}
			goods_changed.emit()
		"shop_off":
			prices = {}
			goods_changed.emit()
		"receipt":
			var r: Variant = JSON.parse_string(data)
			if r is Dictionary:
				receipt.emit(str(r.json), str(r.sig), str(r.token))
		"buy_no":
			buy_failed.emit(data)
		"buy_wait":
			buy_failed.emit("wait")
		"recall":
			if _recall:
				_recall = false
				recalled.emit(data)


func shop() -> void:
	if _p:
		_p.shopOpen(PackedStringArray(PACKS))


func buy(id: String, account: String) -> void:
	if _p:
		_p.shopBuy(id, account)
	else:
		buy_failed.emit("none")


func done(token: String) -> void:
	if _p:
		_p.shopDone(token)


func keep(code: String) -> void:
	if _p:
		_p.keep(code)


## الرمز المحفوظ. إن لم تُجب خدمة Google خلال ثوانٍ نكمل بلا رمز.
func recall() -> void:
	if _p == null:
		recalled.emit("")
		return
	_recall = true
	_p.recall()
	await get_tree().create_timer(6.0).timeout
	if _recall:
		_recall = false
		recalled.emit("")


func signer() -> String:
	return str(_p.signer()) if _p else ""


# ------------------------------------------------------------------ التذكير اليومي
const LINES := [
	["هديتك اليومية جاهزة 🎁", "افتح اللعبة وخذها قبل أن ينتهي اليوم"],
	["تحدي اليوم بدأ 🏁", "حلبة واحدة للعالم كله: أين ستكون في الترتيب؟"],
	["منافسوك يتدربون 💨", "سباق قصير يكفي لتبقى في المقدمة"],
	["هديتك ما زالت تنتظرك 🎁", "كل يوم تلعب فيه تكبر الهدية"],
	["اشتقنا إليك 🦊", "الحلبة خالية من دونك"],
]


## يُطلب الإذن مرة واحدة، بعد أن يحب اللاعب اللعبة.
func bell_wants_ask() -> bool:
	return _p != null and Settings.bell and not Settings.bell_asked and Settings.races_played >= 3 and int(_p.bellState()) == 0


func bell_ask() -> void:
	Settings.bell_asked = true
	Settings.save_settings()
	if _p:
		_p.bellAsk()


func bell_plan() -> void:
	if _p == null:
		return
	var out := PackedStringArray()
	if Settings.bell and Settings.tutorial_done:
		for l in LINES:
			out.append(Loc.t(l[0]))
			out.append(Loc.t(l[1]))
	_p.bellSet(out)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		bell_plan()


# ------------------------------------------------------------------ التقييم
const RATE_EVERY := 60 * 86400


## بعد فوز جميل، مرة كل شهرين على الأكثر. Google تقرر هل تظهر البطاقة.
func rate_after_win() -> void:
	var now := int(Time.get_unix_time_from_system())
	if _p == null or Settings.races_played < 12 or Settings.wins < 3 or now - Settings.rated_at < RATE_EVERY:
		return
	Settings.rated_at = now
	Settings.save_settings()
	_p.rate()


# ------------------------------------------------------------------ الفيديو والمشاركة
func film_start(path: String, w: int, h: int, fps: int) -> bool:
	return _p != null and bool(_p.filmStart(ProjectSettings.globalize_path(path), w, h, fps))


func film_frame(rgb: PackedByteArray) -> bool:
	return _p != null and bool(_p.filmFrame(rgb))


func film_end() -> bool:
	return _p != null and bool(_p.filmEnd())


func share_file(path: String, mime: String, text: String) -> bool:
	return _p != null and bool(_p.shareFile(ProjectSettings.globalize_path(path), mime, text))
