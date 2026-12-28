extends Node
## اختبار الحفظ والاستعادة والشراء مع خادم محلي: CR_SAVE=http://127.0.0.1:8787/s/ godot --headless --path . res://tests/cloud.tscn
var bad := 0


func ok(c: bool, m: String) -> void:
	print("PASS " if c else "FAIL ", m)
	bad += 0 if c else 1


func _ready() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.ends_with(".cfg") or f.ends_with(".bak") or f == "seal.dat":
			DirAccess.remove_absolute("user://" + f)
	# نقل ملفات 1.0.9 (نص عادي)
	var old := ConfigFile.new()
	old.set_value("progress", "coins", 5281)
	old.set_value("progress", "gems", 10)
	old.set_value("progress", "races", 40)
	old.set_value("progress", "name", "ALI")
	old.set_value("gfx", "quality", 2)
	old.save("user://settings.cfg")
	var rw := ConfigFile.new()
	rw.set_value("r", "owned", {"fox": [1, 3]})
	rw.save("user://rewards.cfg")
	Safe.migrate()
	Safe.reread()
	ok(Settings.total_coins == 5281 and Settings.gems == 10 and Settings.quality == 2 and Settings.player_name == "ALI", "old save moved: %d coins, %d gems" % [Settings.total_coins, Settings.gems])
	Rewards._load()
	ok(Rewards._d.owned == {"fox": [1, 3]}, "old costumes moved")
	ok(Safe.coded("user://settings.cfg") and Safe.coded("user://rewards.cfg") and not "5281" in FileAccess.get_file_as_bytes("user://settings.cfg").get_string_from_ascii(), "files are encrypted")
	old.set_value("progress", "coins", 999999)
	old.save("user://settings.cfg")
	Safe.reread()
	ok(Settings.total_coins != 999999, "a plain edited file is refused (%d)" % Settings.total_coins)
	Settings.total_coins = 5281
	Settings.gems = 10
	Settings.save_settings()
	Settings.save_settings()
	var fw := FileAccess.open("user://settings.cfg", FileAccess.READ_WRITE)
	fw.store_buffer(PackedByteArray([1, 2, 3]))
	fw.close()
	Safe.reread()
	ok(Settings.total_coins == 5281, "a damaged file falls back to the copy")
	# الحفظ على الخادم
	Cloud.code = ""
	Cloud.off = false
	Cloud.moved = false
	Cloud._new_code()
	ok(Cloud.clean(Cloud.show_code(Cloud.code)) == Cloud.code and Cloud.clean(Cloud.code.to_lower()) == Cloud.code, "code %s" % Cloud.show_code(Cloud.code))
	ok(await Cloud.push() == "" and Cloud.shop, "saved online, %d bytes" % Safe.pack().length())
	var c := Cloud.code
	var phone1 := Cloud.dev
	# هاتف جديد
	Cloud.dev = Crypto.new().generate_random_bytes(8).hex_encode()
	Cloud.code = ""
	Settings.total_coins = 0
	Settings.gems = 0
	Settings.races_played = 0
	Settings.quality = 0
	Settings.player_name = "SARA"
	Settings.save_settings()
	Rewards.reset_for_tests()
	Rewards.save()
	var l := await Cloud.look(Cloud.show_code(c).to_lower())
	ok(int(l.sum.coins) == 5281 and int(l.sum.races) == 40, "look %s" % [l.get("sum")])
	ok((await Cloud.look("AAAA-BBBB-CCCC")).get("e", "") == "who", "unknown code")
	ok(await Cloud.restore(c) == "", "restore")
	Rewards._load()
	ok(Settings.total_coins == 5281 and Settings.races_played == 40 and Rewards._d.owned == {"fox": [1, 3]} and Settings.quality == 0 and Settings.player_name == "SARA", "progress is back, this phone keeps its settings and name")
	ok(await Cloud.push() == "", "the new phone saves")
	var phone2 := Cloud.dev
	Cloud.dev = phone1
	await Cloud.push()
	ok(Cloud.moved and not Cloud.active(), "the old phone stops (%s %s %s)" % [Cloud.err, phone1, phone2])
	Cloud.dev = phone2
	Cloud.moved = false
	# شراء بإيصال موقّع (المفتاح التجريبي /tmp/gp.pem)
	var out := []
	OS.execute("node", ["-e", "const c=require('crypto'),k=c.createPrivateKey(require('fs').readFileSync('/tmp/gp.pem'));const j=JSON.stringify({packageName:'com.crazyrush.game',productId:'gems_650',purchaseState:0,purchaseToken:c.randomBytes(20).toString('hex')});console.log(JSON.stringify({j,s:c.createSign('RSA-SHA1').update(j).sign(k,'base64')}))"], out)
	var rc: Dictionary = JSON.parse_string(out[0])
	var n := [0, ""]
	Cloud.paid.connect(func(q): n[0] += q)
	Cloud.pay_failed.connect(func(w): n[1] = w)
	await Cloud.redeem(rc.j, rc.s, "t")
	ok(Settings.gems == 660 and n[0] == 650, "650 gems delivered (%d)" % Settings.gems)
	await Cloud.redeem(rc.j, rc.s, "t")
	await Cloud.push()
	ok(Settings.gems == 660, "the same receipt again adds nothing")
	await Cloud.redeem(rc.j.replace("650", "3000"), rc.s, "t")
	ok(Settings.gems == 660 and n[1] == "fake", "a forged receipt is refused (%s)" % n[1])
	ok(await Cloud.wipe() == "" and Cloud.code == "" and Cloud.off and Settings.gems == 660, "wiped online, kept on the phone")
	print("RESULT fails=", bad)
	get_tree().quit()
