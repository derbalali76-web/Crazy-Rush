class_name AdventureScreen
extends ScreenBase
## خريطة المغامرة: عالم في كل صفحة، سبع مراحل على طريق، ونافذة الأهداف قبل السباق.

signal stage_pressed(n: int)

const NAVY := Color("0a1a5a")
const PNL := Rect2(575, 96, 1240, 600)
const ART := Rect2(589, 176, 1212, 506)
const BANNERS := ["وادي الشلالات", "غابة الفطر", "صحراء البوابات", "مدينة الأضواء", "قمة الثلج", "قلب البركان"]
## مواضع المراحل على الصورة (نسبة)، من اليمين إلى اليسار كما تُقرأ العربية
const SPOTS := [Vector2(0.92, 0.76), Vector2(0.78, 0.50), Vector2(0.65, 0.75), Vector2(0.51, 0.47), Vector2(0.37, 0.74), Vector2(0.24, 0.47), Vector2(0.10, 0.66)]
const COLS := {"race": "2f8cf0", "coins": "f0a020", "time": "16a9a0", "duel": "c83ad0", "hits": "e8403a", "elim": "8a2be0", "boss": "b3122a"}

static var world := -1
static var seen := -1                 # أعلى عالم رآه اللاعب مفتوحًا

var _body: Control
var _over: Control


func _init() -> void:
	bg_path = "res://assets/ui/c_r_week.webp"


func _build() -> void:
	if world < 0:
		world = Adventure.current() / Adventure.PER
	topbar(Rect2(1326, 20, 62, 51), Rect2(1605, 20, 61, 52), Rect2(1700, 0, 126, 96), back)
	txt(Loc.t("المغامرة"), Rect2(660, 14, 320, 72), 46, Color.WHITE, Color("3a0a70"), 7)
	live_hero(Vector2(304, 655), 400)
	box(PNL, Color("10267e"), Color("4fa8ff"), 34, 6)
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_body)
	var top := 0
	for w in range(6):
		if Adventure.world_open(w):
			top = w
	if seen >= 0 and top > seen:
		world = top
		_toast(Loc.t("عالم جديد: %s!") % Loc.t(BANNERS[top]))
		Snd.sfx("rankup")
	seen = top
	_draw()


func back() -> void:
	if _over:
		_over.queue_free()
		_over = null
	else:
		_close()


func _pic(tex: Texture2D, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.add_child(t)
	return t


func _green(r: Rect2, text: String, cb: Callable, size := 40, on := true) -> void:
	box(r, Color("27c43a") if on else Color("3a4378"), Color("b6ff8a") if on else Color("6a74a8"), int(r.size.y * 0.45), 4)
	txt(text, r.grow_individual(-12, 0, -12, 0), size, Color.WHITE if on else Color("aab4dc"), Color("0e5a1c") if on else Color("1b2350"), 7)
	if on:
		hit(r, cb)


func _spot(i: int) -> Vector2:
	return ART.position + ART.size * (SPOTS[i] as Vector2)


func _draw() -> void:
	for c in _body.get_children():
		c.queue_free()
	_host = _body
	var open := Adventure.world_open(world)
	# صورة العالم
	var fr := box(ART, Color("0d1f66"), Color("ffd54a"), 26, 4)
	fr.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var im := TextureRect.new()
	im.texture = load("res://assets/ui/board/w_%s.webp" % Adventure.WORLDS[world])
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	im.size = ART.size
	im.modulate = Color(0.78, 0.80, 0.92) if open else Color(0.30, 0.32, 0.50)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(im)
	# العنوان والسهمان والنجوم
	txt("%d · %s" % [world + 1, Loc.t(BANNERS[world])], Rect2(900, 104, 590, 66), 42, Color("ffe45a"), Color("4a1a00"), 8)
	_pic(load("res://assets/ui/rewards/star.webp"), Rect2(1510, 112, 50, 50))
	num("%d/21" % Adventure.world_stars(world), Rect2(1562, 110, 120, 54), 32)
	for q in [[Rect2(1700, 106, 96, 62), -1], [Rect2(594, 106, 96, 62), 1]]:      # العالم التالي إلى اليسار
		var to: int = world + q[1]
		if to < 0 or to > 5:
			continue
		var ar := box(q[0], Color("f8b81a"), Color("ffe48a"), 28, 4)
		var gl := Line2D.new()
		var dx := 11.0 * float(q[1])
		gl.points = PackedVector2Array([Vector2(48 + dx, 13), Vector2(48 - dx, 31), Vector2(48 + dx, 49)])
		gl.width = 11.0
		gl.default_color = Color("5a2d00")
		gl.joint_mode = Line2D.LINE_JOINT_ROUND
		gl.begin_cap_mode = Line2D.LINE_CAP_ROUND
		gl.end_cap_mode = Line2D.LINE_CAP_ROUND
		ar.add_child(gl)
		hit((q[0] as Rect2).grow(10), func():
			world = to
			_draw())
	if open:
		_path()
	else:
		UiKit.lock(_body, Rect2(1140, 250, 110, 120))
		txt(Loc.t("اجمع %d نجمة واهزم الزعيم السابق") % Adventure.NEED[world], Rect2(640, 400, 1110, 80), 42, Color.WHITE, NAVY, 8)
		txt("★ %d / %d" % [mini(Adventure.all_stars(), Adventure.NEED[world]), Adventure.NEED[world]], Rect2(640, 480, 1110, 70), 40, Color("ffe45a"), Color("4a1a00"), 8)
	# الشريط السفلي
	box(Rect2(575, 706, 1240, 122), Color("4a1a9a"), Color("ffd54a"), 44, 5)
	var cur := Adventure.current()
	_green(Rect2(596, 722, 430, 90), Loc.t("المرحلة %s") % _tag(cur), func():
		world = cur / Adventure.PER
		_draw()
		_sheet(cur), 42)
	txt(Loc.t("كلما علت نجمتك زادت عملاتها، وكل زعيم يمنحك جواهر"), Rect2(1044, 712, 750, 112), 32, Color("ffe84a"), Color("2a0a60"), 6)
	txt("★ %d / %d" % [Adventure.all_stars(), Adventure.total() * 3], Rect2(150, 196, 330, 50), 36, Color("ffe45a"), Color("3a0a70"), 6)
	txt(Characters.character_name(Settings.selected_character), Rect2(86, 734, 440, 66), 34, Color.WHITE, Color("1b0a50"), 6)
	_host = _root


static func _tag(n: int) -> String:
	return "\u2066%d-%d\u2069" % [n / Adventure.PER + 1, n % Adventure.PER + 1]


func _path() -> void:
	var line := Line2D.new()
	var pts := PackedVector2Array()
	for i in range(Adventure.PER - 1):
		var a := _spot(i)
		var b := _spot(i + 1)
		for q in range(12):
			var u := q / 12.0
			pts.append(Vector2(lerpf(a.x, b.x, u), lerpf(a.y, b.y, smoothstep(0.0, 1.0, u))))
	pts.append(_spot(Adventure.PER - 1))
	for lay in [[26.0, Color(0.04, 0.05, 0.22, 0.75)], [16.0, Color("ffe9a8")]]:
		var l := Line2D.new()
		l.points = pts
		l.width = lay[0]
		l.default_color = lay[1]
		l.joint_mode = Line2D.LINE_JOINT_ROUND
		l.begin_cap_mode = Line2D.LINE_CAP_ROUND
		l.end_cap_mode = Line2D.LINE_CAP_ROUND
		_host.add_child(l)
	line.free()
	var cur := Adventure.current()
	for i in range(Adventure.PER):
		_node(world * Adventure.PER + i, _spot(i), cur)


func _node(n: int, c: Vector2, cur: int) -> void:
	var st := Adventure.stage(n)
	var open := Adventure.open(n)
	var boss: bool = st.boss != ""
	var d := 128.0 if boss else 98.0
	var col := Color(COLS[st.k])
	var r := Rect2(c - Vector2.ONE * d * 0.5, Vector2.ONE * d)
	box(Rect2(r.position + Vector2(0, 7), r.size), Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), int(d * 0.5), 0)
	var b := box(r, col if open else Color("4a5378"), Color("ffd54a") if n == cur else Color.WHITE if open else Color("8a93b8"), int(d * 0.5), 7 if n == cur else 5)
	if boss:
		var f := _pic(Characters.face(st.boss, 5), r.grow(-10))
		if not open:
			f.modulate = Color(0.25, 0.25, 0.4)
		_pic(load("res://assets/ui/room/crown.webp"), Rect2(c.x - 34, r.position.y - 44, 68, 52))
	else:
		num(str(n % Adventure.PER + 1), r, 46).modulate = Color.WHITE if open else Color(0.7, 0.74, 0.9)
	if n == cur:
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween().set_loops()
		tw.tween_property(b, "scale", Vector2.ONE * 1.10, 0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(b, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
	var ky := r.end.y - 6
	if open:
		for i in range(3):
			var s := _pic(load("res://assets/ui/rewards/star.webp"), Rect2(c.x - 57 + i * 38, ky + (6 if i == 1 else 0), 38, 38))
			if i >= Adventure.stars(n):
				s.modulate = Color(0.12, 0.13, 0.35, 0.95)
	else:
		UiKit.lock(_host, Rect2(c.x + d * 0.22, r.position.y - 4, 36, 40))
	txt(Loc.t(Adventure.NAMES[st.k]), Rect2(c.x - 105, r.position.y - (88 if boss else 44), 210, 40), 25, Color.WHITE if open else Color("aab4dc"), NAVY, 8)
	hit(r.grow(8), func():
		if open:
			_sheet(n)
		else:
			_toast(Loc.t("أكمل المرحلة السابقة بنجمة واحدة على الأقل"), 1.6))


## أهداف المرحلة قبل السباق.
func _sheet(n: int) -> void:
	if _over:
		_over.queue_free()
	var st := Adventure.stage(n)
	_over = Control.new()
	_over.size = Vector2(W, H)
	_over.z_index = 10
	_root.add_child(_over)
	_host = _over
	var dim := box(Rect2(-400, -200, W + 800, H + 400), Color(0.02, 0.03, 0.16, 0.74), Color(0, 0, 0, 0), 0, 0)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	hit(Rect2(-400, -200, W + 800, H + 400), back)
	var p := Rect2(690, 130, 860, 600)
	box(p, Color("14246e"), Color("ffc21a"), 40, 6).mouse_filter = Control.MOUSE_FILTER_STOP
	var hd := box(Rect2(p.position.x + 130, p.position.y - 34, 600, 84), Color(COLS[st.k]), Color.WHITE, 40, 5)
	hd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ttl := Loc.t(Adventure.NAMES[st.k])
	if st.boss != "":
		ttl = "%s: %s" % [ttl, Characters.character_name(st.boss)]
	txt("%s · %s" % [_tag(n), ttl], Rect2(p.position.x + 150, p.position.y - 34, 560, 84), 42, Color.WHITE, NAVY, 8)
	txt(Loc.t(HELP[st.k]), Rect2(p.position.x + 40, p.position.y + 62, 780, 60), 30, Color("dfe9ff"), NAVY, 5)
	for i in range(3):
		var y := p.position.y + 138 + i * 92
		var got := i < Adventure.stars(n)
		box(Rect2(p.position.x + 50, y, 760, 80), Color("1c46b8"), Color("ffd54a") if got else Color("5a9aff"), 28, 3)
		for q in range(i + 1):
			_pic(load("res://assets/ui/rewards/star.webp"), Rect2(p.position.x + 740 - q * 50, y + 14, 52, 52)).modulate = Color.WHITE if got else Color(0.16, 0.18, 0.48)
		txt(Adventure.goal_text(st, i), Rect2(p.position.x + 190, y, 420, 80), 34, Color("ffe45a") if got else Color.WHITE, NAVY, 6)
		if got:
			txt("✓", Rect2(p.position.x + 66, y, 60, 80), 44, Color("8dff7a"), Color("0a3a14"), 7)
		else:
			_pic(load("res://assets/ui/rewards/coin.webp"), Rect2(p.position.x + 70, y + 20, 40, 40))
			num(str(Adventure.star_coins(int(st.w), i)), Rect2(p.position.x + 108, y + 14, 80, 52), 26)
	_green(Rect2(p.position.x + 230, p.position.y + 446, 400, 110), Loc.t("ابدأ"), func(): stage_pressed.emit(n), 56)
	_host = _root


const HELP := {
	"race": "سباق قصير: كلما تقدم مركزك زادت نجومك", "coins": "اجمع العملات في الطريق ولا يهم مركزك", "time": "اركض بأسرع ما تستطيع ولا يهم مركزك",
	"duel": "أنت ومنافس واحد فقط", "hits": "أصب المنافسين بلكمتك أو بأدواتك", "elim": "عند كل بوابة يخرج الأخير", "boss": "زعيم هذا العالم: أضخم وأسرع من الجميع",
}
