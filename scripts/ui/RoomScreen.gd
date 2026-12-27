class_name RoomScreen
extends ScreenBase
## اللعب مع الأصدقاء على الواي فاي: إنشاء غرفة أو البحث عنها، ثم غرفة الانتظار باللاعبين والحلبة. المنطق كله في Net.

const PANEL := Rect2(585, 143, 1196, 516)
const BAR := Rect2(577, 703, 1224, 107)
const SIDE := Rect2(65, 682, 471, 128)
const NAVY := Color("0a1a5a")
const GREEN := Color("1f9a3a")
const GRID := ["fox", "bombo", "ziko", "robo", "lulu", "dino", "bibo", "batboot", "kung", "sosu", "zain", "arthur"]

var web := false                # من بطاقة «غرفة الأصدقاء»: عبر الإنترنت برمز، وإلا واي فاي
var join_code := ""             # من رابط دعوة: يدخل مباشرة
var view := "home"               # home | find | code | wait | room
var _code := ""
var _paste := ""
var _body: Control
var _over: Control                # فوق المجسمات: الأسماء والحالات
var _heroes: HeroView
var _hero_key := ""
var _find_t := 0.0
var _net_ok := false
var _net_t := 0.0
var _pick: Control
var _dots: Label
var _shown_pick := false


func _init() -> void:
	bg_path = "res://assets/ui/c_tour.webp"


func _build() -> void:
	txt(Loc.t("العب مع أصدقائك"), Rect2(712, 14, 316, 76), 42, Color.WHITE, Color("3a0a60"), 7)
	topbar(Rect2(1327, 16, 62, 52), Rect2(1599, 16, 62, 52), Rect2(1700, 0, 126, 96), _home)
	# لوحة تغطي صفوف البطولات المرسومة
	box(Rect2(561, 132, 1236, 540), Color("0d2f9c"), Color("0a2580"), 30, 0)
	Net.rooms_changed.connect(func():
		if view == "find":
			_draw_view())
	Net.room_changed.connect(func():
		if view == "room":
			_draw_view())
	Net.joined.connect(func(): _go("room"))
	Net.closed.connect(func(why: String):
		_close_pick()
		_code = ""
		_go("home" if view == "room" or web and not _joining else "code" if web else "find")
		_toast(Loc.t(why), 2.6))
	_net_ok = not Net.nets().is_empty()
	if Net.on():
		web = Net.web
	_go("room" if Net.on() else "home")
	if join_code != "" and not Net.on():
		_code = join_code
		_join_code()


func _home() -> void:
	match view:
		"room":
			Net.leave()
			_go("home")
		"find", "code":
			_go("home")
		"wait":
			Net.leave()
			_go("home")
		_:
			_close()


func _go(v: String) -> void:
	view = v
	_find_t = 0.0
	if v == "code" and DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) and DisplayServer.clipboard_has():      # مرة عند فتح الشاشة: أندرويد ينبّه عند كل قراءة
		_paste = RoomPeer.code_in(DisplayServer.clipboard_get())
	if not Net.hosting and not web:
		Net.search(v == "find")
	_draw_view()


func _exit_tree() -> void:
	if not Net.hosting:
		Net.search(false)
	if Net.phase == Net.JOINING:
		Net.leave()


func _process(delta: float) -> void:
	_net_t -= delta
	if _net_t <= 0.0 and not web:
		_net_t = 1.5
		var ok := not Net.nets().is_empty()
		if ok != _net_ok:
			_net_ok = ok
			_draw_view()
	if view == "wait" and _dots and is_instance_valid(_dots):
		_find_t += delta
		_dots.text = Loc.t("جارٍ الاتصال") + " " + ".".repeat(1 + int(_find_t * 2.5) % 3)
	if view == "find":
		var was := _find_t
		_find_t += delta
		if _dots and is_instance_valid(_dots):
			_dots.text = Loc.t("أبحث عن غرف قريبة") + " " + ".".repeat(1 + int(_find_t * 2.5) % 3)
		if was < 7.0 and _find_t >= 7.0:
			_draw_view()


# ------------------------------------------------------------------ رسم الشاشة الحالية
func _draw_view() -> void:
	if not is_inside_tree():
		return
	for c in [_body, _over]:
		if c:
			c.queue_free()
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_body)
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_over)
	_host = _body
	_dots = null
	if view != "room" and _heroes:
		_heroes.queue_free()
		_heroes = null
		_hero_key = ""
	match view:
		"home": _draw_home()
		"find": _draw_find()
		"code": _draw_code()
		"wait": _draw_wait()
		"room": _draw_room()
	_host = _root
	if _pick:
		_root.move_child(_pick, -1)
		_fill_pick()


func _icon(path: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.add_child(t)
	return t


func _card(r: Rect2, top: Color, bottom: Color, edge: Color, radius := 34, bw := 5) -> Panel:
	var p := box(r, bottom, edge, radius, bw)
	var shine := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = top
	sb.set_corner_radius_all(radius - bw)
	shine.add_theme_stylebox_override("panel", sb)
	shine.position = Vector2(bw, bw)
	shine.size = Vector2(r.size.x - bw * 2, (r.size.y - bw * 2) * 0.52)
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(shine)
	return p


func _draw_home() -> void:
	var a := Rect2(600, 156, 575, 268)
	var b := Rect2(1192, 156, 575, 268)
	_card(a, Color("2cc64a"), Color("139a34"), Color("c8ffb0"))
	_card(b, Color("3a86ff"), Color("1d58d8"), Color("aee0ff"))
	_icon("res://assets/ui/room/host.webp", Rect2(a.position.x + 24, a.position.y + 46, 176, 176))
	_icon("res://assets/ui/room/join.webp", Rect2(b.position.x + 24, b.position.y + 46, 176, 176))
	txt(Loc.t("أنشئ غرفة"), Rect2(a.position.x + 205, a.position.y + 62, 345, 80), 54, Color.WHITE, Color("06451a"), 9)
	txt(Loc.t("أنت تختار الحلبة"), Rect2(a.position.x + 205, a.position.y + 146, 345, 56), 30, Color("e6ffd8"), Color("06451a"), 5)
	txt(Loc.t("انضم إلى صديق"), Rect2(b.position.x + 205, b.position.y + 62, 345, 80), 54, Color.WHITE, NAVY, 9)
	txt(Loc.t("اكتب رمز غرفته" if web else "تظهر غرفته وحدها"), Rect2(b.position.x + 205, b.position.y + 146, 345, 56), 30, Color("dcecff"), NAVY, 5)
	hit(a, _create)
	hit(b, func(): _go("code" if web else "find"))
	var steps := ["أنشئ غرفة وأرسل رمزها إلى أصدقائك", "يضغط صديقك «انضم إلى صديق» ويكتب الرمز", "حتى 6 لاعبين من أي مكان، بلا حساب"] if web else ["اتصلوا بالواي فاي نفسه، أو يشغّل أحدكم نقطة الاتصال ويتصل بها الباقون", "أحدكم ينشئ الغرفة، والباقون يضغطون «انضم إلى صديق»", "حتى 6 لاعبين، بلا إنترنت وبلا حساب"]
	for i in range(3):
		var y := 440.0 + i * 72.0
		box(Rect2(600, y, 1167, 64), Color("123ab8"), Color("2f6af0"), 26, 2)
		var right := Loc.rtl()
		var nx := 1700.0 if right else 610.0
		box(Rect2(nx, y + 6, 52, 52), Color("ffc21a"), Color.WHITE, 26, 3)
		txt(Loc.digits(str(i + 1)), Rect2(nx, y + 3, 52, 52), 32, Color("5a2300"), Color("ffe9a0"), 0)
		txt(Loc.t(steps[i]), Rect2(620 if right else 680, y, 1068, 64), 32, Color.WHITE, NAVY, 5, false, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
	_side_character()
	live_hero(Vector2(284, 590), 460)
	if web:
		_status(Loc.t("عبر الإنترنت: واي فاي أو بيانات الهاتف"), true)
		return
	_status(Loc.t("الشبكة جاهزة: يمكنكم اللعب الآن") if _net_ok else Loc.t("لست على شبكة: افتح الواي فاي أو نقطة الاتصال أولًا"), _net_ok)


func _status(t: String, ok: bool) -> void:
	box(Rect2(BAR.position.x + 12, BAR.position.y + 11, BAR.size.x - 24, BAR.size.y - 22), Color("0f7a34") if ok else Color("a8421a"), Color("9dffb0") if ok else Color("ffd0a0"), 40, 3)
	var ic := _icon("res://assets/ui/room/wifi.webp", Rect2(BAR.position.x + 34, BAR.position.y + 18, 74, 72))
	ic.modulate = Color.WHITE if ok else Color(1, 0.8, 0.7, 0.75)
	txt(t, Rect2(BAR.position.x + 120, BAR.position.y + 14, BAR.size.x - 150, 80), 38, Color.WHITE, Color("063a16") if ok else Color("4a1400"), 7)


## البطاقة البنفسجية أسفل فوكسي: شخصيتي (لمسة لتغييرها).
func _side_character() -> void:
	var c: String = Net.me.get("char", Settings.selected_character) if Net.on() else Settings.selected_character
	box(SIDE, Color("5a22c8"), Color("c9a0ff"), 40, 4)
	var f := TextureRect.new()
	f.texture = Characters.face(c, Rewards.worn(c))
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	f.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	f.position = Vector2(SIDE.position.x + 14, SIDE.position.y + 8)
	f.size = Vector2(112, 112)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.add_child(f)
	txt(Characters.character_name(c), Rect2(SIDE.position.x + 132, SIDE.position.y + 12, 326, 56), 36, Color.WHITE, Color("2a0a60"), 6)
	txt(Loc.t("المس لتغيير شخصيتك"), Rect2(SIDE.position.x + 132, SIDE.position.y + 66, 326, 46), 26, Color("ffe45a"), Color("2a0a60"), 5)
	hit(SIDE, _open_pick)


var _joining := false


func _create() -> void:
	if web:
		_joining = false
		if Net.host_web():
			_go("wait")
		else:
			_toast(Loc.t(Net.WEB_FAIL), 2.6)
		return
	if not Net.host():
		_toast(Loc.t("تعذّر إنشاء الغرفة، أعد المحاولة"))
		return
	Snd.sfx("rankup", -6.0)
	_go("room")


# ------------------------------------------------------------------ رمز الغرفة (إنترنت)
func _draw_wait() -> void:
	_icon("res://assets/ui/room/host.webp" if not _joining else "res://assets/ui/room/join.webp", Rect2(1065, 200, 236, 236))
	_dots = txt(Loc.t("جارٍ الاتصال") + " ...", Rect2(700, 460, 966, 80), 50, Color.WHITE, NAVY, 8)
	_side_character()
	live_hero(Vector2(284, 590), 460)
	_status(Loc.t("عبر الإنترنت: واي فاي أو بيانات الهاتف"), true)


## لوحة أرقام مرسومة: لا تحتاج لوحة مفاتيح الهاتف التي تغطي الشاشة.
func _draw_code() -> void:
	txt(Loc.t("اكتب رمز غرفة صديقك"), Rect2(600, 158, 560, 64), 40, Color("ffe45a"), NAVY, 7)
	for i in range(5):
		var r := Rect2(606 + i * 112, 240, 102, 128)
		var here := i == _code.length()
		box(r, Color("123ab8"), Color("ffd23a") if here else Color("5aa0ff"), 24, 5 if here else 3)
		if i < _code.length():
			num(_code[i], Rect2(r.position.x, r.position.y + 14, 102, 96), 78)
	var ok := _code.length() == 5
	var j := Rect2(606, 400, 550, 104)
	_card(j, Color("34d454") if ok else Color("4a5a9a"), Color("17a53a") if ok else Color("3a4882"), Color("d8ffb0") if ok else Color("8a9ad8"), 42, 5)
	txt(Loc.t("انضم"), j, 50, Color.WHITE, Color("06451a") if ok else NAVY, 8)
	if ok:
		hit(j, _join_code)
	var c := _paste
	if c != "" and not ok:
		var pr := Rect2(606, 528, 550, 84)
		box(pr, Color("1d58d8"), Color("aee0ff"), 36, 3)
		txt(Loc.t("لصق الرمز %s") % c, pr, 36, Color.WHITE, NAVY, 6)
		hit(pr, func():
			_code = c
			_draw_view())
	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "×", "0", "‹"]
	for i in range(12):
		var r := Rect2(1190 + (i % 3) * 194, 154 + (i / 3) * 126, 182, 114)
		var act: bool = keys[i] in ["×", "‹"]
		_card(r, Color("ff7a5a") if act else Color("3a86ff"), Color("d8432a") if act else Color("1d58d8"), Color("ffd0c0") if act else Color("aee0ff"), 30, 4)
		num(keys[i], Rect2(r.position.x, r.position.y + 10, 182, 90), 62)
		hit(r, func():
			Snd.sfx("click", -4.0)
			if keys[i] == "×":
				_code = ""
			elif keys[i] == "‹":
				_code = _code.left(-1)
			elif _code.length() < 5:
				_code += keys[i]
			_draw_view())
	_side_character()
	live_hero(Vector2(284, 590), 460)
	_status(Loc.t("خمسة أرقام تظهر في غرفة صديقك"), true)


func _join_code() -> void:
	Snd.sfx("click")
	_joining = true
	if Net.join_web(_code):
		_go("wait")
	else:
		_toast(Loc.t(Net.WEB_FAIL), 2.6)


func _share_code() -> void:
	if not Share.text(Loc.t("العب معي في Crazy Rush! اضغط للدخول: %s\nأو اكتب رمز الغرفة: %s") % [Share.LINK % Net.code, Net.code]):
		_toast(Loc.t("نُسخ الرمز: ألصقه في رسالة لصديقك"), 2.4)


# ------------------------------------------------------------------ البحث
func _draw_find() -> void:
	var list: Array = Net.rooms.values()
	list.sort_custom(func(a, b): return a.ip < b.ip)
	if list.is_empty():
		_icon("res://assets/ui/room/join.webp", Rect2(1085, 176, 196, 196))
		_dots = txt(Loc.t("أبحث عن غرف قريبة") + " ...", Rect2(700, 384, 966, 70), 44, Color.WHITE, NAVY, 7)
		if _find_t >= 7.0:
			box(Rect2(640, 470, 1086, 124), Color("123ab8"), Color("ffd23a"), 26, 3)
			txt(Loc.t("لم تظهر الغرفة؟ تأكدوا أنكم على الشبكة نفسها"), Rect2(660, 474, 1046, 58), 32, Color("ffe45a"), NAVY, 5)
			txt(Loc.t("وأوقف بيانات الهاتف في هاتفك، أو جرّبوا نقطة اتصال أحدكم"), Rect2(660, 528, 1046, 58), 30, Color.WHITE, NAVY, 5)
			txt(Loc.t("كتابة عنوان الغرفة"), Rect2(960, 604, 446, 46), 26, Color("9fd0ff"), NAVY, 4)
			hit(Rect2(960, 600, 446, 54), _type_address)
	for i in range(mini(list.size(), 4)):
		var g: Dictionary = list[i]
		var y := 154.0 + i * 126.0
		var r := Rect2(600, y, 1167, 116)
		var old: bool = int(g.v) != Net.PROTO
		var full: bool = int(g.n) >= int(g.get("m", 4))
		var ok: bool = not (old or full or bool(g.busy))
		_card(r, Color("2f7af4") if ok else Color("33457e"), Color("1c55cf") if ok else Color("26345f"), Color("aee0ff") if ok else Color("6f80b8"), 32, 4)
		var f := TextureRect.new()
		f.texture = Characters.face(g.char, 0)
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		f.position = Vector2(1650, y + 8)
		f.size = Vector2(100, 100)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_host.add_child(f)
		txt(Loc.t("غرفة %s") % g.name, Rect2(1210, y + 8, 430, 58), 40, Color.WHITE, NAVY, 7, false, HORIZONTAL_ALIGNMENT_RIGHT)
		txt(Loc.t(TrackSelect.TRACKS[TrackSelect._index_of(g.track)].name), Rect2(1210, y + 62, 430, 44), 28, Color("ffe45a"), NAVY, 5, false, HORIZONTAL_ALIGNMENT_RIGHT)
		num("%d / %d" % [g.n, int(g.get("m", 4))], Rect2(1000, y + 28, 170, 60), 42)
		var why := "حدّث اللعبة" if old else "ممتلئة" if full else "في سباق" if g.busy else "انضم"
		box(Rect2(624, y + 20, 320, 76), GREEN if ok else Color("4a5688"), Color("c8ffb0") if ok else Color("8a96c8"), 36, 4)
		txt(Loc.t(why), Rect2(624, y + 20, 320, 76), 40 if ok else 32, Color.WHITE, Color("06451a") if ok else NAVY, 7)
		if ok:
			hit(r, func(): _join(g.ip))
	_side_character()
	_status(Loc.t("المس غرفة صديقك لتنضم إليه") if not list.is_empty() else Loc.t("اطلب من صديقك أن ينشئ غرفة") if _net_ok else Loc.t("لست على شبكة: افتح الواي فاي أو نقطة الاتصال أولًا"), _net_ok)


func _join(ip: String) -> void:
	Net.search(false)
	if Net.join(ip):
		Snd.sfx("click")
		_toast(Loc.t("جارٍ الدخول..."), 1.2)
	else:
		_go("find")


func _type_address() -> void:
	var d := Control.new()
	d.size = Vector2(W, H)
	_root.add_child(d)
	_host = d
	box(Rect2(-600, -200, W + 1200, H + 400), Color(0.02, 0.03, 0.16, 0.78)).mouse_filter = Control.MOUSE_FILTER_STOP
	box(Rect2(W * 0.5 - 360, 14, 720, 300), Color("14246e"), Color("ffc21a"), 36, 6)
	txt(Loc.t("العنوان المكتوب في غرفة صديقك"), Rect2(W * 0.5 - 340, 22, 680, 70), 36, Color("ffe45a"), NAVY, 6)
	var le := LineEdit.new()
	var n := Net.nets()
	le.text = str(n[0].ip).get_basename() + "." if not n.is_empty() else "192.168."
	le.max_length = 15
	le.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	le.alignment = HORIZONTAL_ALIGNMENT_CENTER
	le.position = Vector2(W * 0.5 - 270, 98)
	le.size = Vector2(540, 80)
	le.add_theme_font_size_override("font_size", 44)
	d.add_child(le)
	for q in [["انضم", GREEN, -270.0, func():
			if le.text.strip_edges().is_valid_ip_address():
				d.queue_free()
				_join(le.text.strip_edges())], ["إلغاء", Color("c8323a"), 20.0, func(): d.queue_free()]]:
		var r := Rect2(W * 0.5 + q[2], 200, 250, 84)
		box(r, q[1], Color.WHITE, 38, 4)
		txt(Loc.t(q[0]), r, 38, Color.WHITE, NAVY, 6)
		hit(r, q[3])
	_host = _root
	le.grab_focus()
	le.caret_column = le.text.length()


# ------------------------------------------------------------------ غرفة الانتظار
func col_w() -> float:
	return (1186.0 - 6.0 * (Net.seats() - 1)) / Net.seats()


const HV := Rect2(585, 146, 1196, 268)


func _draw_room() -> void:
	var ids: Array = Net.players.keys()
	ids.sort()
	var mine := Net.my_id()
	var key := ""
	for q in ids:
		key += "%s%d%d;" % [Net.players[q].char, Net.players[q].costume, Net.players[q].emote]
	var COL_W := col_w()
	key += str(Net.seats())
	for i in range(Net.seats()):
		var r := Rect2(592 + i * (COL_W + 6), 150, COL_W, 326)
		var on := i < ids.size()
		var me: bool = on and ids[i] == mine
		var bot: bool = not on and bool(Net.opts.bots)
		_card(r, Color("2c62e0") if on else Color("1b3f9e"), Color("16389e") if on else Color("132c78"), Color("ffd23a") if me else Color("7cc4ff") if on else Color("3a5cb8"), 28, 5 if me else 3)
		if not on:
			var ic := _icon("res://assets/ui/room/%s.webp" % ("bot" if bot else "join"), Rect2(r.position.x + COL_W * 0.5 - 60, 212, 120, 120))
			ic.modulate = Color(1, 1, 1, 0.85 if bot else 0.4)
			txt(Loc.t("الحاسوب") if bot else Loc.t("مكان فارغ"), Rect2(r.position.x + 10, 412, COL_W - 20, 54), 30 if COL_W > 250.0 else 26, Color("c8d6ff"), NAVY, 5)
	# مجسمات اللاعبين: لا تُبنى من جديد إلا إن تغيّر أحدهم
	if _heroes == null or key != _hero_key:
		_hero_key = key
		if _heroes:
			_heroes.queue_free()
		_heroes = HeroView.new()
		_root.add_child(_heroes)
		_heroes.setup(HV, 2.25)
		for i in range(ids.size()):
			var p: Dictionary = Net.players[ids[i]]
			var f := _heroes.add_hero(p.char, int(p.costume), (592 + i * (COL_W + 6) + COL_W * 0.5 - HV.get_center().x) / (HV.size.y / 2.25), 0.0, 1.0, 0.30)
			f.emote_id = int(p.emote)
			var tm := Timer.new()
			tm.wait_time = 5.0 + i * 1.3
			tm.autostart = true
			f.add_child(tm)
			tm.timeout.connect(f.start_emote)
	_root.move_child(_heroes, _over.get_index() - (1 if _heroes.get_index() < _over.get_index() else 0))
	_host = _over
	for i in range(ids.size()):
		var p: Dictionary = Net.players[ids[i]]
		var x := 592.0 + i * (COL_W + 6)
		box(Rect2(x + 12, 414, COL_W - 24, 54), Color("0b1f6e"), Color("ffd23a") if ids[i] == mine else Color("7cc4ff"), 24, 3)
		txt(p.name, Rect2(x + (52 if COL_W > 250.0 else 34), 414, COL_W - (104 if COL_W > 250.0 else 46), 52), 32 if COL_W > 250.0 else 25, Color.WHITE, NAVY, 6)
		if ids[i] == 1:
			_icon("res://assets/ui/room/crown.webp", Rect2(x + 8, 408, 56, 60))
		if p.at != "room":
			box(Rect2(x + 22, 160, COL_W - 44, 44), Color(0.05, 0.08, 0.3, 0.9), Color("ffd23a"), 20, 2)
			txt(Loc.t("يختار شخصيته" if p.at == "pick" else "يشاهد النتيجة"), Rect2(x + 26, 160, COL_W - 52, 42), 24 if COL_W > 250.0 else 18, Color("ffe45a"), NAVY, 4)
	_draw_options()
	_side_character()
	live_hero(Vector2(284, 590), 250 if web and Net.hosting else 460, 0.42, Net.me.get("char", ""))
	if web and Net.hosting:
		_draw_my_code()
	# زر البدء
	var r2 := Rect2(BAR.position.x + 12, BAR.position.y + 9, BAR.size.x - 24, BAR.size.y - 18)
	if Net.hosting:
		var ok := Net.can_start()
		_card(r2, Color("34d454") if ok else Color("4a5a9a"), Color("17a53a") if ok else Color("3a4882"), Color("d8ffb0") if ok else Color("8a9ad8"), 42, 5)
		var away := Net.away()
		txt(Loc.t("ابدأ السباق") if ok else Loc.t("بانتظار %s") % away[0] if not away.is_empty() else Loc.t("بانتظار صديق ينضم..."), r2, 50 if ok else 38, Color.WHITE, Color("06451a") if ok else NAVY, 9)
		if ok:
			hit(r2, func():
				Snd.sfx("go", -4.0)
				Net.start())
	else:
		_card(r2, Color("2f6af0"), Color("1c4fc8"), Color("aee0ff"), 42, 4)
		txt(Loc.t("بانتظار %s ليبدأ السباق...") % Net.players.get(1, {"name": ""}).name, r2, 40, Color.WHITE, NAVY, 8)


## رمز الغرفة كبيرًا فوق فوكسي مع زر الإرسال.
func _draw_my_code() -> void:
	var r := Rect2(65, 132, 471, 196)
	box(r, Color("0d2f9c"), Color("ffd23a"), 36, 5)
	txt(Loc.t("رمز الغرفة"), Rect2(80, 138, 441, 46), 30, Color("ffe45a"), NAVY, 5)
	num(" ".join(Net.code.split("")), Rect2(80, 176, 441, 76), 66)
	var b := Rect2(95, 254, 411, 62)
	box(b, GREEN, Color("c8ffb0"), 30, 3)
	txt(Loc.t("أرسله إلى أصدقائك"), b, 32, Color.WHITE, Color("06451a"), 6)
	hit(b, _share_code)


func _draw_options() -> void:
	var host: bool = Net.hosting
	var ti := TrackSelect._index_of(Net.opts.track)
	var tr: Dictionary = TrackSelect.TRACKS[ti]
	# الحلبة
	var r := Rect2(592, 484, 560, 172)
	box(r, Color("0b2478"), Color("5aa0ff"), 28, 3)
	var im := TextureRect.new()
	im.texture = load("res://assets/%s/loading.webp" % {"waterfalls": "valley"}.get(tr.id, tr.id))
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	im.position = Vector2(662, 492)
	im.size = Vector2(420, 156)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_host.add_child(im)
	box(Rect2(662, 594, 420, 54), Color(0.02, 0.05, 0.25, 0.78))
	txt(Loc.t(tr.name), Rect2(672, 592, 400, 54), 38, Color.WHITE, NAVY, 7)
	if host:
		for q in [[Rect2(598, 520, 60, 100), "‹", -1], [Rect2(1086, 520, 60, 100), "›", 1]]:
			box(q[0], Color("ffb81a"), Color.WHITE, 22, 3)
			var a := UiKit.label(q[1], 58, Color("5a2300"), 0)
			a.position = q[0].position - Vector2(0, 8)
			a.size = q[0].size
			_host.add_child(a)
			hit(q[0].grow(8), func():
				Snd.sfx("click", -4.0)
				Net.set_opt("track", TrackSelect.TRACKS[posmod(ti + q[2], TrackSelect.TRACKS.size())].id))
	# عدد اللفات فوق صورة الحلبة
	var per := VolcTrack.LAPS if int(tr.layout) == 6 else 1
	box(Rect2(662, 492, 420, 48), Color(0.02, 0.05, 0.25, 0.80), Color(0, 0, 0, 0), 14, 0)
	txt(Loc.t("اللفات"), Rect2(950, 491, 124, 48), 27, Color.WHITE, NAVY, 5)
	var el: bool = Net.opts.get("elim", false)
	for k in range(3):
		var lb := Rect2(894 - k * 58, 496, 54, 40)
		var lon: bool = int(Net.opts.get("laps", 1)) == k + 1 and not el
		box(lb, Color("2a9ad8") if lon else Color("16308c"), Color.WHITE if lon else Color("3a5cb8"), 18, 3 if lon else 1)
		num(str((k + 1) * per), lb, 26).modulate = Color.WHITE if lon else Color("a8b8ec")
		if host:
			hit(lb.grow(2), func():
				Snd.sfx("click", -4.0)
				Net.opts["elim"] = false
				Settings.elim = false
				Net.set_opt("laps", k + 1))
	var eb := Rect2(666, 496, 108, 40)
	box(eb, Color("d8283c") if el else Color("16308c"), Color.WHITE if el else Color("ff7a8a"), 18, 3 if el else 1)
	txt(Loc.t("إقصاء"), eb, 24, Color.WHITE if el else Color("ffc0c8"), Color("3a0010"), 5)
	if host:
		hit(eb.grow(3), func():
			Snd.sfx("click", -4.0)
			Settings.elim = not el
			Net.set_opt("elim", not el)
			if not el:
				_toast(Loc.t("عند كل بوابة يخرج الأخير، والباقي الوحيد يفوز!"), 2.6))
	# المستوى والسرعة وعدد اللاعبين ومنافسو الحاسوب
	var rows := [["المنافسون", "level", TrackSelect.LEVELS, TrackSelect.LEVEL_COL], ["السرعة", "pace", ["هادئة", "متوسطة", "سريعة"], [Color("2a9ad8"), Color("2a9ad8"), Color("2a9ad8")]]]
	for i in range(2):
		var y := 482.0 + i * 44.0
		box(Rect2(1162, y, 612, 41), Color("0b2478"), Color("5aa0ff"), 20, 2)
		txt(Loc.t(rows[i][0]), Rect2(1612, y - 1, 156, 40), 26, Color.WHITE, NAVY, 5)
		for k in range(3):
			var b := Rect2(1462 - k * 146, y + 4, 140, 33)
			var on: bool = int(Net.opts[rows[i][1]]) == k
			box(b, rows[i][3][k] if on else Color("16308c"), Color.WHITE if on else Color("3a5cb8"), 16, 3 if on else 1)
			txt(Loc.t(rows[i][2][k]), b, 23, Color.WHITE if on else Color("a8b8ec"), NAVY, 5)
			if host:
				var kk: String = rows[i][1]
				hit(b.grow(3), func():
					Snd.sfx("click", -4.0)
					Net.set_opt(kk, k))
	var y2 := 570.0
	box(Rect2(1162, y2, 612, 41), Color("0b2478"), Color("5aa0ff"), 20, 2)
	txt(Loc.t("عدد المتسابقين"), Rect2(1470, y2 - 1, 298, 40), 26, Color.WHITE, NAVY, 5)
	for k in range(2):
		var nn := 4 + 2 * k
		var b := Rect2(1316 - k * 146, y2 + 4, 140, 33)
		var on: bool = Net.seats() == nn
		box(b, Color("8a4ae0") if on else Color("16308c"), Color.WHITE if on else Color("3a5cb8"), 16, 3 if on else 1)
		num(str(nn), b, 24).modulate = Color.WHITE if on else Color("a8b8ec")
		if host and not on:
			hit(b.grow(3), func():
				if nn < Net.players.size():
					_toast(Loc.t("في الغرفة أكثر من 4 لاعبين"), 2.0)
					return
				Snd.sfx("click", -4.0)
				Settings.room_max = nn
				Settings.save_settings()
				Net.set_opt("max", nn)
				if nn == 6 and Net.players.values().any(func(p): return p.get("slow", false)):
					_toast(Loc.t("في الغرفة هاتف ضعيف: سباق من 4 أسرع له"), 2.8))
	var y3 := 614.0
	box(Rect2(1162, y3, 612, 41), Color("0b2478"), Color("5aa0ff"), 20, 2)
	txt(Loc.t("املأ الأماكن الفارغة بالحاسوب"), Rect2(1300, y3 - 1, 462, 40), 25, Color.WHITE, NAVY, 5)
	var bots: bool = Net.opts.bots
	box(Rect2(1176, y3 + 3, 88, 35), Color("22b04a") if bots else Color("44558e"), Color.WHITE, 17, 2)
	box(Rect2(1232 if bots else 1180, y3 + 6, 28, 28), Color.WHITE, Color("c8d6ff"), 14, 1)
	if host:
		hit(Rect2(1162, y3, 612, 41), func():
			Snd.sfx("click", -4.0)
			Net.set_opt("bots", not bots))
		var n := Net.nets()
		if web:
			pass
		elif n.is_empty():
			txt(Loc.t("لست على شبكة الآن، فلن يرى أصدقاؤك غرفتك"), Rect2(1080, 810, 720, 32), 22, Color("ffd0a0"), Color("4a1400"), 5)
		else:
			txt(Loc.t("عنوان الغرفة: %s") % n[0].ip, Rect2(1180, 812, 620, 30), 19, Color("dfe8ff"), NAVY, 4)


# ------------------------------------------------------------------ اختيار الشخصية
func _open_pick() -> void:
	if _pick:
		return
	_pick = Control.new()
	_pick.size = Vector2(W, H)
	_root.add_child(_pick)
	_fill_pick()
	if Net.on():
		Net.update_me({"at": "pick"})


func _close_pick() -> void:
	if _pick == null:
		return
	_pick.queue_free()
	_pick = null
	if Net.on():
		Net.update_me({"at": "room"})
	else:
		_draw_view()


func _fill_pick() -> void:
	for c in _pick.get_children():
		c.queue_free()
	var keep := _host
	_host = _pick
	box(Rect2(-600, -200, W + 1200, H + 400), Color(0.02, 0.03, 0.16, 0.80)).mouse_filter = Control.MOUSE_FILTER_STOP
	hit(Rect2(-600, -200, W + 1200, H + 400), _close_pick)
	box(Rect2(212, 90, 1440, 640), Color("14308e"), Color("ffc21a"), 44, 6).mouse_filter = Control.MOUSE_FILTER_STOP
	txt(Loc.t("اختر شخصيتك"), Rect2(620, 102, 620, 76), 48, Color("ffe45a"), NAVY, 8)
	var cur: String = Net.me.char if Net.on() else Settings.selected_character
	for i in range(GRID.size()):
		var id: String = GRID[i]
		var r := Rect2(244 + (i % 6) * 232.0, 190 + (i / 6) * 262.0, 216, 246)
		var by := Net.owner_of(id, Net.my_id()) if Net.on() else 0
		_card(r, Color("ffb81a") if id == cur else Color("2f6af0"), Color("e08a00") if id == cur else Color("1a46b8"), Color.WHITE if id == cur else Color("7cc4ff"), 28, 4)
		var f := TextureRect.new()
		f.texture = Characters.look(id, Rewards.worn(id))
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		f.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		f.position = r.position + Vector2(10, 8)
		f.size = Vector2(196, 184)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_host.add_child(f)
		txt(Characters.short_name(id), Rect2(r.position.x + 8, r.end.y - 54, 200, 48), 32, Color.WHITE, NAVY, 6)
		if by != 0:      # أخذها صديق
			box(r, Color(0.03, 0.05, 0.2, 0.62), Color(0, 0, 0, 0), 28, 0)
			box(Rect2(r.position.x + 12, r.position.y + 88, 192, 54), Color("0b1f6e"), Color("ffd23a"), 24, 2)
			txt(str(Net.players[by].name), Rect2(r.position.x + 16, r.position.y + 88, 184, 52), 28, Color("ffe45a"), NAVY, 5)
		else:
			hit(r, func(): _choose(id))
			if not Legends.open(id):
				UiKit.lock(_host, Rect2(r.position.x + 10, r.position.y + 10, 52, 56))
	_host = keep


func _choose(id: String) -> void:
	if not Legends.open(id):
		LegendPanel.open_for(self, id).changed.connect(func(): _choose(id))
		return
	Snd.sfx("card", -4.0)
	Settings.selected_character = id
	Settings.save_settings()
	if Net.on():
		Net.update_me({"char": id, "costume": Rewards.worn(id)})
	_close_pick()
