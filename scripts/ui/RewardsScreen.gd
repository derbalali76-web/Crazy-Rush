class_name RewardsScreen
extends ScreenBase
## شاشة المكافآت: الهدية اليومية (٧ أيام)، صندوق النجوم، جائزة المستوى، وصندوق بالجواهر.

const PNL := Rect2(622, 98, 1202, 618)


func _init() -> void:
	bg_path = "res://assets/ui/c_m_day.webp"


func _rebuild() -> void:
	for c in _root.get_children():
		if c != _bg_rect:
			c.queue_free()
	_host = _root
	_build()


func icon(n: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/rewards/%s.webp" % n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.add_child(t)
	return t


func _green(r: Rect2, text: String, cb: Callable, size := 32, on := true) -> void:
	box(r, Color("27c43a") if on else Color("3a4378"), Color("b6ff8a") if on else Color("6a74a8"), int(r.size.y * 0.45), 3)
	txt(text, r, size, Color.WHITE if on else Color("aab4dc"), Color("0e5a1c") if on else Color("1b2350"), 6)
	if on:
		hit(r, cb)


func _pop(loot: Array, title: String, chest: bool) -> void:
	if loot.is_empty():
		return
	RewardPopup.open(self, loot, title, chest).finished.connect(_rebuild)


func _build() -> void:
	topbar(Rect2(1325, 23, 63, 49), Rect2(1613, 29, 62, 43), Rect2(1700, 0, 126, 96))
	txt(Loc.t("المكافآت"), Rect2(748, 14, 250, 72), 42, Color.WHITE, Color("3a0a70"), 7)
	live_hero(Vector2(322, 660), 390)
	box(PNL, Color("10267e"), Color("4fa8ff"), 34, 6)
	var mid_ := Control.new()      # المحتوى في وسط اللوحة
	mid_.position.x = 26
	mid_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(mid_)
	_host = mid_
	_daily()
	_level()
	_host = _root
	_stars()


func _daily() -> void:
	var ready := Rewards.daily_ready()
	var cur := Rewards.daily_index()
	var done := Rewards.daily_done()
	txt(Loc.t("الهدية اليومية"), Rect2(1330 if Loc.rtl() else 666, 112, 400, 56), 38, Color("ffe45a"), Color("4a1a00"), 7, false, HORIZONTAL_ALIGNMENT_RIGHT if Loc.rtl() else HORIZONTAL_ALIGNMENT_LEFT)
	txt(Loc.t("عد كل يوم لجائزة أكبر"), Rect2(860 if Loc.rtl() else 1076, 118, 460, 46), 24, Color("cfe0ff"), Color("0a1a5a"), 4, false, HORIZONTAL_ALIGNMENT_RIGHT if Loc.rtl() else HORIZONTAL_ALIGNMENT_LEFT)
	for i in range(7):
		var big := i == 6
		var w := 144.0
		var r := Rect2(1744.0 - ((i + 1) if Loc.rtl() else (7 - i)) * (w + 11.0), 174, w, 232)      # باتجاه القراءة
		var today := ready and i == cur
		var got := i < done
		box(r, Color("ffb61e") if today else (Color("6a22c8") if big else Color("1c46b8")), Color.WHITE if today else (Color("ffd84a") if big else Color("5a9aff")), 24, 5 if today else 3)
		txt(Loc.t("اليوم %d") % (i + 1), Rect2(r.position.x, r.position.y + 8, w, 40), 26, Color.WHITE, Color("5a2a00") if today else Color("0a1a5a"), 5)
		var g: Dictionary = Rewards.DAILY[i]
		var kind := "chest" if g.has("chest") else ("coin" if g.has("coins") else "gem")
		var ic := icon(kind, Rect2(r.position.x + 20, r.position.y + 50, w - 40, 80 if today else 104))
		if today:
			ic.pivot_offset = ic.size * 0.5
			var tw := ic.create_tween().set_loops()
			tw.tween_property(ic, "scale", Vector2.ONE * 1.10, 0.5).set_trans(Tween.TRANS_SINE)
			tw.tween_property(ic, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
		var tx := Loc.t("زي + جواهر") if g.has("chest") else str(int(g.get("coins", g.get("gems", 0))))
		if today:
			_green(Rect2(r.position.x + 10, r.position.y + 172, w - 20, 50), Loc.t("استلام"), func(): _pop(Rewards.claim_daily(), Loc.t("هدية اليوم"), big), 28)
			if big:
				txt(tx, Rect2(r.position.x + 4, r.position.y + 128, w - 8, 40), 24, Color.WHITE, Color("5a2a00"), 5)
			else:
				num(tx, Rect2(r.position.x, r.position.y + 130, w, 38), 30)
		elif got:
			box(r, Color(0.03, 0.05, 0.25, 0.60), Color(0, 0, 0, 0), 24, 0)
			txt("✓", Rect2(r.position.x, r.position.y + 60, w, 90), 84, Color("7dff6a"), Color("0a4a14"), 9)
			txt(Loc.t("تم"), Rect2(r.position.x, r.position.y + 172, w, 46), 26, Color("bfffb0"), Color("0a3a14"), 5)
		elif big:
			txt(tx, Rect2(r.position.x + 4, r.position.y + 172, w - 8, 46), 24, Color("ffe45a"), Color("2a0a60"), 5)
		else:
			num(tx, Rect2(r.position.x, r.position.y + 172, w, 46), 32)


func _level() -> void:
	# جائزة المستوى
	var lv := Rewards.next_level()
	var ready := Rewards.level_ready()
	var a := Rect2(1204, 424, 540, 268)
	box(a, Color("1c46b8"), Color("5a9aff"), 28, 3)
	txt(Loc.t("جائزة المستوى %d") % lv, Rect2(a.position.x + 20, a.position.y + 12, 500, 50), 32, Color("ffe45a"), Color("0a1a5a"), 6)
	var p := Rewards.level_progress()
	var k := 1.0 if ready else float(p[1]) / float(p[2])
	box(Rect2(a.position.x + 30, a.position.y + 70, 480, 40), Color("0b1c52"), Color("7ab0ff"), 20, 2)
	box(Rect2(a.position.x + 34, a.position.y + 74, maxf(472.0 * k, 32.0), 32), Color("ffc21a"), Color("fff0a0"), 16, 2)
	txt("%d / %d XP" % [int(p[2]) if ready else int(p[1]), int(p[2])], Rect2(a.position.x + 30, a.position.y + 70, 480, 40), 24, Color.WHITE, Color("0a1a5a"), 5)
	var g := Rewards.level_reward(lv)
	var items := [["coin", str(int(g.coins))]]
	if g.has("gems"):
		items.append(["gem", str(int(g.gems))])
	if g.has("costume"):
		items.append(["chest", Loc.t("زي")])
	for i in range(items.size()):
		var x := a.position.x + 500.0 - (i + 1) * 88.0
		icon(items[i][0], Rect2(x, a.position.y + 122, 78, 74))
		num(items[i][1], Rect2(x - 6, a.position.y + 198, 90, 40), 28)
	_green(Rect2(a.position.x + 28, a.position.y + 150, 200, 74), Loc.t("استلام") if ready else Loc.t("واصل اللعب"), func(): _pop(Rewards.claim_level(), Loc.t("المستوى %d!") % lv, false), 32 if ready else 26, ready)
	# صندوق اليوم: محتواه ظاهر قبل الدفع
	var b := Rect2(650, 424, 540, 268)
	var got := Rewards.box_done()
	box(b, Color("4a1a9a"), Color("c08aff"), 28, 3)
	txt(Loc.t("صندوق اليوم"), Rect2(b.position.x + 20, b.position.y + 10, 500, 50), 32, Color("ffe45a"), Color("2a0a60"), 6)
	var inside := Rewards.box()
	for i in range(inside.size()):
		var it: Dictionary = inside[i]
		var r := Rect2(b.position.x + 290 + (i if inside.size() > 1 else 0.5) * 122.0, b.position.y + 68, 114, 172)
		box(r, Color("2a0f6a"), Color("ffd54a") if it.t != "coins" else Color("8a6ae0"), 18, 3)
		var ic := icon("coin", Rect2(r.position + Vector2(6, 8), Vector2(102, 116)))
		if it.t == "costume":
			ic.texture = Characters.look(it.id, it.k)
		elif it.t == "trail":
			ic.texture = Extras.icon("trail", it.k)
		elif it.t == "emote":      # شخصيته تؤديه أمامه
			ic.visible = false
			var hv := HeroView.new()
			_host.add_child(hv)
			hv.setup(Rect2(r.position + Vector2(5, 6), Vector2(104, 122)), 2.7)
			hv.cam.position.y = 1.15
			var me := Settings.selected_character
			var f := hv.add_hero(me, Rewards.worn(me), 0.0, 0.0, 1.0, 0.35)
			if f is FoxyGLB and (f as FoxyGLB).face != null:
				(f as FoxyGLB).face.voiced = false
			f.emote_id = it.k
			var tw := f.create_tween().set_loops()
			tw.tween_callback(f.start_emote)
			tw.tween_interval(Extras.emote_len(it.k) + 1.2)
		if it.t == "coins":
			num(str(int(it.n)), Rect2(r.position.x, r.position.y + 126, 114, 40), 30)
		else:
			txt(Loc.t("زي") if it.t == "costume" else Extras.label(it.t, it.k), Rect2(r.position.x + 4, r.position.y + 128, 106, 38), 24, Color.WHITE, Color("2a0a60"), 4)
	txt(Loc.t("ترى ما فيه قبل أن تفتحه، ويتغير كل يوم"), Rect2(b.position.x + 16, b.position.y + 66, 264, 96), 23, Color("ecdcff"), Color("2a0a60"), 4, true)
	if got:
		txt(Loc.t("عد غدًا"), Rect2(b.position.x + 28, b.position.y + 172, 250, 70), 34, Color("9dff8a"), Color("0a3a14"), 6)
	else:
		var ok: bool = Settings.gems >= Rewards.CHEST_GEMS
		_green(Rect2(b.position.x + 28, b.position.y + 170, 250, 78), "", func(): _pop(Rewards.buy_box(), Loc.t("صندوق اليوم"), true), 32, ok)
		txt(Loc.t("افتح"), Rect2(b.position.x + 150, b.position.y + 170, 116, 78), 34, Color.WHITE, Color("0e5a1c") if ok else Color("1b2350"), 7)
		icon("gem", Rect2(b.position.x + 44, b.position.y + 183, 52, 52))
		num(str(Rewards.CHEST_GEMS), Rect2(b.position.x + 94, b.position.y + 184, 56, 50), 34)


## الصندوق المرسوم أعلى فوكسي = صندوق النجوم
func _stars() -> void:
	var n := Rewards.chests()
	if n > 0:
		txt(Loc.t("اضغط لفتح الصندوق!") if n == 1 else Loc.t("اضغط للفتح: %d صناديق") % n, Rect2(176, 268, 344, 40), 28, Color("ffe45a"), Color("2a0a60"), 5)
		hit(Rect2(130, 90, 440, 230), func(): _pop(Rewards.open_chest(), Loc.t("صندوق النجوم"), true))
	else:
		txt(Loc.t("صندوق النجوم %d من %d") % [Rewards.stars(), Rewards.STARS_PER_CHEST], Rect2(176, 268, 344, 40), 26, Color.WHITE, Color("2a0a60"), 5)
	for i in range(Rewards.STARS_PER_CHEST):
		var ic := icon("star", Rect2(98 + (9 - i) * 35.5, 734, 40, 40))
		if i >= Rewards.stars() and n == 0:
			ic.modulate = Color(0.25, 0.25, 0.5, 0.75)
	txt(Loc.t("كل سباق يعطيك نجومًا: الأول 3، الثاني 2"), Rect2(700, 740, 800, 60), 30, Color("ffe84a"), Color("4a1a00"), 6)
