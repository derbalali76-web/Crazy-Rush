class_name Menu
extends Control
## القائمة الرئيسية: الصورة المرجعية كخلفية فنية + عناصر Godot حقيقية فوقها.
## كل ما لم يُطوَّر بعد معتَّم بوسم «غير متاح حاليًا».

signal play_pressed
signal board_race(track: String)
signal stage_race(n: int)

const W := 1672.0
const H := 941.0
const TAG_TEXT := "غير متاح حاليًا"
var BG: Texture2D = preload("res://assets/ui/menu_clean.png")   # بلا نصوص: كل النصوص تُكتب بلغة اللعبة

var _root: Control
var _settings: Control
var _bg_img: Image
var _dyn: Control
var _focus := 0
const ORDER := ["fox", "bombo", "ziko", "robo", "lulu", "dino", "bibo", "batboot", "kung", "sosu", "zain", "arthur"]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg_img = BG.get_image()
	var vp := get_viewport_rect().size
	set_deferred("size", vp)
	custom_minimum_size = vp

	# خلفية ضبابية ناعمة تملأ الأطراف على الشاشات الأعرض
	UiKit.add_backdrop(self, _bg_img, vp, W, H)

	var fit := UiKit.fit(vp, W, H)
	_root = Control.new()
	_root.size = Vector2(W, H)
	_root.scale = fit[0]
	_root.position = fit[1]
	add_child(_root)
	var bg := TextureRect.new()
	bg.texture = BG
	bg.size = Vector2(W, H)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	_build()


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
	# --- الأزرار الفعّالة
	_hit(Rect2(1100, 775, 555, 145), _play)      # العب الآن
	_hit(Rect2(1150, 228, 506, 142), _open_tracks)                    # ضد الكمبيوتر: اختيار الحلبة
	_hit(Rect2(1562, 18, 104, 108), _open_settings)                   # الإعدادات

	# --- عدّاد العملات والجواهر (الخلفية بلا أرقام)
	_coins_l = _num(str(Settings.total_coins), Rect2(1145, 28, 112, 50), 38, Color("0b1450"), 8)
	_hit(Rect2(1240, 22, 56, 56), func(): _open_store(0))             # زر + (متجر العملات)
	# الجواهر
	_gems_l = _num(str(Settings.gems), Rect2(1398, 28, 108, 50), 38, Color("0b1450"), 8)
	_hit(Rect2(1312, 22, 240, 56), func(): _open_store(1))             # متجر الجواهر
	# الملف الشخصي
	_hit(Rect2(30, 15, 440, 140), _open_account)                       # الملف الشخصي

	_hit(Rect2(20, 186, 368, 124), _open_hub)                          # المهام والبطولات والمكافآت
	_build_texts()
	_gift_button()
	# اختيار الشخصية
	_dyn = Control.new()
	_dyn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dyn)
	_focus = maxi(0, ORDER.find(Settings.selected_character))
	_refresh_char()
	_hit(Rect2(470, 500, 120, 120), func(): _set_focus(_focus - 1))    # سهم: تبديل الشخصية
	_hit(Rect2(1002, 500, 120, 120), func(): _set_focus(_focus + 1))
	# --- الأزرار اليمنى
	_hit(Rect2(1152, 382, 250, 220), func(): open_room(true))          # غرفة الأصدقاء: عبر الإنترنت برمز
	_hit(Rect2(1406, 382, 250, 220), func(): open_room())              # مع الأصدقاء على الواي فاي
	# --- الشريط السفلي: «تحدي اليوم» تبويب داخل الترتيب
	var bar := [open_adventure, func(): open_leader("all"), _open_select, _open_costumes, func(): _open_store(0)]
	for i in range(5):
		_hit(Rect2(24 + 210 * i, 788, 210, 130), bar[i])

	# أفضل زمن
	if Settings.best_time > 0.0:
		var best := UiKit.label(Loc.t("أفضل زمن: %.2f ث") % Settings.best_time, 24, Color("fff3a0"), 6)
		best.position = Vector2(30, 312)
		best.size = Vector2(290, 36)
		_root.add_child(best)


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
	# صورة الملف الشخصي (الخلفية فيها فوكسي): نغطيها بالشخصية المختارة
	var pid := Settings.selected_character
	if pid != "fox" or Rewards.worn(pid) > 0:
		_box(Rect2(40, 22, 128, 130), Color("1c63d8"), Color("7cc4ff"), 22, 4)
		var av := TextureRect.new()
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.texture = Characters.face(pid, Rewards.worn(pid))
		av.position = Vector2(45, 27)
		av.size = Vector2(118, 120)
		av.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dyn.add_child(av)
	var k_worn := Rewards.worn(id)
	var live := CharMeshes.has(id)
	if live:      # المجسم الحي: يحيّي ويرمش ويركض ويتفاعل مع اللمس، بزيّه المختار
		var hv := HeroView.new()
		_dyn.add_child(hv)
		hv.setup(Rect2(560, 240, 470, 490), 2.09)
		var hf := hv.add_hero(id, k_worn, 0.0, 0.03, 1.0, 0.55)
		hf.emote_id = Rewards.equipped("emote")
		hv.run(hf)
		_hit(Rect2(640, 270, 310, 430), func():      # لمسة على الشخصية: تعبيرها المختار
			if is_instance_valid(hf) and hf.emote_t < 0.0:
				Snd.sfx("boost", -8.0)
				hv.emote(hf))
	# الشخصية واقفة على المنصة (بلا بطاقة): ظل + حركة تنفّس خفيفة
	var tex := Characters.portrait(id)
	var ts := tex.get_size()
	var sc := minf(420.0 / ts.x, 440.0 / ts.y)
	var sz := ts * sc
	var feet := Vector2(795.0, 722.0)
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in range(32):
		var an := TAU * k / 32.0
		pts.append(feet + Vector2(cos(an) * minf(sz.x * 0.5, 150.0), sin(an) * 17.0 - 14.0))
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
	_txt(Characters.character_name(id), Rect2(636, 728, 318, 54), 36, Color.WHITE, Color("5a1a00"), 7)
	# القدرة: زر صغير بجانب الاسم، وشرحها وترقيتها في نافذة عند الطلب
	var ic := TextureRect.new()
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture = load("res://assets/characters/%s_ability.png" % id) as Texture2D
	ic.position = Vector2(528, 708)
	ic.size = Vector2(84, 84)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dyn.add_child(ic)
	if Upgrades.can(id):
		_box(Rect2(586, 700, 36, 36), Color("27a83a"), Color.WHITE, 18, 3)
		_txt("▲", Rect2(586, 698, 36, 36), 22, Color.WHITE, Color("0b4a12"), 4)
	_hit(Rect2(518, 698, 106, 106), func(): _open_ability(id))
	if not Characters.is_playable(id):
		_unavailable(Rect2(1100, 775, 555, 145), 28)
	elif not Legends.open(id):
		_box(Rect2(1108, 783, 539, 127), Color("7a3ae0"), Color("ffd54a"), 60, 7)
		_txt(Loc.t("افتح الشخصية"), Rect2(1150, 800, 455, 92), 56, Color.WHITE, Color("2a0a5a"), 9)
		UiKit.lock(_dyn, Rect2(905, 330, 84, 92))
	elif not Legends.owned(id):
		_box(Rect2(655, 670, 280, 44), Color("0b1758"), Color("7dffb0"), 20, 3)
		_txt(Legends.left_text(id), Rect2(665, 670, 260, 44), 26, Color("9dffc0"), Color("0a1a4a"), 4)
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


func _build_texts() -> void:
	var navy := Color("0a1a5a")
	# بطاقة اللاعب: الاسم + المستوى + شريط الخبرة
	_name_l = _num(Settings.player_name, Rect2(180, 30, 280, 50), 40, navy, 6)
	var lv := _player_level()
	_num(str(lv[0]), Rect2(172, 80, 66, 52), 34, Color("5a3a00"), 6)
	_box(Rect2(232, 90, 206, 36), Color("0b1c52"), Color("5a7ae0"), 16, 2)
	var fw := maxf(14.0, 198.0 * float(lv[1]) / float(lv[2]))
	_box(Rect2(236, 94, fw, 28), Color("ffc21a"), Color("ffe38a"), 13, 1)
	_num("%d / %d" % [lv[1], lv[2]], Rect2(232, 90, 206, 36), 24, navy, 5)
	_txt(Loc.t("المهام والجوائز"), Rect2(136, 206, 226, 82), 38, Color.WHITE, navy, 6)
	_txt(Loc.t("ضد الكمبيوتر"), Rect2(1274, 254, 190, 52), 42, Color("4a2400"), Color.WHITE, 5)
	_txt(Loc.t("تحدي الذكاء الاصطناعي"), Rect2(1270, 304, 198, 40), 23, Color("4a2400"), Color.WHITE, 0, false)
	for c in [[1158.0, "غرفة الأصدقاء", Color("3a0a70")], [1410.0, "واي فاي", Color("0a4a14")]]:
		_txt(Loc.t(c[1]), Rect2(c[0] + 8, 532, 222, 52), 34, Color.WHITE, c[2], 7)
	# زر العب الآن
	_txt(Loc.t("العب الآن"), Rect2(1270, 785, 270, 90), 66, Color("5a2300"), Color.WHITE, 9)
	# الشريط السفلي
	var tabs := ["المغامرة", "الترتيب", "الشخصيات", "الأزياء", "المتجر"]
	for i in range(5):
		_txt(Loc.t(tabs[i]), Rect2(30 + 210 * i, 864, 198, 42), 30, Color.WHITE, navy, 5)


## نافذة خفيفة فوق اللوبي: تُغلق بلمسة خارجها.
func _sheet(size: Vector2, title: String) -> Array:
	var o := Control.new()
	o.size = Vector2(W, H)
	o.z_index = 20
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
		var b := _box(Rect2(346, 178, 50, 50), Color("ff2a3a"), Color.WHITE, 25, 4)
		_num(str(mini(n, 9)), Rect2(346, 178, 50, 50), 30, Color("7a0010"), 4)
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
	ac.closed.connect(func(): _settings = null)
	_settings = ac
	add_child(ac)


func _open_tracks() -> void:
	if _settings:
		return
	var ts := TrackSelect.new()
	ts.closed.connect(func(): _settings = null)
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
	st.closed.connect(func(): _settings = null)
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
