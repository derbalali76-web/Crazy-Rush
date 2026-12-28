class_name CostumeStoreScreen
extends ScreenBase
## متجر أزياء الشخصية: بطاقات مرسومة + مجسم حي بالزي المختار يدور بالإصبع. الشراء بعملات اللعب فقط، والزي المشترى يُلبس في السباق.

signal start_pressed

const ORDER := ["fox", "bombo", "ziko", "robo", "lulu", "dino", "bibo", "batboot", "kung", "sosu", "zain", "arthur"]
## cx: مراكز أعمدة البطاقات، y: مركز سطر السعر لكل صف، coin: هل الأيقونة مرسومة في الصورة
const LAYOUT := {
	"bombo": {"cx": [898, 1272, 1640], "y": [420, 672], "coin": false, "plus": [Rect2(1334, 27, 56, 48), Rect2(1614, 27, 55, 48)]},
	"ziko": {"cx": [910, 1267, 1634], "y": [411, 658], "coin": true, "plus": [Rect2(1344, 23, 66, 54), Rect2(1622, 24, 66, 52)]},
	"robo": {"cx": [904, 1270, 1640], "y": [411, 657], "coin": true, "plus": [Rect2(1342, 20, 62, 53), Rect2(1619, 20, 63, 53)]},
	"lulu": {"cx": [909, 1274, 1643], "y": [411, 659], "coin": true, "plus": [Rect2(1338, 22, 60, 52), Rect2(1619, 22, 61, 52)]},
	"dino": {"cx": [925, 1284, 1643], "y": [407, 650], "coin": true, "plus": [Rect2(1350, 22, 63, 51), Rect2(1632, 22, 63, 51)]},
	"bibo": {"cx": [913, 1276, 1650], "y": [412, 662], "coin": true, "plus": [Rect2(1339, 22, 60, 52), Rect2(1618, 24, 61, 50)]},
	"batboot": {"cx": [908, 1275, 1636], "y": [414, 665], "coin": true, "plus": [Rect2(1338, 24, 60, 51), Rect2(1620, 24, 61, 50)]},
	"kung": {"cx": [912, 1280, 1665], "y": [422, 668], "coin": true, "plus": [Rect2(1334, 23, 60, 50), Rect2(1616, 26, 60, 47)]},
	"sosu": {"cx": [946, 1314, 1682], "y": [430, 681], "coin": true, "plus": [Rect2(1362, 24, 61, 56), Rect2(1634, 24, 61, 56)]},
	"zain": {"cx": [943, 1317, 1685], "y": [408, 654], "coin": true, "plus": [Rect2(1337, 31, 55, 48), Rect2(1628, 30, 56, 49)]},
	"arthur": {"cx": [920, 1283, 1653], "y": [445, 708], "coin": false, "plus": [Rect2(1353, 29, 60, 46), Rect2(1631, 26, 60, 49)]},
}
## إطارات البطاقات المرسومة: [[x، العرض] لكل عمود، [y، الارتفاع] لكل صف]
const CARDS := {
	"bombo": [[[720, 359], [1091, 357], [1459, 361]], [[215, 242], [468, 232]]],
	"ziko": [[[747, 330], [1107, 332], [1468, 345]], [[200, 246], [457, 236]]],
	"robo": [[[732, 343], [1101, 342], [1469, 348]], [[207, 243], [461, 233]]],
	"lulu": [[[726, 354], [1095, 347], [1461, 355]], [[206, 245], [462, 235]]],
	"dino": [[[754, 337], [1115, 337], [1475, 340]], [[203, 239], [453, 229]]],
	"bibo": [[[738, 344], [1104, 341], [1465, 359]], [[199, 250], [460, 240]]],
	"batboot": [[[747, 338], [1105, 346], [1469, 355]], [[202, 251], [464, 241]]],
	"kung": [[[729, 349], [1098, 344], [1464, 357]], [[208, 248], [467, 238]]],
	"sosu": [[[745, 331], [1100, 351], [1475, 345]], [[223, 247], [481, 237]]],
	"zain": [[[719, 365], [1095, 355], [1462, 361]], [[205, 245], [461, 235]]],
	"arthur": [[[742, 351], [1102, 360], [1473, 352]], [[203, 275], [489, 248]]],
}
const BAR_DY := {"arthur": 14, "sosu": 8, "zain": 4, "bombo": 2}
const FOX_CX := [873, 1146, 1415, 1688]
const FOX_Y := [412, 648]
const FOX_NAMES := ["الأساسي", "زي القبطان", "زي الغرب", "زي السباق", "زي الشتاء", "زي الملكي", "زي المستقبلي"]
const COSTUMES := {
	"bombo": ["زي الحارس الملكي", "زي الفايكينغ", "زي الملاكم الذهبي", "زي الشتاء", "زي الساموراي", "زي رائد الفضاء"],
	"ziko": ["زي النينجا الأحمر", "زي الظل الأسود", "زي التنين", "زي الثلج", "زي الساموراي الذهبي", "زي النينجا السيبراني"],
	"robo": ["زي الروبوت الفضي", "زي الروبوت الحربي", "زي الفارس الآلي", "زي الجليد", "زي الذهبي", "زي الفضاء"],
	"lulu": ["زي الساحرة الحمراء", "زي ساحرة الغابة", "زي ساحرة النجوم", "زي ساحرة الثلج", "زي الملكة", "زي ساحرة المستقبل"],
	"dino": ["زي المستكشف", "زي الفارس", "زي الديناصور الملكي", "زي الثلج", "زي الباحث عن الكنز", "زي الفضاء"],
	"bibo": ["زي أرنب الربيع", "زي أرنب الجزرة", "زي أرنب السباق", "زي أرنب الشتاء", "زي أرنب الأميرة", "زي أرنب المستقبل"],
	"batboot": ["زي الأدميرال", "زي القرصان الأسود", "زي البحار", "زي القطب", "زي الملك البحري", "زي الغواص"],
	"kung": ["زي المعلم", "زي الجنرال", "زي التنين الأحمر", "زي الثلج", "زي الإمبراطور", "زي الباندا الأسود"],
	"sosu": ["زي العنقاء الذهبية", "زي عنقاء اللهب", "زي الأميرة النارية", "زي عنقاء الجليد", "زي الملكة", "زي عنقاء الفجر"],
	"zain": ["زي البرق الأزرق", "زي العاصفة", "زي البطل الأسود", "زي الجليد", "زي الملك", "زي الفضاء"],
	"arthur": ["زي الملك الأبيض", "زي الذئب القطبي", "زي الفارس الجليدي", "زي الشتاء الأزرق", "زي العرش الذهبي", "زي ذئب العاصفة"],
}

const SHOW := Rect2(172, 122, 530, 590)

var char_id := "fox"
var _sel := 0
var tab := 0                # 0 الأزياء، 1 الآثار، 2 التعابير
var _pickx := 0             # الأثر أو التعبير المعروض
var _asked := false          # أول ضغطة شراء تطلب التأكيد
var _view: HeroView
var _dyn: Control


static func has_store(id: String) -> bool:
	return id in ORDER


static func costume_name(id: String, k: int) -> String:
	if k <= 0:
		return Loc.t("الزي الأساسي")
	return Loc.t(FOX_NAMES[k] if id == "fox" else COSTUMES[id][k - 1])


func _ready() -> void:
	bg_path = "res://assets/ui/cs_%s.webp" % char_id
	_sel = Rewards.worn(char_id)
	super._ready()


func _switch(id: String) -> void:
	char_id = id
	_sel = Rewards.worn(id)
	_asked = false
	bg_path = "res://assets/ui/cs_%s.webp" % id
	_tex = load(bg_path)
	_bg_img = _tex.get_image()
	_bg_rect.texture = _tex
	_reset()


func _reset() -> void:
	for c in _root.get_children():
		if c != _bg_rect:
			c.queue_free()
	_host = _root
	_build()


func _step(d: int) -> void:
	Snd.sfx("beep", -8.0)
	_switch(ORDER[posmod(ORDER.find(char_id) + d, ORDER.size())])


## مستطيل بطاقة الزي k ومركز سطر سعرها
func _card(k: int) -> Rect2:
	if char_id == "fox":
		return Rect2(float(FOX_CX[k % 4]) - 124, float(FOX_Y[k / 4]) - 190, 248, 236)
	var c: Array = CARDS[char_id][0][(k - 1) % 3]
	var q: Array = CARDS[char_id][1][(k - 1) / 3]
	return Rect2(c[0], q[0], c[1], q[1])


func _price_at(k: int) -> Vector2:
	if char_id == "fox":
		return Vector2(FOX_CX[k % 4], FOX_Y[k / 4])
	var L: Dictionary = LAYOUT[char_id]
	return Vector2(L["cx"][(k - 1) % 3], L["y"][(k - 1) / 3])


func _build() -> void:
	var fox := char_id == "fox"
	var plus: Array = [Rect2(1327, 29, 54, 44), Rect2(1617, 30, 55, 43)] if fox else LAYOUT[char_id]["plus"]
	topbar(plus[0], plus[1], Rect2(1700, 0, 130, 100))
	txt(Loc.t("المتجر"), Rect2(800, 22, 250, 66), 46, Color.WHITE, Color("3a0a70"), 7)
	# التبويبات: الأزياء والمكافآت تعملان
	txt(Loc.t("الأزياء"), Rect2(1675, 122, 155, 62), 34, Color.WHITE, Color("6a3a00"), 6)
	txt(Loc.t("المكافآت"), Rect2(800, 120, 185, 62), 32, Color.WHITE, Color("3a0a70"), 6)
	hit(Rect2(695, 116, 295, 76), _open_rewards)
	txt(Loc.t("التعابير"), Rect2(1385, 122, 165, 62), 32, Color.WHITE, Color("3a0a70"), 6)
	txt(Loc.t("الآثار"), Rect2(1100, 122, 170, 62), 32, Color.WHITE, Color("0a1a5a"), 6)
	for q in [[0, Rect2(1562, 114, 284, 80)], [1, Rect2(1000, 114, 282, 80)], [2, Rect2(1290, 114, 264, 80)]]:
		var tb: int = q[0]
		if tb == tab and tab != 0:
			box((q[1] as Rect2).grow(3), Color(1, 0.85, 0.2, 0.30), Color("ffe45a"), 42, 7)
			txt(Loc.t("الآثار" if tb == 1 else "التعابير"), Rect2(1100, 122, 170, 62) if tb == 1 else Rect2(1385, 122, 165, 62), 34, Color.WHITE, Color("6a3a00"), 7)
		elif tb == 0 and tab != 0:
			box((q[1] as Rect2), Color("1d5ae0"), Color("8ac4ff"), 40, 4)
			txt(Loc.t("الأزياء"), Rect2(1600, 122, 210, 62), 34, Color.WHITE, Color("0a1a5a"), 6)
		hit(q[1], func(): _go_tab(tb))
	_showcase()
	_side()
	if tab > 0:
		_build_extras()
		return
	# البطاقات
	for k in range(0 if fox else 1, 7):
		var r := _card(k)
		var p := _price_at(k)
		# لوحة الاسم: كان نصفه فوق الصورة فلا يُقرأ
		box(Rect2(r.position.x + 7, p.y - 57, r.size.x - 14, 38), Color(0.03, 0.10, 0.36, 0.86) if k > 0 else Color(0.02, 0.24, 0.30, 0.88), Color(0, 0, 0, 0), 4, 0)
		txt(costume_name(char_id, k) if k > 0 else Loc.t(FOX_NAMES[0]), Rect2(r.position.x + 12, p.y - 55, r.size.x - 24, 36), 25 if fox else 28, Color.WHITE, Color("0a3a3a") if k == 0 else Color("0a1a5a"), 5)
		var kk := k
		hit(r, func(): _pick(kk))
	if fox:
		box(Rect2(1571, 616, 234, 60), Color("0d1c66"), Color(0, 0, 0, 0), 24, 0)
		txt(Loc.t("قريبًا"), Rect2(1565, 618, 250, 50), 32)
	# معاينة: الشخصية تؤدي حركتها الخاصة بالزي
	txt(Loc.t("معاينة"), Rect2(870, 742 + float(BAR_DY.get(char_id, 0)), 180, 66), 36, Color.WHITE, Color("3a0a70"), 7)
	hit(Rect2(735, 725, 420, 110), func():
		if _view and _view.foxy():
			Snd.sfx("boost", -6.0)
			_view.emote(_view.foxy()))
	_dyn = Control.new()
	_dyn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dyn)
	_refresh()


## واجهة العرض: لوحة تغطي الشخصية المرسومة وفيها المجسم الحي على منصته.
func _showcase() -> void:
	var fr := box(SHOW, Color("2a3cc8"), Color("ffd54a"), 40, 5)
	fr.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("8f7bff"), Color("4a4fe0"), Color("1a2796")])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.45)
	gt.fill_to = Vector2(0.5, 1.12)
	var bg := TextureRect.new()
	bg.texture = gt
	bg.size = SHOW.size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(bg)
	var rays := Node2D.new()
	rays.position = Vector2(SHOW.size.x * 0.5, SHOW.size.y * 0.46)
	for i in range(12):
		var a0 := TAU * i / 12.0
		var pl := Polygon2D.new()
		pl.polygon = PackedVector2Array([Vector2.ZERO, Vector2(cos(a0), sin(a0)) * 620.0, Vector2(cos(a0 + 0.24), sin(a0 + 0.24)) * 620.0])
		pl.color = Color(1, 1, 1, 0.07)
		rays.add_child(pl)
	fr.add_child(rays)
	rays.create_tween().set_loops().tween_property(rays, "rotation", TAU, 40.0).from(0.0)
	_view = HeroView.new()
	_root.add_child(_view)
	_view.setup(Rect2(SHOW.position + Vector2(6, 6), SHOW.size - Vector2(12, 12)), 2.32)
	_view.stage()
	_view.drag = true
	_view.mouse_filter = Control.MOUSE_FILTER_PASS
	box(SHOW, Color(0, 0, 0, 0), Color("ffd54a"), 40, 6)
	for a in [[-1, SHOW.position.x + 14, "‹"], [1, SHOW.end.x - 88, "›"]]:
		var d: int = a[0]
		var b := box(Rect2(a[1], 486, 74, 74), Color("ffb61e"), Color.WHITE, 37, 4)
		var l := UiKit.bold_label(a[2], 58, Color.WHITE, Color("6a3a00"), 8)
		l.size = b.size
		l.position.y = -16
		b.add_child(l)
		hit(Rect2(float(a[1]) - 10, 466, 96, 114), func(): _step(d))


## القائمة الجانبية: الشخصيات كلها، تُمرَّر بالإصبع، ولمسة وجه تفتح أزياء صاحبه.
const SIDE := Rect2(12, 124, 154, 704)
const FACE := 112.0
static var _scroll := 0


func _side() -> void:
	box(SIDE, Color("0b2a94"), Color("5ab0ff"), 50, 6)
	for a in [[-1, SIDE.position.y + 8], [1, SIDE.end.y - 66]]:
		var d: int = a[0]
		var l := Line2D.new()
		var c := Vector2(SIDE.get_center().x, float(a[1]) + 30)
		l.points = PackedVector2Array([c + Vector2(-20, -9 * d), c + Vector2(0, 9 * d), c + Vector2(20, -9 * d)])
		l.width = 13.0
		l.default_color = Color("ffd23a")
		l.joint_mode = Line2D.LINE_JOINT_ROUND
		l.begin_cap_mode = Line2D.LINE_CAP_ROUND
		l.end_cap_mode = Line2D.LINE_CAP_ROUND
		_root.add_child(l)
		hit(Rect2(SIDE.position.x, a[1], SIDE.size.x, 60), func(): _step(d))
	var sc := ScrollContainer.new()
	sc.position = SIDE.position + Vector2(8, 70)
	sc.size = SIDE.size - Vector2(16, 140)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.scroll_deadzone = 12
	_root.add_child(sc)
	var page := Control.new()
	page.custom_minimum_size = Vector2(sc.size.x, ORDER.size() * FACE)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(page)
	_host = page
	for i in range(ORDER.size()):
		var id: String = ORDER[i]
		var on := id == char_id
		var r := Rect2(12 if not on else 7, i * FACE + (6 if not on else 2), 114 if not on else 124, FACE - (12 if not on else 4))
		var p := box(r, Color("ffb61e") if on else Color("2f6be8"), Color("fff0a0") if on else Color("8ac4ff"), 24, 6 if on else 3)
		var t := TextureRect.new()
		t.texture = Characters.face(id, Rewards.worn(id))
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.position = Vector2(6, 4)
		t.size = r.size - Vector2(12, 8)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(t)
		if not Legends.open(id):
			UiKit.lock(page, Rect2(r.end.x - 34, r.end.y - 36, 28, 31))
		var b := hit(Rect2(0, i * FACE, sc.size.x, FACE), func():
			if id != char_id:
				Snd.sfx("beep", -8.0)
				_switch(id))
		b.mouse_filter = Control.MOUSE_FILTER_PASS
	_host = _root
	# المختارة تبقى ظاهرة، والقائمة لا تقفز بعد كل لمسة
	var at := ORDER.find(char_id) * FACE
	_scroll = clampi(_scroll, int(at + FACE - sc.size.y), int(at))
	sc.set_deferred("scroll_vertical", _scroll)
	sc.get_v_scroll_bar().value_changed.connect(func(v: float): _scroll = int(v))


func _go_tab(n: int) -> void:
	if n == tab:
		return
	Snd.sfx("beep", -8.0)
	tab = n
	_asked = false
	_pickx = Rewards.equipped(_kind()) if n > 0 else 0
	_reset()


func _kind() -> String:
	return "trail" if tab == 1 else "emote"


## لوحة الآثار / التعابير: ثماني بطاقات فوق مكان بطاقات الأزياء، والمجسم يجربها حيًا.
func _build_extras() -> void:
	var pn := Rect2(712, 192, 1136, 534)
	box(pn, Color("1540b8"), Color("6ab8ff"), 34, 6)
	for k in range(Extras.list(_kind()).size()):
		var kk := k
		hit(_xcard(k), func(): _pick_x(kk))
	var dy := float(BAR_DY.get(char_id, 0))
	txt(Loc.t("معاينة"), Rect2(870, 742 + dy, 180, 66), 36, Color.WHITE, Color("3a0a70"), 7)
	hit(Rect2(735, 725, 420, 110), _try_x)
	_dyn = Control.new()
	_dyn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dyn)
	_refresh_x()


func _xcard(k: int) -> Rect2:
	return Rect2(728 + (3 - k % 4) * 277.0, 206 + (k / 4) * 256.0, 268, 248)      # من اليمين إلى اليسار


func _pick_x(k: int) -> void:
	if k != _pickx:
		_pickx = k
		_asked = false
		Snd.sfx("beep", -6.0)
		_refresh_x()
	elif tab == 2:
		_try_x()


func _try_x() -> void:
	var f := _view.foxy(_view.heroes.size() - 1) if _view else null
	if f == null:
		return
	if tab == 2:
		f.emote_id = _pickx
		_view.emote(f)
	else:
		_view.set_trail(f, _pickx)
	Snd.sfx("boost", -8.0)


func _refresh_x(new_model := true) -> void:
	for c in _dyn.get_children():
		c.queue_free()
	_host = _dyn
	var kind := _kind()
	var cur := Rewards.equipped(kind)
	var lst := Extras.list(kind)
	if new_model:
		_view.clear()
		var f := _view.add_hero(char_id, Rewards.worn(char_id), -0.40 if tab == 1 else 0.0, 0.20, 1.0, -1.25 if tab == 1 else 0.35)
		_view.road(tab == 1)
		f.emote_id = _pickx if tab == 2 else 0
		_view.run(f)
		if tab == 1:
			_view.set_trail(f, _pickx)
		else:
			_view.emote(f)
	for k in range(lst.size()):
		var r := _xcard(k)
		var on := k == _pickx
		box(r, Color("7a35e0") if on else Color("2458d8"), Color("ffe45a") if on else Color("7ab4ff"), 28, 8 if on else 4)
		var ic := TextureRect.new()
		if kind == "trail":
			ic.texture = Extras.icon(kind, k)
		else:
			ic.texture = _shots.get(_shot_key(k))
			_pics[k] = ic
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ic.position = r.position + (Vector2(44, 8) if kind == "trail" else Vector2(14, 12))
		ic.size = Vector2(180, 150) if kind == "trail" else Vector2(240, 146)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_host.add_child(ic)
		txt(Extras.label(kind, k), Rect2(r.position.x + 10, r.position.y + 154, r.size.x - 20, 40), 28, Color.WHITE, Color("0a1a5a"), 6)
		var pill := Rect2(r.get_center().x - 92, r.position.y + 197, 184, 42)
		if k == cur:
			box(pill, Color("ffb61e"), Color("fff0a0"), 20, 2)
			txt(Loc.t("مُفعَّل"), pill, 25, Color.WHITE, Color("6a3a00"), 5)
		elif Rewards.has_extra(kind, k):
			box(pill, Color("1f9a3a"), Color("9affa0"), 20, 2)
			txt(Loc.t("مملوك"), pill, 25, Color.WHITE, Color("0a3a14"), 5)
		else:
			box(pill, Color("0c1f6a"), Color("3a6ad8"), 20, 2)
			_coin(Vector2(pill.position.x + 36, pill.get_center().y))
			num(UiKit.fmt_int(int(lst[k].price)), Rect2(pill.position.x + 60, pill.position.y + 1, 110, 40), 28)
	var dy := float(BAR_DY.get(char_id, 0))
	txt(Characters.character_name(char_id), Rect2(245, 728 + dy, 330, 44), 30, Color.WHITE, Color("0a1a5a"), 6)
	txt(Extras.label(kind, _pickx), Rect2(245, 768 + dy, 330, 48), 32, Color("ffd54a"), Color("3a1a00"), 7)
	_buy_x(kind, cur)
	_host = _root
	if tab == 2:
		_shoot()


# ------------------------------------------------------------------ صور التعابير بالشخصية المعروضة نفسها
static var _shots := {}          # "kung/0/3" -> صورة: تُلتقط مرة واحدة
var _pics := {}
var _studio: HeroView
var _studio_key := ""
const SHOT_T := [1.2, 0.87, 1.27, 0.67, 0.57, 1.6, 0.8, 0.5]
const SHOT_YAW := [0.2, 0.1, 0.35, 0.5, 0.1, 0.15, 0.0, 1.25]


func _shot_key(k: int) -> String:
	return "%s/%d/%d" % [char_id, Rewards.worn(char_id), k]


## يقف المجسم خلف الستار في كل حركة لحظة واحدة وتُلتقط صورته لبطاقتها.
func _shoot() -> void:
	var key := _shot_key(0)
	if _studio_key == key or _shots.has(_shot_key(7)):
		return
	_studio_key = key
	if _studio:
		_studio.queue_free()
	var st := HeroView.new()
	_studio = st
	add_child(st)
	move_child(st, 0)
	st.setup(Rect2(0, 0, 640, 640), 3.2)
	st.modulate.a = 0.0
	st.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var f := st.add_hero(char_id, Rewards.worn(char_id), 0.0, 0.0, 1.0, 0.2)
	var g := f as FoxyGLB
	if g == null:
		return
	if g.face != null:
		g.face.voiced = false
	g.set_process(false)
	for k in range(Extras.EMOTES.size()):
		if not _shots.has(_shot_key(k)):
			g.emote_id = k
			g.start_emote()
			g._em_w = 1.0
			g.emote_t = SHOT_T[k]
			g.gtree.advance(0.3)
			g._apply_emote(0.001)
			st.heroes[0].rotation.y = SHOT_YAW[k]
			st.cam.position.y = 1.1
			for w in range(2):
				await get_tree().process_frame
				if not is_instance_valid(st) or _studio != st:
					return
			var im := st.vp.get_texture().get_image()
			if im == null or im.is_empty():
				break
			var ur := im.get_used_rect()      # تُقص على قدر المجسم: كل شخصية تملأ بطاقتها طويلة كانت أو قصيرة
			if ur.has_area():
				im = im.get_region(ur.grow(4).intersection(Rect2i(Vector2i.ZERO, im.get_size())))
			im.resize(maxi(int(im.get_width() * 300.0 / im.get_height()), 1), 300, Image.INTERPOLATE_LANCZOS)
			im.generate_mipmaps()
			_shots[key.trim_suffix("0") + str(k)] = ImageTexture.create_from_image(im)
		var t: TextureRect = _pics[k] if is_instance_valid(_pics.get(k)) else null
		if t:
			t.texture = _shots.get(key.trim_suffix("0") + str(k))
			t.modulate.a = 0.0
			t.create_tween().tween_property(t, "modulate:a", 1.0, 0.12)
	st.queue_free()
	_studio = null
	_studio_key = ""


func _buy_x(kind: String, cur: int) -> void:
	var bar := Rect2(1196, 730 + float(BAR_DY.get(char_id, 0)), 636, 104)
	if _pickx == cur:
		box(bar, Color("39427e"), Color("8a9ae0"), 50, 5)
		txt(Loc.t("مُفعَّل الآن ✓"), bar, 44, Color("dfe8ff"), Color("131a45"), 8)
		return
	if Rewards.has_extra(kind, _pickx):
		box(bar, Color("27c43a"), Color("c8ffa0"), 50, 6)
		txt(Loc.t("تفعيل"), bar, 46, Color.WHITE, Color("0e5a1c"), 9)
		hit(bar, func():
			Rewards.equip(kind, _pickx)
			Snd.sfx("magic", -3.0)
			_refresh_x(false))
		return
	_price_bar(int(Extras.list(kind)[_pickx].price), func(): return Rewards.buy_extra(kind, _pickx), {"t": kind, "k": _pickx, "id": char_id})


func _pick(k: int) -> void:
	if k == _sel:
		return
	_sel = k
	_asked = false
	Snd.sfx("beep", -6.0)
	_refresh()


func _refresh(new_model := true) -> void:
	for c in _dyn.get_children():
		c.queue_free()
	_host = _dyn
	var fox := char_id == "fox"
	var worn := Rewards.worn(char_id)
	# المجسم
	if new_model:
		_view.clear()
		var f := _view.add_hero(char_id, _sel, 0.0, 0.20, 1.0, 0.55)
		_view.run(f)
		var h: Node3D = f.get_parent()
		h.scale = Vector3.ONE * 0.86
		var tw := h.create_tween()
		tw.tween_property(h, "scale", Vector3.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# البطاقات: سعر أو «مملوك» أو «ترتديه»
	for k in range(0 if fox else 1, 7):
		var r := _card(k)
		var p := _price_at(k)
		var pill := Rect2(p.x - 96, p.y - 16, 192, 40) if fox else Rect2(r.get_center().x - 112, p.y - 18, 224, 42)
		if k == worn:
			box(pill, Color("ffb61e"), Color("fff0a0"), 20, 2)
			txt(Loc.t("ترتديه"), pill, 25, Color.WHITE, Color("6a3a00"), 5)
		elif Rewards.owns(char_id, k):
			box(pill, Color("1f9a3a"), Color("9affa0"), 20, 2)
			txt(Loc.t("مملوك"), pill, 25, Color.WHITE, Color("0a3a14"), 5)
		else:
			var dx := 22.0 if fox else 46.0
			if not fox and not LAYOUT[char_id]["coin"]:
				_coin(Vector2(p.x - dx, p.y))
			num(UiKit.fmt_int(Rewards.price(k)), Rect2(p.x - dx + 22, p.y - 20, 104, 40), 26 if fox else 30)
		if k == _sel:
			box(r.grow(5), Color(0, 0, 0, 0), Color("ffe45a"), 36, 9)
	# الاسم
	var dy := float(BAR_DY.get(char_id, 0))
	txt(Characters.character_name(char_id), Rect2(245, 728 + dy, 330, 44), 30, Color.WHITE, Color("0a1a5a"), 6)
	txt(costume_name(char_id, _sel), Rect2(245, 768 + dy, 330, 48), 32, Color("ffd54a"), Color("3a1a00"), 7)
	if _sel != 0 and not fox:      # العودة إلى الزي الأساسي
		var br := Rect2(SHOW.position.x + 145, SHOW.position.y + 16, 240, 52)
		box(br, Color("1f9a3a") if worn != 0 else Color("ffb61e"), Color.WHITE, 26, 3)
		txt(Loc.t("الزي الأساسي"), br, 26, Color.WHITE, Color("0a3a14") if worn != 0 else Color("6a3a00"), 5)
		hit(br.grow(8), func(): _pick(0))
	_buy_bar(worn)
	_host = _root


func _buy_bar(worn: int) -> void:
	var dy := float(BAR_DY.get(char_id, 0))
	var bar := Rect2(1196, 730 + dy, 636, 104)
	if _sel == worn:
		box(bar, Color("39427e"), Color("8a9ae0"), 50, 5)
		txt(Loc.t("ترتديه الآن ✓"), bar, 44, Color("dfe8ff"), Color("131a45"), 8)
		return
	if Rewards.owns(char_id, _sel):
		box(bar, Color("27c43a"), Color("c8ffa0"), 50, 6)
		txt(Loc.t("ارتدِ هذا الزي"), bar, 46, Color.WHITE, Color("0e5a1c"), 9)
		hit(bar, func():
			Rewards.wear(char_id, _sel)
			Snd.sfx("magic", -3.0)
			_view.emote(_view.foxy())
			_refresh(false))
		return
	_price_bar(Rewards.price(_sel), func(): return Rewards.buy(char_id, _sel), {"t": "costume", "id": char_id, "k": _sel})


## زر الشراء المشترك: السعر، ثم تأكيد، ثم نافذة «مبروك».
func _price_bar(pr: int, buy: Callable, prize: Dictionary) -> void:
	var dy := float(BAR_DY.get(char_id, 0))
	var bar := Rect2(1196, 730 + dy, 636, 104)
	var short: int = pr - int(Settings.total_coins)
	txt(Loc.t("تأكيد؟") if _asked else Loc.t("شراء"), Rect2(1355, 744 + dy, 165, 72), 42, Color.WHITE, Color("6a3a00"), 8)
	var n := num(UiKit.fmt_int(pr), Rect2(1585, 758 + dy, 170, 52), 36)
	if short > 0:
		n.modulate = Color("ff8a7a")
	hit(bar, func():
		if short > 0:
			_toast(Loc.t("تنقصك %s عملة: اربح السباقات وافتح الصناديق") % UiKit.fmt_int(short))
			Snd.sfx("beep", -4.0, 0.7)
			return
		if not _asked:
			_asked = true
			if tab > 0:
				_refresh_x(false)
			else:
				_refresh(false)
			return
		_asked = false
		if int(buy.call()) == 0:
			RewardPopup.open(self, [prize], Loc.t("مبروك!"), false).finished.connect(_reset))


func _open_rewards() -> void:
	var rs := RewardsScreen.new()
	rs.closed.connect(_reset)
	add_child(rs)


func _coin(c: Vector2) -> void:
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/rewards/coin.webp")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = c - Vector2(21, 21)
	t.size = Vector2(42, 42)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.add_child(t)
