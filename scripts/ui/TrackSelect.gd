class_name TrackSelect
extends ScreenBase
## شاشة «اختر الحلبة»: صور بلا نصوص + نصوص حقيقية. المتاحة للعب: كلها.

signal start_pressed
signal choose_character_pressed

const TRACKS := [
	{"id": "waterfalls", "name": "الشلالات", "img": "res://assets/ui/c_t_waterfalls.webp", "playable": true, "layout": 4},
	{"id": "forest", "name": "الغابة", "img": "res://assets/ui/c_t_forest.webp", "playable": true, "layout": 9},
	{"id": "desert", "name": "الصحراء", "img": "res://assets/ui/c_t_desert.webp", "playable": true, "layout": 8},
	{"id": "city", "name": "المدينة", "img": "res://assets/ui/c_t_city.webp", "playable": true, "layout": 7},
	{"id": "snow", "name": "الثلج", "img": "res://assets/ui/c_t_snow.webp", "playable": true, "layout": 5},
	{"id": "volcano", "name": "البركان", "img": "res://assets/ui/c_t_volcano.webp", "playable": true, "layout": 6},
]
## مستطيلات الزرّين + (من كشف الصور) لكل حلبة
const PLUS := [
	[Rect2(1407, 19, 54, 41), Rect2(1652, 20, 53, 40)],
	[Rect2(1421, 20, 57, 42), Rect2(1669, 20, 56, 42)],
	[Rect2(1416, 19, 61, 45), Rect2(1665, 19, 62, 45)],
	[Rect2(1411, 20, 55, 41), Rect2(1666, 21, 54, 40)],
	[Rect2(1421, 21, 59, 42), Rect2(1666, 20, 58, 42)],
	[Rect2(1411, 20, 59, 44), Rect2(1663, 20, 60, 44)],
]
## لوحة اسم الحلبة المرسومة (من حافة أيقونتها إلى نهايتها)، وزر التشغيل المرسوم [مركز، قطر]: لكل صورة قياسها
const PLATE := [Vector2(505, 795), Vector2(456, 735), Vector2(458, 758), Vector2(477, 783), Vector2(445, 782), Vector2(454, 766)]
const PLAY := [[Vector2(431, 423), 94], [Vector2(414, 424), 102], [Vector2(412, 422), 110], [Vector2(418, 423), 100], [Vector2(405, 421), 102], [Vector2(407, 423), 102]]
const LEVELS := ["سهل", "متوسط", "صعب"]
const LEVEL_COL := [Color("35c45a"), Color("f0a020"), Color("e8403a")]
const CARDS := [
	Rect2(135, 500, 270, 150), Rect2(425, 500, 240, 150), Rect2(690, 500, 245, 150),
	Rect2(950, 500, 245, 150), Rect2(1215, 500, 245, 150), Rect2(1480, 500, 260, 150),
]

var _sel := 0
var _layer: Control


func _init() -> void:
	_sel = _index_of(Settings.track)
	bg_path = TRACKS[_sel].img


static func _index_of(id: String) -> int:
	for i in range(TRACKS.size()):
		if TRACKS[i].id == id and TRACKS[i].playable:
			return i
	return 0


static func next_of(id: String) -> String:
	return TRACKS[(_index_of(id) + 1) % TRACKS.size()].id


static func layout_of(id: String) -> int:
	return TRACKS[_index_of(id)].layout


func _build() -> void:
	var hv := live_hero(Vector2(205, 484), 400, -0.9)      # يركض نحو الحلبة
	hv.run(hv.foxy())
	_select(_sel)


## مستوى المنافسين: ثلاثة أزرار أسفل الصورة الكبيرة.
func _levels() -> void:
	box(Rect2(486, 384, 770, 80), Color(0.03, 0.07, 0.30, 0.86), Color("5aa0ff"), 34, 3)
	txt(Loc.t("المنافسون"), Rect2(1040, 384, 200, 80), 34, Color.WHITE, Color("0a1a5a"), 6)
	for k in range(3):
		var r := Rect2(860 - k * 182, 392, 172, 64)
		var on := Settings.difficulty == k
		box(r, LEVEL_COL[k] if on else Color(0.10, 0.16, 0.42, 0.95), Color.WHITE if on else Color(0.5, 0.6, 0.9, 0.5), 30, 4 if on else 2)
		txt(Loc.t(LEVELS[k]), r, 32, Color.WHITE if on else Color(0.8, 0.86, 1.0), Color("0a1a5a"), 6)
		hit(r, func():
			Settings.difficulty = k
			Settings.save_settings()
			_select(_sel))


## عدد اللفات: البركان حلقة، فكل اختيار فيه ثلاث لفات حول الجبل.
func _laps() -> void:
	var per := VolcTrack.LAPS if int(TRACKS[_sel].layout) == 6 else 1
	box(Rect2(486, 298, 770, 78), Color(0.03, 0.07, 0.30, 0.86), Color("5aa0ff"), 34, 3)
	txt(Loc.t("اللفات"), Rect2(1040, 298, 200, 78), 34, Color.WHITE, Color("0a1a5a"), 6)
	for k in range(3):
		var r := Rect2(948 - k * 92, 305, 84, 64)
		var on := Settings.laps == k + 1 and not Settings.elim
		box(r, Color("2a9ad8") if on else Color(0.10, 0.16, 0.42, 0.95), Color.WHITE if on else Color(0.5, 0.6, 0.9, 0.5), 30, 4 if on else 2)
		num(str((k + 1) * per), r, 38).modulate = Color.WHITE if on else Color(0.8, 0.86, 1.0)
		hit(r, func():
			Settings.laps = k + 1
			Settings.elim = false
			Settings.save_settings()
			_select(_sel))
	# أو سباق إقصاء: عدد لفاته محسوب
	var e := Rect2(496, 305, 260, 64)
	box(e, Color("d8283c") if Settings.elim else Color(0.10, 0.16, 0.42, 0.95), Color.WHITE if Settings.elim else Color("ff7a8a"), 30, 4 if Settings.elim else 2)
	txt(Loc.t("إقصاء"), e, 34, Color.WHITE if Settings.elim else Color("ffc0c8"), Color("3a0010"), 6)
	hit(e, func():
		Settings.elim = not Settings.elim
		Settings.save_settings()
		if Settings.elim:
			_toast(Loc.t("عند كل بوابة يخرج الأخير، والباقي الوحيد يفوز!"), 2.6)
		_select(_sel))


## وقت الحلبة: أول اختيار هو وقتها الأصلي.
func _times() -> void:
	var id: String = TRACKS[_sel].id
	var o: Array = DayTime.OPTS[id]
	var cur := clampi(int(Settings.times.get(id, 0)), 0, o.size() - 1)
	box(Rect2(486, 212, 770, 78), Color(0.03, 0.07, 0.30, 0.86), Color("5aa0ff"), 34, 3)
	txt(Loc.t("الوقت"), Rect2(1040, 212, 200, 78), 34, Color.WHITE, Color("0a1a5a"), 6)
	for k in range(o.size()):
		var r := Rect2(860 - k * 182, 219, 172, 64)
		var on := cur == k
		box(r, Color("7a4ae0") if on else Color(0.10, 0.16, 0.42, 0.95), Color.WHITE if on else Color(0.5, 0.6, 0.9, 0.5), 30, 4 if on else 2)
		txt(Loc.t(DayTime.NAMES[o[k]]), r, 32, Color.WHITE if on else Color(0.8, 0.86, 1.0), Color("0a1a5a"), 6)
		hit(r, func():
			Settings.times[id] = k
			Settings.save_settings()
			_select(_sel))


## «سابق طيفك» بجانب أفضل زمن: يظهر حين يوجد سباق مسجّل.
func _ghost() -> void:
	var rec := Settings.rec_id(TRACKS[_sel].id, Settings.laps)
	if not GhostRun.has(rec):
		return
	var r := Rect2(1550, 292, 200, 58)
	box(r, Color("16a0c8") if Settings.ghost else Color(0.10, 0.16, 0.42, 0.95), Color.WHITE if Settings.ghost else Color(0.5, 0.6, 0.9, 0.5), 28, 4 if Settings.ghost else 2)
	txt(Loc.t("سابق طيفك"), r, 26, Color.WHITE if Settings.ghost else Color(0.8, 0.86, 1.0), Color("0a1a5a"), 6)
	hit(r, func():
		Settings.ghost = not Settings.ghost
		Settings.save_settings()
		_select(_sel))


## أداتا الحلبة الخاصتان: لمسة تعرض اسميهما.
func _items(layout: int) -> void:
	var r := Rect2(838, 126, 424, 80)
	box(r, Color(0.03, 0.10, 0.42, 0.88), Color("ffd54a"), 40, 4)
	var lb := txt(Loc.t("أدوات الحلبة"), Rect2(1030, 126, 218, 80), 30, Color.WHITE, Color("0a1a5a"), 6)
	var ks := ItemLogic.kit(layout)
	for q in range(2):
		box(Rect2(856 + q * 86, 128, 76, 76), Color("3f8af0"), Color("bfe4ff"), 38, 3)
		var t := TextureRect.new()
		t.texture = load("res://assets/ui/items/%s.webp" % ks[q])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.position = Vector2(861 + q * 86, 133)
		t.size = Vector2(66, 66)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_host.add_child(t)
	hit(r, func(): _toast("%s + %s" % [Loc.t(ItemLogic.NAMES[ks[0]]), Loc.t(ItemLogic.NAMES[ks[1]])]))


const VID := Rect2(370, 121, 912, 353)       # الصورة الكبيرة
var _vp: VideoStreamPlayer


## زر التشغيل: لقطات حقيقية من الحلبة مكان الصورة المرسومة. لمسة ثانية توقفها.
func _video(id: String) -> void:
	var path := "res://assets/video/%s.ogv" % id
	_vp = null
	if not ResourceLoader.exists(path) or Settings.quality == Settings.Quality.LOW:      # الهاتف الضعيف يكتفي بالصورة
		return
	var frame := box(VID, Color.BLACK, Color(0, 0, 0, 0), 30, 0)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	frame.visible = false
	var v := VideoStreamPlayer.new()
	v.stream = load(path)
	v.expand = true
	v.loop = true
	v.size = Vector2(VID.size.x, VID.size.x * 224.0 / 480.0)      # يملأ العرض ويُقص من الأعلى والأسفل
	v.position.y = (VID.size.y - v.size.y) * 0.62
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(v)
	_vp = v
	var plate := box(Rect2(378, 128, 426, 74), Color(0.03, 0.10, 0.42, 0.88), Color("5ad0ff"), 38, 4)      # اسم الحلبة فوق الفيديو
	plate.visible = false
	var nm := txt(Loc.t("لقطات من الحلبة"), Rect2(378, 128, 426, 74), 34, Color.WHITE, Color("0a1a5a"), 6)
	nm.visible = false
	var dd: float = PLAY[_sel][1]
	var dot := box(Rect2(PLAY[_sel][0] - Vector2.ONE * dd * 0.5, Vector2.ONE * dd), Color("1f6ae8"), Color("9ae0ff"), int(dd * 0.5), 6)
	var tri := Polygon2D.new()
	tri.position = Vector2.ONE * (dd - 92.0) * 0.5
	tri.color = Color("ffd23a")
	dot.add_child(tri)
	var draw := func(playing: bool):
		tri.polygon = PackedVector2Array([Vector2(30, 28), Vector2(42, 28), Vector2(42, 64), Vector2(30, 64)]) if playing else PackedVector2Array([Vector2(34, 24), Vector2(68, 46), Vector2(34, 68)])
	var tri2 := Polygon2D.new()
	tri2.color = Color("ffd23a")
	tri2.polygon = PackedVector2Array([Vector2(50, 28), Vector2(62, 28), Vector2(62, 64), Vector2(50, 64)])
	tri2.position = tri.position
	tri2.visible = false
	dot.add_child(tri2)
	draw.call(false)
	hit(Rect2(366, 376, 116, 116), func():
		var on := not frame.visible
		frame.visible = on
		plate.visible = on
		nm.visible = on
		tri2.visible = on
		draw.call(on)
		if on:
			v.play()
		else:
			v.stop())


static func _fmt(t: float) -> String:
	if t <= 0.0:
		return "--:--.--"
	var m := int(t) / 60
	return "%02d:%05.2f" % [m, t - m * 60.0]


func _select(i: int) -> void:
	_sel = i
	_tex = load(TRACKS[i].img)
	_bg_rect.texture = _tex
	if _layer:
		_layer.queue_free()
	_layer = Control.new()
	_layer.size = Vector2(W, H)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_layer)
	_host = _layer
	var playable: bool = TRACKS[i].playable
	var tname := Loc.t(TRACKS[i].name)
	txt(Loc.t("اختر الحلبة"), Rect2(700, 12, 420, 80), 56, Color.WHITE, Color("3a0a14"), 9)
	topbar(PLUS[i][0], PLUS[i][1], Rect2(1740, 0, 123, 100), Callable(), 90.0)
	# اللوحة الكبيرة واللوحة اليمنى
	txt(Loc.t("حلبة") + " " + tname, Rect2(PLATE[i].x + 6, 129, PLATE[i].y - PLATE[i].x - 24, 62), 40, Color.WHITE, Color("0a1a5a"), 7)
	txt(tname, Rect2(1440, 112, 300, 70), 42, Color.WHITE, Color("0a1a5a"), 7)
	num(_fmt(Settings.best_of(Settings.rec_id(TRACKS[i].id, Settings.laps))) if playable else "--:--.--", Rect2(1390, 298, 140, 46), 30)
	num(UiKit.fmt_int(Settings.total_coins) if playable else "--", Rect2(1385, 400, 215, 50), 32)
	_items(TRACKS[i].layout)
	_video(TRACKS[i].id)
	if playable:
		_times()
		_laps()
		_levels()
		_ghost()
	# بطاقات الحلبات
	for k in range(CARDS.size()):
		var c: Rect2 = CARDS[k]
		txt(Loc.t(TRACKS[k].name), Rect2(c.position.x + 62, 596, c.size.x - 78, 48), 30, Color.WHITE, Color("0a1a5a"), 6)
		if k != i:
			hit(c, func(): _select(k))
	hit(Rect2(25, 520, 95, 110), func(): _select(posmod(i - 1, TRACKS.size())))
	hit(Rect2(1755, 520, 95, 110), func(): _select((i + 1) % TRACKS.size()))
	# الأزرار السفلية
	txt(Loc.t("البطولات"), Rect2(180, 705, 150, 85), 34, Color.WHITE, Color("2a0a4a"), 6)
	txt(Loc.t("التحديات"), Rect2(480, 705, 165, 85), 34, Color.WHITE, Color("2a0a4a"), 6)
	hit(Rect2(45, 700, 290, 95), func(): _board("tour"))
	hit(Rect2(350, 700, 305, 95), func(): _board("chal"))
	txt(Loc.t("ابدأ السباق"), Rect2(790, 700, 390, 100), 58, Color.WHITE, Color("0b4a12"), 9)
	face_badge(Vector2(1430, 728), 104)
	txt(Loc.t("اختر الشخصية"), Rect2(1500, 705, 300, 85), 34, Color.WHITE, Color("0a2a6a"), 6)
	hit(Rect2(1330, 700, 485, 95), func(): choose_character_pressed.emit())
	if playable:
		hit(Rect2(670, 685, 645, 130), func():
			Settings.track = TRACKS[i].id
			Settings.save_settings()
			Ranking.in_cup = false
			start_pressed.emit())
	else:
		unavailable(Rect2(670, 685, 645, 130), 30, true, 0.6, 60)


func _plus(tab: int) -> void:
	UiKit.open_store(self, tab)


func _board(id: String) -> void:
	var b := BoardScreen.new()
	b.char_id = id
	b.start_pressed.connect(func(): start_pressed.emit())
	b.closed.connect(func(): _select(_sel))
	add_child(b)
