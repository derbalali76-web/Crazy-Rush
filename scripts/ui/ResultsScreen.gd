class_name ResultsScreen
extends ScreenBase
## شاشة نتائج السباق: صورة بلا نصوص (منصّة بلا شخصيات)؛ الشخصيات والأسماء والأزمنة والمكافآت حقيقية.
## الشخصيات تأتي من سجلّ Characters (entry.character، وإلا فوكسي).

signal replay_pressed
signal restart_pressed
signal home_pressed
signal next_pressed

const ROWS := [210.0, 273.0, 335.0, 397.0, 459.0, 521.0]      # الأربعة الأولى مرسومة في الصورة، والبقية تُرسم هنا
const ROW_H := 54.0
## منصّة التتويج: {x مركز الشخصية، y القدمين، k الحجم}
const VIEW := Rect2(560, 96, 940, 276)      # نافذة المنصة ثلاثية الأبعاد
const PODIUM := [
	{"x": 1038.0, "y": 324.0, "k": 1.0},     # الأول
	{"x": 736.0, "y": 350.0, "k": 0.94},    # الثاني
	{"x": 1344.0, "y": 356.0, "k": 0.94},   # الثالث
]
const PX_M := 104.0                         # بكسل لكل متر في النافذة

var data: Dictionary = {}


func _init() -> void:
	bg_path = "res://assets/ui/c_results.webp"


func _build() -> void:
	var st: Array = data.get("standings", [])
	var cup := int(data.get("cup", -1))
	var ttl := Loc.t("سباق الإقصاء" if data.get("elim", false) else "نتيجة السباق")
	var stg: Dictionary = data.get("stage", {})
	if not stg.is_empty():
		ttl = "%s · \u2066%d-%d\u2069" % [Loc.t("المغامرة"), int(stg.w) + 1, int(stg.n) % Adventure.PER + 1]
	if data.get("board", false):
		ttl = Loc.t("تحدي اليوم" if Leader.daily else "سباق الصدارة")
	if cup >= 0:
		ttl = "%s %s" % [Loc.t(BoardScreen.CUP_NAMES[cup]), Loc.digits("%d/%d" % [Ranking.cup_progress(cup), int(Ranking.CUPS[cup]["races"])])]
		_cup_table(cup)
	txt(ttl, Rect2(660, 28, 540, 92), 66, Color.WHITE, Color("0a1a5a"), 9)
	_podium(st)
	# المكافآت: عملات السباق + جائزة المركز، والجواهر، وتقدم صندوق النجوم
	var pz: Dictionary = data.get("prize", {})
	var got := int(data.get("coins", 0))
	var bonus := int(pz.get("bonus", 0))
	txt(Loc.t("مكافآتك"), Rect2(870, 418, 370, 54), 38, Color.WHITE, Color("0a1a5a"), 7)
	var cn := num("%d" % got, Rect2(790, 486, 130, 62), 42)
	if bonus > 0:
		var bl := txt(Loc.t("+%d للمركز") % bonus, Rect2(915, 490, 135, 54), 24, Color("9affa0"), Color("0a3a14"), 5)
		var tw := create_tween()
		tw.tween_interval(0.9)
		tw.tween_method(func(v: float):
			cn.text = UiKit.fmt_int(int(v)), float(got), float(got + bonus), 0.8)
		tw.tween_property(bl, "modulate:a", 0.75, 0.2)
	num("+%d" % int(pz.get("gems", 0)), Rect2(1285, 486, 190, 62), 44)
	if pz.has("xp"):
		var up: bool = pz.get("level_up", false)
		var xb := Rect2(1520, 470, 190, 54)
		box(xb, Color("27a83a") if up else Color("16308c"), Color("c8ffa0") if up else Color("5a9aff"), 27, 3)
		txt(Loc.t("مستوى جديد!") if up else "+%d XP" % int(pz.xp), xb, 26, Color.WHITE, Color("0a1a5a"), 5)
	_star_row(int(pz.get("stars", 0)))
	_double_button(got + bonus, cn)
	if data.get("new_best", false):
		txt(Loc.t("رقم قياسي جديد!"), Rect2(1330, 150, 300, 50) if cup < 0 else Rect2(1210, 146, 270, 44), 30, Color("fff3a0"), Color("5a3a00"), 7)
	# جدول الترتيب
	for k in range(st.size(), 4):      # صفوف مرسومة في الصورة لا متسابق فيها
		box(Rect2(108, ROWS[k] - 31, 446, 62), Color("0a2690"), Color(0, 0, 0, 0), 0, 0)
	for k in range(mini(st.size(), ROWS.size())):
		_row(k, st[k])
	if not stg.is_empty():
		_stage_box(stg, data.get("stage_got", {}))
	elif data.get("board", false):
		_board_box()
	elif cup < 0 and data.has("rival_hits"):
		_my_race()
	# الأزرار
	var online: bool = data.get("online", false)
	txt(Loc.t("الغرفة" if online else "الصدارة" if data.get("board", false) else "الخريطة" if not stg.is_empty() else "التالي"), Rect2(1080, 715, 160, 80), 40, Color.WHITE, Color("0b4a12"), 7)
	hit(Rect2(375, 705, 240, 105), func(): home_pressed.emit())
	if cup >= 0 or online:      # نتيجة البطولة لا تُعاد، وسباق الأصدقاء يعيده صاحب الغرفة
		unavailable(Rect2(680, 705, 300, 105), 20, false, 0.6, 50)
	else:
		hit(Rect2(680, 705, 300, 105), func(): restart_pressed.emit())
	hit(Rect2(1050, 705, 430, 105), func(): next_pressed.emit())
	if data.get("replay", false):      # أجمل لقطة في السباق
		var rb := Rect2(1512, 712, 318, 92)
		var pb := box(rb, Color("7a35e0"), Color("ffd54a"), 46, 5)
		var tri := Polygon2D.new()
		tri.color = Color("ffd23a")
		tri.polygon = PackedVector2Array([Vector2(34, 26), Vector2(34, 66), Vector2(68, 46)])
		pb.add_child(tri)
		txt(Loc.t("أجمل لقطة"), Rect2(rb.position.x + 72, rb.position.y, rb.size.x - 92, rb.size.y), 38, Color.WHITE, Color("2a0a60"), 7)
		hit(rb, func(): replay_pressed.emit())
	var perf := "FPS %.0f  •  p95 %.0f ms  •  %s" % [float(data.get("avg_fps", 0)), float(data.get("p95_ms", 0)), str(data.get("quality", ""))]
	txt(perf, Rect2(1450, 6, 400, 28), 16, Color("c9ffd6"), Color("0a1a5a"), 4, false, HORIZONTAL_ALIGNMENT_RIGHT)


## الثلاثة الأوائل بمجسماتهم وأزيائهم على المنصة: الأول يحتفل ثم يؤدي كل واحد حركته.
func _podium(st: Array) -> void:
	var units := VIEW.size.y / PX_M
	var shades := []
	for k in range(mini(3, st.size())):
		var pd: Dictionary = PODIUM[k]
		var pts := PackedVector2Array()
		for q in range(24):
			pts.append(Vector2(float(pd.x) + cos(TAU * q / 24.0) * 62.0 * float(pd.k), float(pd.y) - 4.0 + sin(TAU * q / 24.0) * 11.0))
		var sh := Polygon2D.new()
		sh.polygon = pts
		sh.color = Color(0.15, 0.05, 0.0, 0.35)
		_root.add_child(sh)
		shades.append(sh)
	var hv := HeroView.new()
	_root.add_child(hv)
	hv.setup(VIEW, units)
	for k in range(mini(3, st.size())):
		var pd: Dictionary = PODIUM[k]
		var x := (float(pd.x) - VIEW.get_center().x) / PX_M
		var f := hv.add_hero(str(st[k].get("character", "fox")), int(st[k].get("costume", 0)), x, (VIEW.end.y - float(pd.y)) / PX_M - 0.10, float(pd.k), [0.0, -0.35, 0.35][k])
		f.emote_id = int(st[k].get("emote", 0))
		if k == 0:
			f.anim = Foxy.Anim.CHEER
		var tm := Timer.new()
		tm.wait_time = 4.2
		tm.autostart = true
		add_child(tm)
		tm.timeout.connect(f.start_emote)
		if k > 0:
			var tw := f.create_tween()
			tw.tween_interval(0.5 + 0.7 * k)
			tw.tween_callback(f.start_emote)


## «سباقك»: أرقام هذا السباق في المساحة تحت الترتيب.
func _my_race() -> void:
	if (data.get("standings", []) as Array).size() > 4:
		_my_race_small()
		return
	var b := Rect2(118, 442, 428, 232)
	box(b, Color("10339e"), Color("4f8aff"), 26, 3)
	txt(Loc.t("سباقك"), Rect2(b.position.x, b.position.y + 6, b.size.x, 42), 28, Color("ffe45a"), Color("0a1a5a"), 6)
	var best := float(data.get("best", 0.0))
	var rows := [
		[Loc.t("أفضل زمن"), "%02d:%05.2f" % [int(best) / 60, fmod(best, 60.0)] if best > 0.0 else "-"],
		[Loc.t("لكمات أصابت"), str(int(data.get("rival_hits", 0)))],
		[Loc.t("لكمات تلقيتها"), str(int(data.get("times_hit", 0)))],
		[Loc.t("تعثر وسقوط"), str(int(data.get("stumbles", 0)) + int(data.get("falls", 0)))],
	]
	for k in range(rows.size()):
		var y := b.position.y + 52 + 43 * k
		box(Rect2(b.position.x + 12, y, b.size.x - 24, 38), Color(0.02, 0.07, 0.33, 0.75), Color(0, 0, 0, 0), 14, 0)
		txt(rows[k][0], Rect2(b.position.x + 160, y, 238, 38), 24, Color.WHITE, Color("0a1a5a"), 4, false, HORIZONTAL_ALIGNMENT_RIGHT)
		num(rows[k][1], Rect2(b.position.x + 22, y, 140, 38), 24)


## المغامرة: الأهداف الثلاثة، وما تحقق منها نجمة ذهبية.
func _stage_box(st: Dictionary, got: Dictionary) -> void:
	var n := int(got.get("stars", 0))
	var small: bool = (data.get("standings", []) as Array).size() > 4
	var b := Rect2(113, 556, 436, 120) if small else Rect2(118, 442, 428, 232)
	box(b, Color("4a1a9a"), Color("ffd54a"), 24, 4)
	var h := (b.size.y - 12.0) / 3.0
	for i in range(3):
		var y := b.position.y + 6 + i * h
		var ic := _icon("star", Rect2(b.end.x - 62, y + (h - 46) * 0.5, 46, 46))
		if i >= n:
			ic.modulate = Color(0.20, 0.14, 0.45, 0.95)
		else:
			ic.scale = Vector2.ZERO
			var tw := ic.create_tween()
			tw.tween_interval(0.5 + 0.35 * i)
			tw.tween_callback(func(): Snd.sfx("coin", -4.0, 1.0 + 0.15 * i))
			tw.tween_property(ic, "scale", Vector2.ONE * 1.1, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		txt(Adventure.goal_text(st, i), Rect2(b.position.x + 14, y, b.size.x - 84, h), 28 if not small else 24, Color("ffe45a") if i < n else Color("c9b8f0"), Color("2a0a60"), 5)
	if int(got.get("coins", 0)) > 0:
		txt(Loc.t("النجوم: +%d") % int(got.coins), Rect2(1206, 146, 280, 44), 30, Color("ffe45a"), Color("5a3a00"), 7)
	elif n == 0:
		txt(Loc.t("حاول من جديد"), Rect2(1206, 146, 280, 44), 30, Color("ffb0a0"), Color("5a0a10"), 7)


## سباق الصدارة: مركزي بين كل اللاعبين هذا الأسبوع، بعد جواب الخادم.
var _bb: Control


func _board_box() -> void:
	var small: bool = (data.get("standings", []) as Array).size() > 4
	var b := Rect2(113, 556, 436, 120) if small else Rect2(118, 442, 428, 232)
	if _bb:
		_bb.queue_free()
	_bb = Control.new()
	_bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bb)
	_host = _bb
	var r: Dictionary = Leader.last
	var lines := []
	if r.is_empty() or r.get("wait", false):
		lines = [[Loc.t("نرسل زمنك إلى الصدارة..."), Color.WHITE]]
		if not Leader.run_done.is_connected(_on_sent):
			Leader.run_done.connect(_on_sent)
	elif r.has("e"):
		lines = [[Loc.t("لم يصل زمنك إلى الصدارة"), Color("ffb0a0")], [Loc.t("تأكد من الإنترنت") if r.e == "net" else Loc.t("أعد السباق من شاشة الصدارة"), Color.WHITE]]
	elif r.get("me") is Dictionary:
		lines = [[Loc.t("المركز %d من %d") % [int(r.me.r), int(r.total)], Color("ffe45a")]]
		if r.get("better", false):
			lines.append([Loc.t("رقم قياسي جديد!" if r.has("daily") else "أفضل زمن لك هذا الأسبوع!"), Color("9dffb0")])
		else:
			lines.append([("%s: %%s" % Loc.t("أفضل زمن") if r.has("daily") else Loc.t("أفضلك هذا الأسبوع: %s")) % Leader.clock(int(r.best)), Color.WHITE])
		if r.get("up") is Dictionary:
			lines.append([Loc.t("%s ث لتتجاوز %s") % ["%.2f" % ((absi(int(r.me.v) - int(r.up.v)) + 10) / 1000.0), Leader.name_of(r.up)], Color("dfe9ff")])
		else:
			lines.append([Loc.t("أنت في الصدارة!"), Color("ffe45a")])
	if r.has("day_coins"):
		txt("+%d" % int(r.day_coins), Rect2(1206, 146, 280, 44), 32, Color("ffe45a"), Color("5a3a00"), 7)
	box(b, Color("4a1a9a"), Color("ffd54a"), 24, 4)
	var h := (b.size.y - 10.0) / lines.size()
	for k in range(lines.size()):
		txt(lines[k][0], Rect2(b.position.x + 12, b.position.y + 5 + k * h, b.size.x - 24, h), 30 if k == 0 else 24, lines[k][1], Color("2a0a60"), 5)
	_host = _root


func _on_sent(_r: Dictionary) -> void:
	if is_inside_tree():
		_board_box()


## مع ستة متسابقين: الأرقام نفسها في أربع خانات صغيرة تحت الترتيب.
func _my_race_small() -> void:
	var best := float(data.get("best", 0.0))
	var cells := [
		[Loc.t("أفضل زمن"), "%02d:%05.2f" % [int(best) / 60, fmod(best, 60.0)] if best > 0.0 else "-"],
		[Loc.t("تعثر وسقوط"), str(int(data.get("stumbles", 0)) + int(data.get("falls", 0)))],
		[Loc.t("لكمات أصابت"), str(int(data.get("rival_hits", 0)))],
		[Loc.t("لكمات تلقيتها"), str(int(data.get("times_hit", 0)))],
	]
	for k in range(4):
		var b := Rect2(118 + 217 * (1 - k % 2), 558 + 60 * (k / 2), 211, 55)
		box(b, Color("10339e"), Color("4f8aff"), 16, 2)
		txt(cells[k][0], Rect2(b.position.x + 92, b.position.y + 6, 114, 43), 20, Color("ffe9a0"), Color("0a1a5a"), 4)
		num(cells[k][1], Rect2(b.position.x + 4, b.position.y + 6, 90, 43), 21)


## إعلان اختياري يضاعف عملات هذا السباق مرة واحدة.
func _double_button(n: int, cn: Label) -> void:
	if n <= 0 or not Ads.supported():
		return
	Ads.warm()
	var r := Rect2(1520, 540, 190, 112)
	var b := box(r, Color("7a3ae0"), Color("ffd54a"), 28, 5)
	var a := txt("▶ ×2", Rect2(r.position.x, r.position.y + 6, r.size.x, 56), 44, Color("ffe45a"), Color("2a0a5a"), 7)
	var l := txt(Loc.t("ضاعف العملات"), Rect2(r.position.x + 8, r.position.y + 62, r.size.x - 16, 40), 24, Color.WHITE, Color("2a0a5a"), 5)
	var done := [false]
	hit(r, func():
		if done[0]:
			return
		done[0] = true
		l.text = "..."
		Ads.watch(Rewards.give.bind(n, 0))
		var ok: bool = await Ads.closed
		if not is_instance_valid(l):
			return
		if ok:
			cn.text = UiKit.fmt_int(n * 2)
			Snd.sfx("rankup", -2.0)
			a.text = "✓ ×2"
			b.modulate.a = 0.7
			l.text = Loc.t("تم")
		else:
			done[0] = false
			l.text = Loc.t("لا إعلان الآن"))


func _icon(n: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/rewards/%s.webp" % n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.position = r.position
	t.size = r.size
	t.pivot_offset = r.size * 0.5
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.add_child(t)
	return t


## صف صندوق النجوم: النجوم الجديدة تقفز واحدة بعد أخرى، وعند الاكتمال يصير زرًا لفتح الصندوق.
func _star_row(fresh: int) -> void:
	var r := Rect2(640, 562, 850, 112)
	box(r, Color("4a1a9a"), Color("ffd54a"), 44, 5)
	var n := Rewards.chests()
	var ch := _icon("chest", Rect2(r.position.x + 18, r.position.y + 4, 124, 104))
	if n > 0:
		txt(Loc.t("افتح الصندوق!"), Rect2(r.position.x + 170, r.position.y + 10, 640, 92), 52, Color("ffe45a"), Color("4a1a00"), 9)
		var tw := ch.create_tween().set_loops()
		tw.tween_property(ch, "rotation", 0.12, 0.10)
		tw.tween_property(ch, "rotation", -0.12, 0.18)
		tw.tween_property(ch, "rotation", 0.0, 0.10)
		tw.tween_interval(0.7)
		hit(r, func():
			var loot := Rewards.open_chest()
			if not loot.is_empty():
				RewardPopup.open(self, loot, Loc.t("صندوق النجوم"), true).finished.connect(func(): _star_row(0)))
		return
	var have := Rewards.stars()
	for i in range(Rewards.STARS_PER_CHEST):
		var sr := Rect2(r.position.x + 158 + i * 47.0, r.position.y + 31, 50, 50)
		var dim := _icon("star", sr)
		dim.modulate = Color(0.20, 0.14, 0.45, 0.95)
		if i < have:
			var st := _icon("star", sr)
			if i >= have - fresh:
				st.scale = Vector2.ZERO
				var tw2 := st.create_tween()
				tw2.tween_interval(1.0 + 0.28 * (i - (have - fresh)))
				tw2.tween_callback(func(): Snd.sfx("coin", -6.0, 1.0 + 0.12 * (i - (have - fresh))))
				tw2.tween_property(st, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	txt(Loc.t("نجوم الصندوق"), Rect2(r.position.x + 636, r.position.y + 12, 200, 48), 26, Color.WHITE, Color("2a0a60"), 5)
	num("%d / %d" % [have, Rewards.STARS_PER_CHEST], Rect2(r.position.x + 636, r.position.y + 58, 200, 40), 30)


## ترتيب البطولة حتى الآن أسفل نتيجة السباق.
func _cup_table(cup: int) -> void:
	txt(Loc.t("ترتيب البطولة"), Rect2(1474, 160, 214, 40), 25, Color("ffe84a"), Color("4a1a00"), 6)
	var tb := Ranking.cup_table(cup)
	for k in range(tb.size()):
		var y := 222.0 + k * 43.0
		var me: bool = tb[k][0] == "me"
		box(Rect2(1476, y - 19, 210, 39), Color("f0a020") if me else Color("16308c"), Color.WHITE if me else Color("4f78ff"), 18, 2)
		txt(str(k + 1), Rect2(1480, y - 19, 34, 38), 22, Color.WHITE, Color("0a1a5a"), 5)
		txt(Loc.t("أنت") if me else Characters.short_name(tb[k][0]), Rect2(1516, y - 19, 112, 38), 22, Color.WHITE, Color("0a1a5a"), 5)
		num(str(tb[k][1]), Rect2(1628, y - 19, 54, 38), 23)


func _row(k: int, e: Dictionary) -> void:
	var c: float = ROWS[k]
	var is_player: bool = bool(e.get("player", false))
	if k >= 4:
		box(Rect2(113, c - 27, 436, 55), Color("08207c"), Color("4f78ff"), 27, 2)
		box(Rect2(115, c - 25, 90, 51), Color("5a63b8"), Color(0, 0, 0, 0), 25, 0)
	txt(str(k + 1), Rect2(118, c - 28, 58, 56), 40, Color.WHITE, Color("3a1a00"), 6)
	# الشخصية فوق الأفاتار المرسوم
	var frame := box(Rect2(180, c - 28, 82, 56), Color("f6b81c") if k == 0 else Color("1d3fa8"), Color.WHITE, 20, 3)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Characters.face(str(e.get("character", Settings.selected_character if is_player else "fox")), int(e.get("costume", 0)))
	if ic:
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = ic
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.size = Vector2(54, 54)
		tr.position = Vector2(194, c - 27)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(tr)
	txt(str(e.get("name", "")), Rect2(270, c - 27, 150, 54), 30, Color.WHITE, Color("0a1a5a"), 5)
	txt(str(e.get("time_text", "")), Rect2(418, c - 27, 130, 54), 26, Color.WHITE, Color("0a1a5a"), 5)
	if is_player:
		var ring := box(Rect2(112, c - 31, 440, 62), Color(0, 0, 0, 0), Color.WHITE, 28, 4)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
