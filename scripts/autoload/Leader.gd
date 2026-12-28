extends Node
## جدول الصدارة على الإنترنت (اختياري): أفضل زمن هذا الأسبوع في كل حلبة، ومجموع النقاط، بين العالم والبلد والأصدقاء.
## الاسم جاهز (ثلاثة أرقام يترجمها كل هاتف بلغته) فلا نص يكتبه أحد. المفتاح السري يولد على الهاتف ولا يخرج إلا إلى الخادم.
## الخادم: tools/rooms-server/worker.js (Board). يفحص تسجيل السباق قبل قبول الزمن.

signal run_done(r: Dictionary)

const URL := "https://crazy-rush-rooms.derbalali76.workers.dev/b/"
const PATH := "user://leader.cfg"
const TICKET_LIFE := 1500.0
const NOUNS := [
	["الثعلب", "Fox", "Renard", "Zorro", "狐狸", "Raposa", "Tilki", "Rubah", "लोमड़ी"], ["الصقر", "Falcon", "Faucon", "Halcón", "猎鹰", "Falcão", "Şahin", "Elang", "बाज़"], ["النمر", "Tiger", "Tigre", "Tigre", "老虎", "Tigre", "Kaplan", "Harimau", "बाघ"], ["الأسد", "Lion", "Lion", "León", "狮子", "Leão", "Aslan", "Singa", "शेर"],
	["الذئب", "Wolf", "Loup", "Lobo", "灰狼", "Lobo", "Kurt", "Serigala", "भेड़िया"], ["الباندا", "Panda", "Panda", "Panda", "熊猫", "Panda", "Panda", "Panda", "पांडा"], ["الدلفين", "Dolphin", "Dauphin", "Delfín", "海豚", "Golfinho", "Yunus", "Lumba-lumba", "डॉल्फ़िन"], ["الفهد", "Cheetah", "Guépard", "Guepardo", "猎豹", "Guepardo", "Çita", "Cheetah", "चीता"],
	["الحصان", "Horse", "Cheval", "Caballo", "骏马", "Cavalo", "At", "Kuda", "घोड़ा"], ["الأرنب", "Rabbit", "Lapin", "Conejo", "兔子", "Coelho", "Tavşan", "Kelinci", "खरगोश"], ["الدب", "Bear", "Ours", "Oso", "大熊", "Urso", "Ayı", "Beruang", "भालू"], ["الجمل", "Camel", "Chameau", "Camello", "骆驼", "Camelo", "Deve", "Unta", "ऊँट"],
	["البطريق", "Penguin", "Pingouin", "Pingüino", "企鹅", "Pinguim", "Penguen", "Penguin", "पेंगुइन"], ["الكوالا", "Koala", "Koala", "Koala", "考拉", "Coala", "Koala", "Koala", "कोआला"], ["القنفذ", "Hedgehog", "Hérisson", "Erizo", "刺猬", "Ouriço", "Kirpi", "Landak", "साही"], ["الغزال", "Deer", "Cerf", "Ciervo", "小鹿", "Cervo", "Geyik", "Rusa", "हिरण"],
	["الببغاء", "Parrot", "Perroquet", "Loro", "鹦鹉", "Papagaio", "Papağan", "Beo", "तोता"], ["التمساح", "Crocodile", "Crocodile", "Cocodrilo", "鳄鱼", "Crocodilo", "Timsah", "Buaya", "मगरमच्छ"], ["التنين", "Dragon", "Dragon", "Dragón", "飞龙", "Dragão", "Ejderha", "Naga", "ड्रैगन"], ["الفيل", "Elephant", "Éléphant", "Elefante", "大象", "Elefante", "Fil", "Gajah", "हाथी"],
]
const ADJ := [
	["السريع", "Swift", "Rapide", "Veloz", "飞速", "Veloz", "Hızlı", "Cepat", "तेज़"], ["الشجاع", "Brave", "Courageux", "Valiente", "勇敢", "Valente", "Cesur", "Berani", "बहादुर"], ["الذكي", "Clever", "Malin", "Listo", "聪明", "Esperto", "Akıllı", "Cerdik", "चतुर"], ["المرح", "Happy", "Joyeux", "Alegre", "快乐", "Feliz", "Neşeli", "Ceria", "खुश"],
	["الذهبي", "Golden", "Doré", "Dorado", "金色", "Dourado", "Altın", "Emas", "सुनहरा"], ["القوي", "Strong", "Fort", "Fuerte", "强壮", "Forte", "Güçlü", "Kuat", "ताकतवर"], ["الأزرق", "Blue", "Bleu", "Azul", "蓝色", "Azul", "Mavi", "Biru", "नीला"], ["الأحمر", "Red", "Rouge", "Rojo", "红色", "Vermelho", "Kırmızı", "Merah", "लाल"],
	["الأخضر", "Green", "Vert", "Verde", "绿色", "Verde", "Yeşil", "Hijau", "हरा"], ["الأبيض", "White", "Blanc", "Blanco", "白色", "Branco", "Beyaz", "Putih", "सफ़ेद"], ["اللامع", "Shiny", "Brillant", "Brillante", "闪亮", "Brilhante", "Parlak", "Berkilau", "चमकीला"], ["الهادئ", "Calm", "Calme", "Tranquilo", "冷静", "Calmo", "Sakin", "Tenang", "शांत"],
	["النشيط", "Lively", "Vif", "Ágil", "灵活", "Ágil", "Çevik", "Lincah", "फुर्तीला"], ["المضحك", "Funny", "Drôle", "Gracioso", "搞笑", "Engraçado", "Komik", "Lucu", "मज़ेदार"], ["العملاق", "Giant", "Géant", "Gigante", "巨大", "Gigante", "Dev", "Raksasa", "विशाल"], ["النبيل", "Noble", "Noble", "Noble", "高贵", "Nobre", "Soylu", "Mulia", "नेक"],
	["البري", "Wild", "Sauvage", "Salvaje", "狂野", "Selvagem", "Vahşi", "Liar", "जंगली"], ["المحظوظ", "Lucky", "Chanceux", "Afortunado", "幸运", "Sortudo", "Şanslı", "Beruntung", "भाग्यशाली"], ["السحري", "Magic", "Magique", "Mágico", "魔法", "Mágico", "Sihirli", "Ajaib", "जादुई"], ["النجمي", "Starry", "Étoilé", "Estelar", "星空", "Estelar", "Yıldızlı", "Bintang", "सितारा"],
]
## جوائز الأسبوع حسب المركز في مجموع العالم: [آخر مركز، عملات، جواهر]
const PRIZES := [[1, 3000, 15], [3, 2000, 10], [10, 1500, 6], [50, 800, 3], [1 << 30, 300, 0]]

var base := URL
var id := ""
var key := ""
var a := 0
var b := 0
var n := 1
var cc := ""
var pals := {}                  # من لعبنا معهم في غرفة الأصدقاء: رقمه في الصدارة -> اسمه في الغرفة (يبقى على الهاتف)
var paid := -1                  # آخر أسبوع استُلمت جائزته
var racing := ""                # حلبة سباق الصدارة الجاري
var daily := false               # السباق الجاري هو تحدي اليوم
var day_ghost: GhostRun          # طيف متصدر اليوم
var day_by := ""                 # اسمه
var day_paid := -1              # آخر يوم استُلمت جائزة إنهائه
var last := {}                  # نتيجة آخر إرسال
var _tickets := {}              # حلبة -> [تذكرة، وقتها]
var _pushed := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("editor") and OS.has_environment("CR_BOARD"):      # خادم محلي للاختبار
		base = OS.get_environment("CR_BOARD")
	read()


func read() -> void:
	var cf := ConfigFile.new()
	if Safe.read(cf, PATH) == OK:
		id = good_id(str(cf.get_value("me", "id", "")))
		key = str(cf.get_value("me", "key", ""))
		a = clampi(int(cf.get_value("me", "a", 0)), 0, NOUNS.size() - 1)
		b = clampi(int(cf.get_value("me", "b", 0)), 0, ADJ.size() - 1)
		n = clampi(int(cf.get_value("me", "n", 1)), 1, 999)
		cc = str(cf.get_value("me", "cc", ""))
		pals = cf.get_value("me", "pals", {})
		paid = int(cf.get_value("me", "paid", -1))
		day_paid = int(cf.get_value("me", "day_paid", -1))
	else:
		roll()
		cc = Countries.guess()


func save() -> void:
	var cf := ConfigFile.new()
	for k in ["id", "key", "a", "b", "n", "cc", "pals", "paid", "day_paid"]:
		cf.set_value("me", k, get(k))
	Safe.write(cf, PATH)


func joined() -> bool:
	return id != ""


static func good_id(s: String) -> String:
	if s.length() != 16:
		return ""
	for c in s:
		if not c in "0123456789abcdef":
			return ""
	return s


func roll() -> void:
	a = randi() % NOUNS.size()
	b = randi() % ADJ.size()
	n = randi_range(1, 999)


static func name_of(d: Dictionary) -> String:
	var l: int = Loc.COL.get(Loc.lang, 1)
	var x := str(NOUNS[clampi(int(d.get("a", 0)), 0, NOUNS.size() - 1)][l])
	var y := str(ADJ[clampi(int(d.get("b", 0)), 0, ADJ.size() - 1)][l])
	var k := int(d.get("n", 1))
	if Loc.lang == "zh":
		return "%s%s%d" % [y, x, k]
	return "%s %s %d" % ([y, x, k] if Loc.lang in ["en", "tr", "hi"] else [x, y, k])


func my_name() -> String:
	return name_of({"a": a, "b": b, "n": n})


# ------------------------------------------------------------------ الاتصال
## يعيد جواب الخادم، أو {"e": السبب}. "net" = لا إنترنت.
func _post(act: String, d: Dictionary) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 12.0
	add_child(h)
	var out := {"e": "net"}
	if h.request(base + act, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(d)) == OK:
		var r: Array = await h.request_completed
		if int(r[0]) == HTTPRequest.RESULT_SUCCESS:
			var v: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
			if v is Dictionary:
				out = v
	h.queue_free()
	return out


func _face() -> Dictionary:
	var c: String = Settings.selected_character
	return {"a": a, "b": b, "n": n, "cc": cc, "ch": c, "co": Rewards.worn(c)}


func ask(act: String, d := {}) -> Dictionary:
	if id == "":
		return {"e": "who"}
	d.merge({"id": id, "key": key})
	var r := await _post(act, d)
	if r.get("e", "") == "who" and id != "" and act != "del":      # غاب 90 يومًا فمُسح سجله: نسجله من جديد بالاسم نفسه
		id = ""
		if await join() == "":
			d.id = id
			d.key = key
			r = await _post(act, d)
	return r


## ينضم إلى الصدارة. يعيد "" عند النجاح.
func join() -> String:
	key = Crypto.new().generate_random_bytes(16).hex_encode()
	var d := _face()
	d.key = key
	var r := await _post("new", d)
	if good_id(str(r.get("id", ""))) == "":
		return str(r.get("e", "net"))
	id = str(r.id)
	_pushed = JSON.stringify(_face())
	if paid < 0:
		paid = int(r.get("week", 0)) - 1      # لا جائزة عن أسبوع لم يشارك فيه
	save()
	return ""


## الاسم أو البلد أو الشخصية تغيّرت: نبلغ الخادم مرة واحدة.
func push() -> void:
	var f := _face()
	var s := JSON.stringify(f)
	if id == "" or s == _pushed:
		return
	if not (await ask("me", f)).has("e"):
		_pushed = s


## يمسح كل شيء من الخادم ثم من الهاتف.
func forget() -> bool:
	if id != "":
		var r := await ask("del")
		if r.has("e") and r.e != "who":
			return false
	id = ""
	key = ""
	_tickets.clear()
	_pushed = ""
	last = {}
	roll()
	save()
	return true


func top(track: String, scope: String) -> Dictionary:
	var d := {"track": track, "scope": scope}
	if scope == "friends":
		d["pals"] = pals.keys()
	return await ask("top", d)


# ------------------------------------------------------------------ الأصدقاء
## عند بدء سباق في غرفة: من انضم منهم إلى الصدارة يظهر في لوحة الأصدقاء.
func meet(players: Dictionary) -> void:
	var was := pals.size()
	for q in players:
		var p := good_id(str(players[q].get("lb", "")))
		if p != "" and p != id and pals.size() < 200:
			pals[p] = str(players[q].name)
	if pals.size() != was:
		save()


# ------------------------------------------------------------------ سباق الصدارة
## تذكرة بوقت البداية من الخادم: الزمن المُرسل لا يمكن أن يكون أطول مما مضى منذ أخذها.
func ticket(track: String) -> String:
	var t: Array = _tickets.get(track, ["", 0.0])
	if t[0] != "" and Time.get_ticks_msec() / 1000.0 - float(t[1]) < TICKET_LIFE:
		return t[0]
	var r := await ask("go", {"track": track})
	if not r.has("ticket"):
		return ""
	_tickets[track] = [str(r.ticket), Time.get_ticks_msec() / 1000.0]
	return str(r.ticket)


const DAY_COINS := 150


## طيف متصدر تحدي اليوم. لا يوقف السباق إن تعذر.
func fetch_ghost() -> void:
	day_ghost = null
	day_by = ""
	var r := await ask("ghost")
	if r.has("data") and r.get("by") is Dictionary:
		day_ghost = GhostRun.from_text(str(r.data), str(r.by.get("ch", "fox")), int(r.by.get("co", 0)), int(r.ms))
		if day_ghost:
			day_by = name_of(r.by)


## التسجيل مختصرًا: زمن بالمئات وتقدم بعُشر المتر، مرتان في الثانية.
static func pack(g: GhostRun, t: float, length: float) -> Array:
	var out := []
	for i in range(0, g.count(), 5):
		var q := roundi(g.d[i * GhostRun.N] * 100.0)
		if t * 100.0 - q > 20.0 and (out.is_empty() or q > out[-2]):
			out.append_array([q, roundi(g.d[i * GhostRun.N + 1] * 10.0)])
	out.append_array([roundi(t * 100.0), roundi(length * 10.0)])
	return out


func send_run(track: String, t: float, g: GhostRun, length: float) -> void:
	last = {"wait": true, "track": track}
	var d := {"track": track, "ms": roundi(t * 100.0) * 10, "rec": pack(g, t, length), "ticket": str(_tickets.get(track, [""])[0])}
	if daily:
		d["daily"] = 1
		d["ghost"] = g.to_text()
	var r := {}
	for k in range(3):      # اتصال متقطع: نعيد المحاولة
		r = await ask("run", d.duplicate())
		if r.get("e", "") != "net":
			break
		await get_tree().create_timer(2.0).timeout
	if r.get("e", "") == "ticket":
		_tickets.erase(track)
	if r.has("daily"):
		var today := int(Time.get_unix_time_from_system() / 86400.0)
		if today > day_paid:
			day_paid = today
			save()
			Rewards.give(DAY_COINS)
			r["day_coins"] = DAY_COINS
	r["track"] = track
	r["ms"] = d.ms
	last = r
	run_done.emit(r)


## جائزة الأسبوع الماضي، مرة واحدة: {} إن لم تكن.
func week_prize() -> Dictionary:
	var r := await ask("last")
	if r.has("e") or int(r.week) <= paid:
		return {}
	paid = int(r.week)
	save()
	if int(r.r) <= 0:
		return {}
	for p in PRIZES:
		if int(r.r) <= int(p[0]):
			Rewards.give(int(p[1]), int(p[2]))
			return {"rank": int(r.r), "total": int(r.total), "coins": int(p[1]), "gems": int(p[2])}
	return {}


static func clock(ms: int) -> String:
	return "%d:%05.2f" % [ms / 60000, (ms % 60000) / 1000.0]
