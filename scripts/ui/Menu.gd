class_name Menu
extends Control
## القائمة الرئيسية: الصورة المرجعية كخلفية فنية + عناصر Godot حقيقية فوقها.
## كل ما لم يُطوَّر بعد معتَّم بوسم «غير متاح حاليًا».

signal play_pressed
signal board_race(track: String)
signal stage_race(n: int)

## لوحة افتراضية بارتفاع 864 وعرض يتبع الهاتف: العناصر تُربط بحواف الشاشة، والخلفية صورة الحلبة المختارة.
var W := 1920.0
var H := 864.0
const NAVY := Color(0.05, 0.10, 0.29, 0.88)
const INK := Color("0a1540")
const TAG_TEXT := "غير متاح حاليًا"
const DIR := "res://assets/ui/lobby/"

var _root: Control
var _settings: Control
var _bg: TextureRect
var _dyn: Control
var _card: Control
var _focus := 0
var hx := 860.0      # وسط الشخصية
const ORDER := ["fox", "bombo", "ziko", "robo", "lulu", "dino", "bibo", "batboot", "kung", "sosu", "zain", "arthur"]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vp := get_viewport_rect().size
	set_deferred("size", vp)
	custom_minimum_size = vp
	var sc := minf(vp.y / 864.0, vp.x / 1760.0)
	W = vp.x / sc
	H = vp.y / sc
	hx = maxf(W * 0.448, 862.0)
	_root = Control.new()
	_root.size = Vector2(W, H)
	_root.scale = Vector2.ONE * sc
	add_child(_root)
	_bg = TextureRect.new()
	_bg.size = Vector2(W, H)
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bg)
	_shade(0.0, 200.0, 0.42, 0.0)
	_shade(H - 330.0, 330.0, 0.0, 0.58)
	_build()


## تدرج داكن خفيف أعلى الشاشة وأسفلها: تُقرأ النصوص فوق أي حلبة.
func _shade(y: float, h: float, a0: float, a1: float) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(INK, a0))
	g.set_color(1, Color(INK, a1))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 4
	gt.height = 64
	gt.fill_to = Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.position = Vector2(0, y)
	r.size = Vector2(W, h)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(r)


func _img(path: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	if path != "":
		t.texture = load(path) as Texture2D
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = r.position
	t.size = r.size
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(t)
	return t


## صورة زر مرسوم؛ r مساحة الزر نفسه والصورة أوسع منه بهامش الظل.
func _skin(n: String, r: Rect2) -> TextureRect:
	return _img(DIR + n + ".webp", r.grow(24.0))


## زر مربع بأيقونة واسم تحته.
func _tile(ic: String, text: String, p: Vector2, cb: Callable) -> void:
	_skin("sq", Rect2(p, Vector2(112, 112)))
	_img(ic, Rect2(p + Vector2(16, 14), Vector2(80, 72)))
	_txt(Loc.t(text), Rect2(p + Vector2(-22, 100), Vector2(156, 40)), 28, Color.WHITE, INK, 9)
	_hit(Rect2(p - Vector2(10, 8), Vector2(132, 150)), cb)


func _hit(r: Rect2, cb: Callable) -> void:
	var b := Button.new()
	b.flat = true
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	_root.add_child(b)


func _box(r: Rect2, fill: Color, edge: Color, radius := 24, bw := 2) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(p)
	return p


## تعتيم عنصر لم يُطوَّر بعد + وسم «غير متاح حاليًا» (ويمنع اللمس عليه).
func _unavailable(r: Rect2, fsize := 22, tag_dy := 0.0, show_tag := true, tag_right := false) -> void:
	var cover := _box(r, Color(0.03, 0.05, 0.2, 0.52), Color(0, 0, 0, 0), 26, 0)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	if not show_tag:
		return
	var tw := minf(r.size.x - 10.0, fsize * 7.2)
	var th := fsize * 1.6
	var tx := (r.size.x - tw - 14.0) if tag_right else (r.size.x - tw) * 0.5
	var tag := _box(Rect2(r.position + Vector2(tx, (r.size.y - th) * 0.5 + tag_dy), Vector2(tw, th)), Color(0.1, 0.12, 0.3, 0.92), Color("8a93c8"), 14, 2)
	var t := UiKit.label(Loc.t(TAG_TEXT), fsize, Color("dfe5ff"), 3)
	t.size = tag.size
	tag.add_child(t)


func _build() -> void:
	# --- بطاقة اللاعب
	_skin("ava", Rect2(36, 28, 112, 112))
	_box(Rect2(134, 41, 324, 86), NAVY, Color.TRANSPARENT, 26, 0)
	_root.move_child(_root.get_child(-1), _root.get_child_count() - 2)
	_name_l = _num(Settings.player_name, Rect2(166, 44, 250, 44), 32, INK, 5)
	var lv := _player_level()
	_box(Rect2(166, 92, 252, 24), Color("050b2a"), Color.TRANSPARENT, 12, 0)
	_box(Rect2(166, 92, maxf(24.0, 252.0 * float(lv[1]) / float(lv[2])), 24), Color("2fb8fa"), Color("8be6ff"), 12, 2)
	_img("res://assets/ui/rewards/star.webp", Rect2(410, 40, 84, 84))
	_num(str(lv[0]), Rect2(420, 60, 64, 48), 30, Color("5a3a00"), 7)
	_hit(Rect2(30, 20, 464, 128), _open_account)
	# --- العملات والجواهر والإعدادات
	var x := W - 108.0
	_skin("sq", Rect2(x, 28, 72, 72))
	_img(DIR + "gear.webp", Rect2(x + 14, 38, 44, 44))
	_hit(Rect2(x - 12, 12, 110, 108), _open_settings)
	x -= 216.0
	_gems_l = _purse("gem", x, 1, Vector2(76, 76))
	x -= 254.0
	_coins_l = _purse("coin", x, 0, Vector2(78, 78))
	# --- يسار: المهام والمغامرة، وأسفله أربعة أقسام
	_tile("res://assets/ui/rewards/ic_missions.webp", "المهام", Vector2(48, 206), _open_hub)
	_tile(DIR + "i_road.webp", "المغامرة", Vector2(48, 370), open_adventure)
	var bar := [["chest", "المتجر", func(): _open_store(0)], ["ppl", "الشخصيات", _open_select], ["hang", "الأزياء", _open_costumes], ["pod", "الترتيب", func(): open_leader("all")]]
	for i in range(4):
		_tile(DIR + "i_%s.webp" % bar[i][0], bar[i][1], Vector2(48 + 158 * i, H - 156), bar[i][2])
	_gift_button()
	# --- الشخصية وأسهم التبديل
	_dyn = Control.new()
	_dyn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dyn)
	_focus = maxi(0, ORDER.find(Settings.selected_character))
	var off := minf(306.0, W - 610.0 - hx)
	_img(DIR + "arrow.webp", Rect2(hx - 306, H - 434, 100, 110))
	_img(DIR + "arrow.webp", Rect2(hx + off - 100, H - 434, 100, 110)).flip_h = true
	_hit(Rect2(hx - 326, H - 450, 140, 142), func(): _set_focus(_focus - 1))
	_hit(Rect2(hx + off - 120, H - 450, 126, 142), func(): _set_focus(_focus + 1))
	# --- يمين: غرفة الأصدقاء، بطاقة الحلبة، العب
	var rx := W - 604.0
	_skin("friends", Rect2(rx, H - 522, 560, 112))
	var rt := Loc.rtl()
	_img(DIR + "i_foxes.webp", Rect2(rx + (366 if rt else 18), H - 514, 176, 90))
	_txt(Loc.t("غرفة الأصدقاء"), Rect2(rx + (24 if rt else 200), H - 518, 336, 92), 44, Color.WHITE, Color("3a0a70"), 9)
	_hit(Rect2(rx, H - 526, 560, 120), _open_friends)
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_card)
	_refresh_track()
	_hit(Rect2(rx, H - 390, 560, 156), _open_tracks)
	_hit(Rect2(rx, H - 220, 560, 190), _play)
	_refresh_char()


func _purse(n: String, x: float, tab: int, sz: Vector2) -> Label:
	_box(Rect2(x, 33, 190, 62), NAVY, Color.TRANSPARENT, 31, 0)
	_img("res://assets/ui/rewards/%s.webp" % n, Rect2(Vector2(x - 26, 64 - sz.y * 0.5), sz))
	var l := _num(str(Settings.gems if tab == 1 else Settings.total_coins), Rect2(x + 48, 37, 88, 54), 32, INK, 4)
	_skin("plus", Rect2(x + 137, 41, 46, 46))
	_box(Rect2(x + 149, 61, 22, 6), Color.WHITE, Color.TRANSPARENT, 3, 0)
	_box(Rect2(x + 157, 53, 6, 22), Color.WHITE, Color.TRANSPARENT, 3, 0)
	_hit(Rect2(x - 26, 16, 220, 96), func(): _open_store(tab))
	return l


## الخلفية وبطاقة الحلبة تتبعان آخر حلبة مختارة.
func _refresh_track() -> void:
	var tr: Dictionary = TrackSelect.TRACKS[TrackSelect._index_of(Settings.track)]
	var tex := load(DIR + tr.id + ".webp") as Texture2D
	_bg.texture = tex
	for c in _card.get_children():
		c.queue_free()
	var keep := _root
	_root = _card
	var rx := W - 604.0
	var y := H - 386.0
	var rt := Loc.rtl()
	_box(Rect2(rx, y, 560, 148), NAVY, Color.TRANSPARENT, 32, 0)
	var px := rx + (358.0 if rt else 12.0)
	_box(Rect2(px, y + 12, 190, 124), Color.WHITE, Color.WHITE, 22, 0)
	var clip := _box(Rect2(px + 4, y + 16, 182, 116), Color.WHITE, Color.TRANSPARENT, 18, 0)
	clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var th := TextureRect.new()
	th.texture = tex
	th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	th.size = clip.size
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(th)
	var tx := rx + (78.0 if rt else 218.0)
	_txt(Loc.t(tr.name), Rect2(tx, y + 18, 264, 58), 40, Color.WHITE, INK, 5)
	_txt(Loc.t("ضد الكمبيوتر"), Rect2(tx, y + 76, 264, 44), 28, Color("ffd94a"), INK, 4)
	_img(DIR + "down.webp", Rect2(rx + (22 if rt else 494), y + 52, 44, 44))
	_root = keep


## غرفة الأصدقاء: يختار اللاعب واي فاي أو إنترنت.
func _open_friends() -> void:
	if _settings:
		return
	var sh := _sheet(Vector2(940, 474), Loc.t("غرفة الأصدقاء"))
	var o: Control = sh[0]
	var keep := _root
	_root = sh[1]
	var items := [["wifi", "i_ph", "واي فاي", "العب مع من حولك", Color("0a4a14"), func(): open_room()], ["net", "globe", "الإنترنت", "العب مع أصدقائك", Color("0f2a86"), func(): open_room(true)]]
	for i in range(2):
		var x := 50.0 + 440.0 * (1 - i if Loc.rtl() else i)
		_skin(items[i][0], Rect2(x, 126, 400, 300))
		_img(DIR + items[i][1] + ".webp", Rect2(x + 60, 142, 280, 136))
		_txt(Loc.t(items[i][2]), Rect2(x + 20, 284, 360, 64), 46, Color.WHITE, items[i][4], 9)
		_txt(Loc.t(items[i][3]), Rect2(x + 20, 346, 360, 46), 28, Color.WHITE, items[i][4], 5)
		var go: Callable = items[i][5]
		_hit(Rect2(x, 126, 400, 300), func():
			o.queue_free()
			go.call())
	_root = keep


func _play() -> void:
	var id: String = ORDER[_focus]
	if Legends.open(id):
		if Settings.selected_character != id:
			Settings.selected_character = id
			Settings.save_settings()
		play_pressed.emit()
		return
	var p := LegendPanel.open_for(self, id)
	p.changed.connect(_back)
	p.closed.connect(_back)


func _set_focus(i: int) -> void:
	_focus = posmod(i, ORDER.size())
	var id: String = ORDER[_focus]
	if Characters.is_playable(id) and Legends.open(id):
		Settings.selected_character = id
		Settings.save_settings()
	_refresh_char()


## الشخصية المعروضة وسط القائمة؛ غير المتاحة تُعرض بصورتها مع وسم «غير متاح حاليًا».
func _refresh_char() -> void:
	for c in _dyn.get_children():
		c.queue_free()
	var id: String = ORDER[_focus]
	var keep := _root
	_root = _dyn
	var pid := Settings.selected_character
	_img("", Rect2(44, 36, 96, 96)).texture = Characters.face(pid, Rewards.worn(pid))
	var k_worn := Rewards.worn(id)
	var live := CharMeshes.has(id)
	if live:      # المجسم الحي: يحيّي ويرمش ويركض ويتفاعل مع اللمس، بزيّه المختار
		var hv := HeroView.new()
		_dyn.add_child(hv)
		hv.setup(Rect2(hx - 300, H - 740, 600, 640), 2.30)
		var hf := hv.add_hero(id, k_worn, 0.0, 0.03, 1.0, 0.55)
		hf.emote_id = Rewards.equipped("emote")
		hv.run(hf)
		_hit(Rect2(hx - 170, H - 690, 340, 560), func():      # لمسة على الشخصية: تعبيرها المختار
			if is_instance_valid(hf) and hf.emote_t < 0.0:
				Snd.sfx("boost", -8.0)
				hv.emote(hf))
	# الشخصية واقفة على المنصة (بلا بطاقة): ظل + حركة تنفّس خفيفة
	var tex := Characters.portrait(id)
	var ts := tex.get_size()
	var sc := minf(480.0 / ts.x, 540.0 / ts.y)
	var sz := ts * sc
	var feet := Vector2(hx, H - 112.0)
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in range(32):
		var an := TAU * k / 32.0
		pts.append(feet + Vector2(cos(an) * minf(sz.x * 0.5, 170.0), sin(an) * 22.0 - 12.0))
	shadow.polygon = pts
	shadow.color = Color(0.05, 0.0, 0.2, 0.38)
	_dyn.add_child(shadow)
	if live:
		_dyn.move_child(shadow, 0)
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture = tex
	tr.size = sz
	tr.position = Vector2(feet.x - sz.x * 0.5, feet.y - sz.y)
	tr.pivot_offset = Vector2(sz.x * 0.5, sz.y)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dyn.add_child(tr)
	tr.visible = not live
	tr.scale = Vector2(0.9, 0.9)
	var pop := create_tween()
	pop.tween_property(tr, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_callback(func():
		if not is_instance_valid(tr) or tr.is_queued_for_deletion():
			return
		var br := tr.create_tween().set_loops()      # مربوط بالصورة: لو بقي بعدها لدار بلا نهاية وجمّد اللعبة في نسخة الإصدار
		br.tween_property(tr, "scale", Vector2(1.0, 1.018), 1.2).set_trans(Tween.TRANS_SINE)
		br.tween_property(tr, "scale", Vector2(1.0, 1.0), 1.2).set_trans(Tween.TRANS_SINE))
	# الاسم، والقدرة زر بجانبه يفتح شرحها وترقيتها
	_box(Rect2(hx - 170, H - 94, 340, 72), NAVY, Color.TRANSPARENT, 36, 0)
	_txt(Characters.character_name(id), Rect2(hx - 90, H - 92, 246, 66), 36, Color.WHITE, INK, 5)
	var ac := _box(Rect2(hx - 176, H - 98, 80, 80), Color.WHITE, Color.TRANSPARENT, 24, 0)
	ac.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var ai := _img("res://assets/characters/%s_ability.png" % id, Rect2(hx - 176, H - 98, 80, 80))
	ai.reparent(ac, false)
	ai.position = Vector2(-4, -8)
	ai.size = Vector2(88, 96)
	ai.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if Upgrades.can(id):
		_box(Rect2(hx - 118, H - 108, 36, 36), Color("27a83a"), Color.WHITE, 18, 3)
		_txt("▲", Rect2(hx - 118, H - 110, 36, 36), 22, Color.WHITE, Color("0b4a12"), 4)
	_hit(Rect2(hx - 180, H - 112, 360, 108), func(): _open_ability(id))
	var pr := Rect2(W - 604, H - 210, 560, 166)
	var open := Legends.open(id)
	_skin("play" if open else "unlock", pr)
	_txt(Loc.t("العب الآن" if open else "افتح الشخصية"), Rect2(pr.position + Vector2(30, 6), Vector2(500, 136)), 80 if open else 60, Color.WHITE, Color("7a3300") if open else Color("2a0a5a"), 16)
	if not Characters.is_playable(id):
		_unavailable(pr, 28)
	elif not open:
		UiKit.lock(_dyn, Rect2(hx + 100, H - 640, 84, 92))
	elif not Legends.owned(id):
		_box(Rect2(hx - 140, H - 146, 280, 44), Color("0b1758"), Color("7dffb0"), 20, 3)
		_txt(Legends.left_text(id), Rect2(hx - 130, H - 146, 260, 44), 26, Color("9dffc0"), Color("0a1a4a"), 4)
	_root = keep


## نص بحجم يلائم المستطيل (يصغّر الخط حتى يتسع)
func _txt(text: String, r: Rect2, size: int, color: Color, outline_color: Color, outline := 6, bold := true) -> Label:
	var f := UiKit.font()
	var sz := size
	while sz > 16 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x * 1.12 > r.size.x:
		sz -= 2
	var l := UiKit.bold_label(text, sz, color, outline_color, outline) if bold else UiKit.label(text, sz, color, outline)
	l.position = r.position
	l.size = r.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_root.add_child(l)
	return l


## رقم في منتصف خانته تمامًا.
func _num(text: String, r: Rect2, size: int, outline_color: Color, outline := 6) -> Label:
	return UiKit.mid(_txt(text, r, size, Color.WHITE, outline_color, outline), r)


func _player_level() -> Array:
	return Rewards.level_progress()


var sheet: Control      # النافذة الخفيفة المفتوحة: زر الرجوع يغلقها ولا يخرج من اللعبة


func close_sheet() -> bool:
	if not is_instance_valid(sheet) or sheet.is_queued_for_deletion():
		return false
	sheet.queue_free()
	return true


## نافذة خفيفة فوق اللوبي: تُغلق بلمسة خارجها.
func _sheet(size: Vector2, title: String) -> Array:
	var o := Control.new()
	o.size = Vector2(W, H)
	o.z_index = 20
	sheet = o
	_root.add_child(o)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.16, 0.66)
	dim.position = Vector2(-600, -300)
	dim.size = Vector2(W + 1200, H + 600)
	dim.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
			Snd.sfx("click", -4.0)
			o.queue_free())
	o.add_child(dim)
	var p := UiKit.panel(size)
	p.position = Vector2(W, H) * 0.5 - size * 0.5
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	o.add_child(p)
	p.pivot_offset = size * 0.5
	p.scale = Vector2(0.92, 0.92)
	p.create_tween().tween_property(p, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var l := UiKit.bold_label(title, 44, Color("ffe45a"), Color("0a1a5a"), 8)
	l.position = Vector2(20, 18)
	l.size = Vector2(size.x - 40, 64)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return [o, p]


## الزر الموحد: المهام، البطولات، المكافآت.
func _open_hub() -> void:
	if _settings:
		return
	var sh := _sheet(Vector2(1080, 420), Loc.t("المهام والجوائز"))
	var o: Control = sh[0]
	var keep := _root
	_root = sh[1]
	var items := [["ic_missions", "المهام", Missions.claimable_count(), _open_missions], ["ic_cup", "البطولات", 0, func(): _open_screen("tour")], ["chest", "المكافآت", Rewards.waiting(), open_rewards]]
	for i in range(3):
		var k: int = 2 - i if Loc.rtl() else i
		var x := 40.0 + 340.0 * k
		_box(Rect2(x, 110, 320, 270), Color("1a3a9c"), Color("7ca0ff"), 32, 3)
		var ic := TextureRect.new()
		ic.texture = load("res://assets/ui/rewards/%s.webp" % items[i][0])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ic.position = Vector2(x + 70, 134)
		ic.size = Vector2(180, 140)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(ic)
		_txt(Loc.t(items[i][1]), Rect2(x + 14, 292, 292, 64), 42, Color.WHITE, Color("0a1a5a"), 7)
		if int(items[i][2]) > 0:
			_box(Rect2(x + 256, 122, 50, 50), Color("ff2a3a"), Color.WHITE, 25, 4)
			_num(str(mini(int(items[i][2]), 9)), Rect2(x + 256, 122, 50, 50), 30, Color("7a0010"), 4)
		var go: Callable = items[i][3]
		_hit(Rect2(x, 110, 320, 270), func():
			o.queue_free()
			go.call())
	_root = keep


## شرح القدرة وترقيتها.
func _open_ability(id: String) -> void:
	if _settings:
		return
	var ab := Characters.ability(id)
	var sh := _sheet(Vector2(860, 440), ab[0])
	var o: Control = sh[0]
	var keep := _root
	_root = sh[1]
	var ic := TextureRect.new()
	ic.texture = load("res://assets/characters/%s_ability.png" % id) as Texture2D
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(50, 110)
	ic.size = Vector2(170, 170)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(ic)
	var ad := UiKit.bold_label(ab[1], 34, Color.WHITE, Color("0a1a4a"), 6)
	ad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ad.custom_minimum_size = Vector2(560, 0)
	ad.position = Vector2(250, 110)
	ad.size = Vector2(560, 170)
	ad.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_root.add_child(ad)
	_box(Rect2(250, 318, 360, 84), Color("27a83a"), Color("d8ffb0"), 40, 4)
	_txt("%s ▲ %d/5" % [Loc.t("ترقية"), Upgrades.level(id)], Rect2(262, 318, 336, 82), 40, Color.WHITE, Color("0b4a12"), 8)
	_hit(Rect2(250, 312, 360, 96), func():
		o.queue_free()
		open_upgrades())
	_root = keep


func _open_costumes() -> void:
	if _settings:
		return
	var cid: String = ORDER[_focus]
	if not CostumeStoreScreen.has_store(cid):
		cid = "fox"
	var cs := CostumeStoreScreen.new()
	cs.char_id = cid
	cs.closed.connect(_back)
	_settings = cs
	add_child(cs)


## العودة من شاشة قد تغيّر الزي أو العملات أو الشارة
func _back() -> void:
	_settings = null
	if _coins_l:
		_coins_l.text = str(Settings.total_coins)
		_gems_l.text = str(Settings.gems)
	_name_l.text = Settings.player_name
	_refresh_track()
	_gift_button()
	_refresh_char()


var _coins_l: Label
var _gems_l: Label
var _name_l: Label
var _gift: Control


## شارة الزر الموحد: عدد ما ينتظر الاستلام من مهام ومكافآت.
func _gift_button() -> void:
	if _gift:
		_gift.queue_free()
	_gift = Control.new()
	_gift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_gift)
	if _dyn:
		_root.move_child(_gift, _dyn.get_index())
	var keep := _root
	_root = _gift
	var n := Rewards.waiting() + Missions.claimable_count()
	if n > 0:
		var b := _box(Rect2(126, 192, 46, 46), Color("ff2a3a"), Color.WHITE, 25, 4)
		_num(str(mini(n, 9)), Rect2(126, 192, 46, 46), 30, Color("7a0010"), 4)
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween().set_loops()
		tw.tween_property(b, "scale", Vector2(1.14, 1.14), 0.18)
		tw.tween_property(b, "scale", Vector2.ONE, 0.22)
		tw.tween_interval(1.4)
	_root = keep


func open_room(web := false, code := "") -> void:
	if _settings:
		return
	var rs := RoomScreen.new()
	rs.web = web
	rs.join_code = code
	rs.closed.connect(func():
		_focus = maxi(0, ORDER.find(Settings.selected_character))
		_back())
	_settings = rs
	add_child(rs)


## سؤال لطيف قبل نافذة أندرويد: تذكير يومي بالهدية؟ مرة واحدة فقط.
func ask_bell() -> void:
	var o := Control.new()
	o.size = Vector2(W, H)
	o.z_index = 20
	sheet = o
	_root.add_child(o)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.16, 0.72)
	dim.position = Vector2(-400, -200)
	dim.size = Vector2(W + 800, H + 400)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	o.add_child(dim)
	var p := UiKit.panel(Vector2(900, 430))
	p.position = Vector2(W * 0.5 - 450, H * 0.5 - 215)
	o.add_child(p)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/rewards/chest.webp")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(340, 18)
	ic.size = Vector2(220, 140)
	p.add_child(ic)
	for q in [[Loc.t("نذكّرك بهديتك اليومية؟"), 46, Color("ffe45a"), 150.0], [Loc.t("إشعار واحد في اليوم على الأكثر، وتوقفه متى شئت من الإعدادات"), 27, Color.WHITE, 226.0]]:
		var sz: int = q[1]
		while sz > 16 and UiKit.font().get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x * 1.08 > 840.0:
			sz -= 1
		var l := UiKit.bold_label(q[0], sz, q[2], Color("0a1a5a"), 7)
		l.position = Vector2(20, q[3])
		l.size = Vector2(860, 70)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(l)
	var yes := UiKit.button(Loc.t("نعم، ذكّرني"), UiKit.C_GREEN_TOP, UiKit.C_GREEN_BOT, Vector2(380, 88), 36)
	yes.position = Vector2(470, 316)
	yes.pressed.connect(func():
		o.queue_free()
		Play.bell_ask())
	p.add_child(yes)
	var no := UiKit.button(Loc.t("لا، شكرًا"), UiKit.C_BLUE_TOP, UiKit.C_BLUE_BOT, Vector2(320, 88), 32)
	no.position = Vector2(60, 316)
	no.pressed.connect(func():
		Settings.bell = false
		Settings.bell_asked = true
		Settings.save_settings()
		o.queue_free())
	p.add_child(no)


## تقدم سابق وُجد لهذا اللاعب، أو شاشة الحفظ نفسها.
func open_save(found := {}) -> void:
	if _settings:
		return
	var sv := SaveScreen.new()
	sv.found = found
	sv.closed.connect(_back)
	_settings = sv
	add_child(sv)


func open_rewards() -> void:
	if _settings:
		return
	var rs := RewardsScreen.new()
	rs.closed.connect(_back)
	_settings = rs
	add_child(rs)


func open_adventure() -> void:
	if _settings:
		return
	var a := AdventureScreen.new()
	a.closed.connect(_back)
	a.stage_pressed.connect(func(n: int): stage_race.emit(n))
	_settings = a
	add_child(a)


func open_leader(t := "") -> void:
	if _settings:
		return
	if t != "":
		LeaderScreen.track = t
	var ls := LeaderScreen.new()
	ls.closed.connect(_back)
	ls.race_pressed.connect(func(t: String): board_race.emit(t))
	_settings = ls
	add_child(ls)


func open_upgrades(k := "") -> void:
	if _settings:
		return
	var us := UpgradeScreen.new()
	us.sel = k if k != "" else ORDER[_focus]
	us.closed.connect(_back)
	_settings = us
	add_child(us)


func _open_missions() -> void:
	_open_screen("m_day")


func _open_screen(id: String) -> void:
	if _settings:
		return
	var ms := BoardScreen.new()
	ms.char_id = id
	ms.start_pressed.connect(func(): play_pressed.emit())
	ms.closed.connect(_back)
	_settings = ms
	add_child(ms)


func _open_account() -> void:
	if _settings:
		return
	var ac := AccountScreen.new()
	ac.closed.connect(_back)
	_settings = ac
	add_child(ac)


func _open_tracks() -> void:
	if _settings:
		return
	var ts := TrackSelect.new()
	ts.closed.connect(_back)
	ts.start_pressed.connect(func(): play_pressed.emit())
	ts.choose_character_pressed.connect(func():
		ts.queue_free()
		_settings = null
		_open_select())
	_settings = ts
	add_child(ts)


func _open_select() -> void:
	if _settings:
		return
	var cs := CharacterSelect.new()
	cs.closed.connect(func():
		_focus = maxi(0, ORDER.find(Settings.selected_character))
		_back())
	cs.start_pressed.connect(func(): play_pressed.emit())
	_settings = cs
	add_child(cs)


func _open_store(tab := 0) -> void:
	if _settings:
		return
	var st := StoreScreen.new()
	st.closed.connect(_back)
	_settings = st
	add_child(st)
	if tab != 0:
		st._select(tab)


func _open_settings() -> void:
	if _settings:
		return
	var sp := SettingsPanel.new()
	sp.closed.connect(func():
		_settings.queue_free()
		_settings = null)
	_settings = sp
	add_child(sp)
