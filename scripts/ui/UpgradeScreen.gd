class_name UpgradeScreen
extends ScreenBase
## الترقية: قدرات الشخصيات (تُشحن أسرع) والأدوات (أثر أطول)، خمسة مستويات بعملات اللعبة.

const NAVY := Color("0a1a5a")
const CHARS := ["fox", "bombo", "ziko", "robo", "lulu", "dino", "bibo", "batboot", "kung", "sosu", "zain", "arthur"]

var tab := 0                     # 0 القدرات، 1 الأدوات
var sel := "fox"
var _body: Control


func _init() -> void:
	bg_path = "res://assets/ui/c_tour.webp"


func _build() -> void:
	topbar(Rect2(1327, 16, 62, 52), Rect2(1599, 16, 62, 52), Rect2(1700, 0, 126, 96))
	txt(Loc.t("الترقية"), Rect2(712, 14, 316, 76), 46, Color.WHITE, Color("3a0a60"), 7)
	box(Rect2(561, 132, 1236, 552), Color("10267e"), Color("4fa8ff"), 34, 6)
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_body)
	if sel in Upgrades.ITEMS:
		tab = 1
	_show_hero()
	_draw()


func _show_hero() -> void:
	live_hero(Vector2(300, 640), 400, 0.42, sel if tab == 0 else Settings.selected_character)
	_root.move_child(hero, _body.get_index())


func _pic(tex: Texture2D, r: Rect2) -> void:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.add_child(t)


func _pips(x: float, y: float, w: float, lv: int) -> void:
	var s := (w - 16.0) / 5.0
	for k in range(5):
		box(Rect2(x + k * (s + 4.0), y, s, 14), Color("ffd23a") if k < lv else Color("0a1650"), Color("fff3a0") if k < lv else Color("4a5fb0"), 7, 2)


func _name(k: String) -> String:
	return Loc.t(ItemLogic.NAMES[k]) if tab == 1 else Characters.ability(k)[0]


func _draw() -> void:
	for c in _body.get_children():
		c.queue_free()
	_host = _body
	for i in range(2):
		var r := Rect2(1190 - i * 600, 146, 588, 66)
		var on := i == tab
		box(r, Color("f8b81a") if on else Color("141d5c"), Color("ffe48a") if on else Color("5a68b8"), 30, 4)
		txt(Loc.t(["قدرات الشخصيات", "أدوات السباق"][i]), r, 34, Color.WHITE if on else Color("c9d2ff"), Color("5a2d00") if on else Color("0a1040"), 6)
		hit(r, func():
			if tab != i:
				tab = i
				sel = Settings.selected_character if i == 0 else "bubble"
				_show_hero()
				_draw())
	var ids: Array = CHARS if tab == 0 else Upgrades.ITEMS
	var cols := 4 if tab == 0 else 5
	var w := (1206.0 - (cols - 1) * 10.0) / cols
	for i in range(ids.size()):
		var k: String = ids[i]
		var r := Rect2(1782.0 - (i % cols + 1) * w - (i % cols) * 10.0, 224 + (i / cols) * 152, w, 143)
		var on := k == sel
		var open := tab == 1 or Legends.open(k)
		box(r, Color("2a62e0") if on else Color("1a3aa0"), Color("ffd54a") if on else Color("5a86f0"), 26, 5 if on else 3)
		if tab == 0:
			_pic(Characters.face(k, Rewards.worn(k)), Rect2(r.end.x - 98, r.position.y + 8, 88, 88))
			_pic(load("res://assets/characters/%s_ability.png" % k), Rect2(r.end.x - 164, r.position.y + 20, 62, 62))
			txt(_name(k), Rect2(r.position.x + 8, r.position.y + 12, r.size.x - 178, 80), 25, Color.WHITE, NAVY, 5, true)
		else:
			_pic(load("res://assets/ui/items/%s.webp" % k), Rect2(r.end.x - 98, r.position.y + 8, 88, 88))
			txt(_name(k), Rect2(r.position.x + 8, r.position.y + 12, r.size.x - 110, 80), 25, Color.WHITE, NAVY, 5, true)
		_pips(r.position.x + 16, r.position.y + 112, r.size.x - 32, Upgrades.level(k))
		if open and Upgrades.can(k):      # عملاتك تكفي: سهم أخضر
			var a := Polygon2D.new()
			var o := r.position + Vector2(24, 24)
			a.polygon = PackedVector2Array([o + Vector2(0, -15), o + Vector2(15, 3), o + Vector2(6, 3), o + Vector2(6, 15), o + Vector2(-6, 15), o + Vector2(-6, 3), o + Vector2(-15, 3)])
			a.color = Color("5dff5a")
			_host.add_child(a)
		if not open:
			UiKit.lock(_host, Rect2(r.position.x + 10, r.position.y + 6, 36, 40))
		hit(r, func():
			if sel != k:
				sel = k
				if tab == 0:
					_show_hero()
				_draw())
	_detail()
	_host = _root


## الشريط السفلي: الأثر الآن وبعد الترقية، والسعر.
func _detail() -> void:
	box(Rect2(561, 696, 1236, 124), Color("4a1a9a"), Color("ffd54a"), 44, 5)
	var lv := Upgrades.level(sel)
	var c := Upgrades.cost(sel)
	var now := roundi(Upgrades.gain(sel) * 100.0)
	var what := Loc.t("شحن القدرة أسرع") if tab == 0 else Loc.t({"bubble": "الفقاعة تدوم أطول", "chili": "الاندفاع يدوم أطول"}.get(sel, "أثرها على من تصيبه يدوم أطول"))
	txt("%s · %s" % [_name(sel), Loc.t("المستوى %d") % lv], Rect2(1010, 702, 770, 58), 34, Color.WHITE, Color("2a0a60"), 6)
	txt("%s: \u2066+%d%%%s\u2069" % [what, now, " → +%d%%" % roundi(Upgrades.GAIN[lv] * 100.0) if c > 0 else ""], Rect2(1010, 756, 770, 52), 30, Color("9dffb0"), Color("0a3a20"), 6)
	var r := Rect2(584, 712, 410, 92)
	if tab == 0 and not Legends.open(sel):
		box(r, Color("7a3ae0"), Color("ffd54a"), 44, 4)
		txt(Loc.t("افتح الشخصية"), r, 38, Color.WHITE, Color("2a0a5a"), 7)
		hit(r, func():
			var p := LegendPanel.open_for(self, sel)
			p.changed.connect(_draw)
			p.closed.connect(_draw))
	elif c == 0:
		box(r, Color("f5b81c"), Color("ffe38a"), 44, 4)
		txt(Loc.t("أعلى مستوى ★"), r, 36, Color.WHITE, Color("5a3a00"), 7)
	else:
		var ok := Upgrades.can(sel)
		box(r, Color("27c43a") if ok else Color("3a4378"), Color("b6ff8a") if ok else Color("6a74a8"), 44, 4)
		txt(Loc.t("ترقية"), Rect2(r.position.x + 206, r.position.y, 190, 92), 40, Color.WHITE if ok else Color("aab4dc"), Color("0e5a1c") if ok else Color("1b2350"), 7)
		_pic(load("res://assets/ui/rewards/coin.webp"), Rect2(r.position.x + 20, r.position.y + 20, 52, 52))
		num(UiKit.fmt_int(c), Rect2(r.position.x + 74, r.position.y + 10, 128, 72), 34)
		hit(r, _buy)
	box(Rect2(66, 700, 470, 104), Color("3a1590"), Color("c08aff"), 48, 4)
	txt(Loc.t("لا أثر للترقية في غرفة الأصدقاء ولا في الصدارة"), Rect2(90, 708, 422, 90), 25, Color("ffe84a"), Color("2a0a60"), 5, true)


func _buy() -> void:
	var miss := Upgrades.buy(sel)
	if miss > 0:
		_toast(Loc.t("تنقصك %s عملة") % UiKit.fmt_int(miss))
		return
	if miss < 0:
		return
	Snd.sfx("rankup")
	for c in _root.get_children():
		if c != _bg_rect:
			c.queue_free()
	hero = null
	_host = _root
	_build()
	if hero and hero.heroes.size() > 0:
		hero.foxy().emote_id = 1
		hero.foxy().start_emote()
