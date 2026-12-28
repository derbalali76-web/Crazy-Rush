class_name Safe
extends RefCounted
## ملفات الحفظ مشفّرة: من يفتح مجلد اللعبة لا يجد أرقامًا يغيّرها. الكتابة على مرحلتين مع نسخة احتياطية، فلا يفسد الملف إن انطفأ الهاتف.
## ملفات النسخ القديمة (نص عادي) تُنقل مرة واحدة في migrate، ثم لا يُقبل إلا المشفّر.

const FILES := ["settings", "rewards", "legends", "adventure", "compete", "missions", "challenges", "upgrades", "leader"]
const SEAL := "user://seal.dat"
const MAX_COINS := 400000        # سقف ما يُنقل من ملف قديم غير محمي
const MAX_GEMS := 1500

static var changed := Callable()      # يُبلَّغ Cloud بعد كل حفظ
static var _key := ""


static func key() -> String:
	if _key == "":
		var b := PackedByteArray()
		for i in range(24):
			b.append((i * 73 + 41) ^ (i * i * 7 + 19) & 255)
		_key = b.hex_encode() + "crazyrush"
	return _key


static func coded(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_length() > 16 and f.get_buffer(4).get_string_from_ascii() == "GDEC"


static func read(cf: ConfigFile, path: String) -> int:
	for p in [path, path + ".bak"]:
		if FileAccess.file_exists(p) and coded(p) and cf.load_encrypted_pass(p, key()) == OK:
			return OK
	if FileAccess.file_exists(path) and not coded(path) and not FileAccess.file_exists(SEAL):
		return cf.load(path)
	return ERR_FILE_NOT_FOUND


static func write(cf: ConfigFile, path: String) -> void:
	var tmp := path + ".tmp"
	if cf.save_encrypted_pass(tmp, key()) != OK:
		return
	if FileAccess.file_exists(path) and coded(path):
		DirAccess.rename_absolute(path, path + ".bak")
	if DirAccess.rename_absolute(tmp, path) != OK:      # بعض الأنظمة لا تستبدل الموجود
		DirAccess.remove_absolute(path)
		DirAccess.rename_absolute(tmp, path)
	if changed.is_valid():
		changed.call()


## أول تشغيل بعد التحديث: تقدم اللاعب كله ينتقل كما هو إلى الملفات المشفّرة، دفعة واحدة.
static func migrate() -> void:
	if FileAccess.file_exists(SEAL):
		return
	var ok := true
	for n in FILES:
		var path := "user://%s.cfg" % n
		if not FileAccess.file_exists(path) or coded(path):
			continue
		var cf := ConfigFile.new()
		if cf.load(path) != OK:
			continue
		if n == "settings":
			cf.set_value("progress", "coins", clampi(int(cf.get_value("progress", "coins", 0)), 0, MAX_COINS))
			cf.set_value("progress", "gems", clampi(int(cf.get_value("progress", "gems", 0)), 0, MAX_GEMS))
		write(cf, path)
		ok = ok and coded(path)
	if ok:
		var f := FileAccess.open(SEAL, FileAccess.WRITE)
		if f:
			f.store_8(1)


# ------------------------------------------------------------------ نسخة التقدم للخادم
## كل ملفات التقدم في حزمة واحدة مضغوطة. من الإعدادات قسم التقدم وحده، وبلا اسم اللاعب.
static func pack() -> String:
	var all := {}
	for n in FILES:
		var cf := ConfigFile.new()
		if read(cf, "user://%s.cfg" % n) != OK:
			continue
		var d := {}
		for s in cf.get_sections():
			if n == "settings" and s != "progress":
				continue
			d[s] = {}
			for k in cf.get_section_keys(s):
				if not (n == "settings" and k == "name") and not (n == "leader" and k == "pals"):
					d[s][k] = cf.get_value(s, k)
		all[n] = d
	var raw := var_to_bytes(all)
	var z := raw.compress(FileAccess.COMPRESSION_ZSTD)
	var head := PackedByteArray([0, 0, 0, 0])
	head.encode_u32(0, raw.size())
	return Marshalls.raw_to_base64(head + z)


## يكتب حزمة مستعادة فوق ملفات هذا الهاتف (الإعدادات الأخرى والاسم يبقيان). يعيد false إن كانت تالفة، دون أن يغيّر شيئًا.
static func unpack(t: String) -> bool:
	var b := Marshalls.base64_to_raw(t)
	if b.size() < 8:
		return false
	var n := b.decode_u32(0)
	if n < 8 or n > 4000000:
		return false
	var v: Variant = bytes_to_var(b.slice(4).decompress(n, FileAccess.COMPRESSION_ZSTD))
	if not (v is Dictionary) or not (v as Dictionary).has("settings"):
		return false
	for f in v:
		if not f in FILES or not (v[f] is Dictionary):
			continue
		var path := "user://%s.cfg" % f
		var cf := ConfigFile.new()
		if f == "settings":
			read(cf, path)
		for s in v[f]:
			for k in v[f][s]:
				cf.set_value(str(s), str(k), v[f][s][k])
		write(cf, path)
	return true


## بعد الاستعادة: كل الأصناف تعيد القراءة من الملفات.
static func reread() -> void:
	Rewards._loaded = false
	Legends._loaded = false
	Adventure._loaded = false
	Ranking._loaded = false
	Missions._loaded = false
	Challenges._loaded = false
	Upgrades._loaded = false
	Rewards._d = {}
	Legends._d = {}
	Adventure._d = {}
	Missions._d = {}
	Upgrades._d = {}
	Settings.load_settings()
	Leader.read()
