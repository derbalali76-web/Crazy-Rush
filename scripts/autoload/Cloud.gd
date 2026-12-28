extends Node
## حفظ التقدم على خادم اللعبة برمز عشوائي (12 حرفًا)، بلا حساب ولا كلمة سر. الرمز يبقى في Block Store فيعود التقدم وحده بعد حذف اللعبة أو على هاتف جديد.
## هاتف واحد يكتب في كل وقت: من يستعيد التقدم على هاتف ثانٍ يوقف الأول. الخادم: tools/rooms-server/worker.js (Vault).
## وهنا أيضًا تسليم الجواهر المشتراة: الخادم وحده يتحقق من الإيصال ويقول كم جوهرة لنا.

signal changed                          # الحالة أو الرمز
signal found(sum: Dictionary)           # وُجد تقدم محفوظ لهذا اللاعب على هاتف بلا تقدم
signal paid(n: int)                     # وصلت جواهر مشتراة
signal pay_failed(why: String)

const URL := "https://crazy-rush-rooms.derbalali76.workers.dev/s/"
const PATH := "user://cloud.cfg"
const ABC := "ABCDEFGHJKMNPQRSTVWXYZ23456789"
const EVERY := 75.0                     # ثوانٍ بين حفظين على الأقل

var base := URL
var code := ""
var dev := ""
var at := 0                             # متى حُفظ آخر مرة (بساعة الخادم)
var off := false                        # أوقفه اللاعب
var moved := false                      # التقدم مفتوح على هاتف آخر
var shop := false                       # الخادم جاهز لاستلام الإيصالات
var err := ""
var racing := false                     # لا اتصال أثناء السباق
var _dirty := false
var _busy := false
var _t := 0.0
var _got: Array = []                    # جواهر سُلّمت ولم يُبلَّغ الخادم بعد
var _offer := ""                        # رمز عُثر عليه، بانتظار قرار اللاعب


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("editor"):
		base = OS.get_environment("CR_SAVE") if OS.has_environment("CR_SAVE") else ""      # الاختبارات لا تلمس الخادم الحقيقي
	var cf := ConfigFile.new()
	if Safe.read(cf, PATH) == OK:
		code = clean(str(cf.get_value("c", "code", "")))
		dev = str(cf.get_value("c", "dev", ""))
		at = int(cf.get_value("c", "at", 0))
		off = bool(cf.get_value("c", "off", false))
		moved = bool(cf.get_value("c", "moved", false))
	if dev.length() != 16:
		dev = Crypto.new().generate_random_bytes(8).hex_encode()
	Safe.changed = _mark
	_dirty = code != ""
	Play.recalled.connect(_on_recall)
	Play.receipt.connect(redeem)
	if base == "":
		return
	if code == "" and not off:
		if Play.on():
			Play.recall()
		else:
			_on_recall("")
	elif code != "":
		_t = 4.0      # أول حفظ بعد قليل من الفتح: يخبرنا أيضًا إن بقيت جواهر لم تصل


func _mark() -> void:
	_dirty = true


func _exit_tree() -> void:
	Safe.changed = Callable()


func _save() -> void:
	var cf := ConfigFile.new()
	for k in ["code", "dev", "at", "off", "moved"]:
		cf.set_value("c", k, get(k))
	var was := _dirty
	Safe.write(cf, PATH)
	_dirty = was


static func clean(s: String) -> String:
	var o := ""
	for c in s.to_upper().replace("O", "Q").replace("0", "Q").replace("I", "J").replace("1", "J").replace("L", "J"):
		if c in ABC:
			o += c
	return o if o.length() == 12 else ""


static func show_code(c: String) -> String:
	return "%s-%s-%s" % [c.substr(0, 4), c.substr(4, 4), c.substr(8, 4)] if c.length() == 12 else ""


static func make_code() -> String:
	var o := ""
	var cr := Crypto.new()
	while o.length() < 12:
		for b in cr.generate_random_bytes(24):
			if b < ABC.length() * 8 and o.length() < 12:      # بلا انحياز
				o += ABC[b % ABC.length()]
	return o


static func id_of(c: String) -> String:
	return ("id:" + c).sha256_text().substr(0, 16)


static func key_of(c: String) -> String:
	return ("key:" + c).sha256_text().substr(16, 32)


func active() -> bool:
	return code != "" and not off and not moved


func fresh() -> bool:
	return Settings.races_played == 0 and Settings.xp == 0 and not Settings.tutorial_done


# ------------------------------------------------------------------ الاتصال
func _post(act: String, c: String, d := {}) -> Dictionary:
	if base == "":
		return {"e": "net"}
	d.merge({"key": key_of(c), "dev": dev})
	var h := HTTPRequest.new()
	h.timeout = 15.0
	add_child(h)
	var out := {"e": "net"}
	if h.request(base + act + "/" + id_of(c), ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(d)) == OK:
		var r: Array = await h.request_completed
		if int(r[0]) == HTTPRequest.RESULT_SUCCESS:
			var v: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
			if v is Dictionary:
				out = v
	h.queue_free()
	return out


func _process(d: float) -> void:
	_t -= d
	if _t > 0.0 or base == "" or off or moved or _busy or racing:
		return
	if code == "":
		if _offer == "" and Settings.races_played > 0 and _asked:      # أول سباق انتهى: يُصنع له رمز
			_new_code()
		return
	if _dirty:
		push()


var _asked := false


## أول تشغيل: هل للاعب تقدم محفوظ من قبل؟
func _on_recall(text: String) -> void:
	_asked = true
	if code != "":
		return
	var c := clean(text)
	if c == "" or not fresh():
		return
	_offer = c
	var r := await _post("look", c)
	if code != "" or not fresh() or not (r.get("sum") is Dictionary) or int(r.get("rev", 0)) < 1:
		if r.get("e", "") != "net":
			_offer = ""
		return
	found.emit(r.sum)


func decline() -> void:
	_offer = ""


func _new_code() -> void:
	code = make_code()
	_save()
	Play.keep(code)
	_dirty = true
	changed.emit()


## انتهى سباق: الحفظ خلال ثوانٍ.
func soon() -> void:
	_t = minf(_t, 2.5)


func summary() -> Dictionary:
	return {"coins": Settings.total_coins, "gems": Settings.gems, "races": Settings.races_played, "wins": Settings.wins, "xp": Settings.xp, "stars": Adventure.all_stars()}


## يرسل التقدم الآن. يعيد "" عند النجاح.
func push() -> String:
	if not active():
		return "off"
	while _busy:
		await get_tree().process_frame
	_busy = true
	_dirty = false
	var got := _got.duplicate()
	var r := await _post("put", code, {"data": Safe.pack(), "sum": summary(), "got": got})
	_busy = false
	_t = EVERY
	err = str(r.get("e", ""))
	if err != "":
		_dirty = true
		if err == "moved":
			moved = true
			_save()
		changed.emit()
		return err
	at = int(r.at) / 1000
	shop = int(r.get("shop", 0)) == 1
	_got = _got.filter(func(t): return not t in got)
	_save()
	_deliver(r.get("owed", []))
	changed.emit()
	return ""


## جواهر دُفع ثمنها: تُضاف مرة واحدة لكل إيصال، ويُحفظ ذلك مع التقدم نفسه، ثم يُبلَّغ الخادم.
func _deliver(owed: Variant) -> void:
	if not (owed is Array):
		return
	var n := 0
	for o in owed:
		var t := str(o.tok)
		if not t in Settings.receipts:
			n += int(o.n)
			Settings.gems += int(o.n)
			Settings.receipts.append(t)
			if Settings.receipts.size() > 80:
				Settings.receipts.pop_front()
		if not t in _got:
			_got.append(t)
	if n > 0:
		Settings.save_settings()
		paid.emit(n)
	if not _got.is_empty():
		_dirty = true
		_t = minf(_t, 1.0)


# ------------------------------------------------------------------ الشراء
## قبل فتح نافذة الدفع: يجب أن يكون التقدم محفوظًا والخادم جاهزًا، كي لا يدفع أحد ولا تصله جواهره. يعيد "" أو السبب.
func ready_to_pay() -> String:
	off = false
	if code == "":
		_new_code()
	var e := await push()
	return e if e != "" else "" if shop else "setup"


func redeem(json: String, sig: String, token: String) -> void:
	if code == "" or base == "":
		return
	var r := {}
	for k in range(4):
		r = await _post("buy", code, {"json": json, "sig": sig})
		if r.get("e", "") != "net":
			break
		await get_tree().create_timer(2.0 + 2.0 * k).timeout
	if r.has("e"):
		pay_failed.emit(str(r.e))      # الإيصال يبقى عند Google ويُطلب من جديد عند الفتح القادم
		return
	_deliver(r.get("owed", []))
	if await push() == "":
		Play.done(token)


# ------------------------------------------------------------------ الاستعادة
## ماذا يحوي هذا الرمز؟ {} مع "e" عند الخطأ.
func look(c: String) -> Dictionary:
	c = clean(c)
	return await _post("look", c) if c != "" else {"e": "code"}


## يفتح التقدم المحفوظ على هذا الهاتف ويوقف الهاتف السابق. يعيد "" عند النجاح.
func restore(c := "") -> String:
	c = clean(c) if c != "" else _offer
	if c == "":
		return "code"
	while _busy:
		await get_tree().process_frame
	_busy = true
	var r := await _post("take", c)
	_busy = false
	if r.has("e"):
		return str(r.e)
	if not Safe.unpack(str(r.get("data", ""))):
		return "data"
	code = c
	_offer = ""
	off = false
	moved = false
	at = int(r.at) / 1000
	_got.clear()
	Safe.reread()
	_save()
	Play.keep(code)
	_t = 2.0
	_dirty = true
	changed.emit()
	return ""


## يحذف النسخة من الخادم ويوقف الحفظ.
func wipe() -> String:
	if code != "":
		var r := await _post("wipe", code)
		if r.has("e") and r.e != "who":
			return str(r.e)
	code = ""
	off = true
	at = 0
	_save()
	Play.keep("")
	changed.emit()
	return ""


func turn_on() -> void:
	off = false
	moved = false
	if code == "":
		_new_code()
	else:
		_save()
	_dirty = true
	_t = 0.0
	changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _dirty and active() and not _busy and is_inside_tree():
		push()
