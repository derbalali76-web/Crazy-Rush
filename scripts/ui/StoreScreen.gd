class_name StoreScreen
extends ScreenBase
## المتجر: تبويبان (عملات / جواهر). العملات تُشترى بالجواهر، ومكافأة الإعلان محدودة كل يوم. حزم الجواهر من Google Play: الخادم يتحقق من الإيصال ثم تصل الجواهر (Cloud).

const TABS := [
	{"img": "res://assets/ui/c_store_coins.webp",
	 "cols": [Vector2(395, 752), Vector2(845, 1200), Vector2(1297, 1670)],
	 "btn": [Vector2(437, 705), Vector2(888, 1157), Vector2(1345, 1618)],
	 "pill": [Vector2(322, 365), Vector2(548, 592)], "bty": [Vector2(368, 420), Vector2(595, 648)],
	 "side_pill": Rect2(90, 535, 175, 60), "side_btn": Rect2(50, 605, 245, 66), "ribbon": Rect2(45, 215, 250, 80),
	 "plus_c": Rect2(1137, 15, 65, 54), "plus_g": Rect2(1538, 20, 65, 49), "tab_c": Rect2(580, 104, 330, 80), "tab_g": Rect2(1090, 104, 330, 80),
	 "amounts": [500, 1500, 3500, 8000, 20000, 50000]},
	{"img": "res://assets/ui/c_store_gems.webp",
	 "cols": [Vector2(360, 720), Vector2(822, 1195), Vector2(1297, 1665)],
	 "btn": [Vector2(405, 680), Vector2(868, 1148), Vector2(1340, 1625)],
	 "pill": [Vector2(308, 350), Vector2(548, 592)], "bty": [Vector2(355, 405), Vector2(595, 640)],
	 "side_pill": Rect2(40, 548, 195, 50), "side_btn": Rect2(35, 600, 205, 65), "ribbon": Rect2(20, 190, 225, 56),
	 "plus_c": Rect2(1132, 15, 67, 54), "plus_g": Rect2(1538, 15, 68, 54), "tab_c": Rect2(580, 100, 330, 80), "tab_g": Rect2(1080, 100, 330, 80),
	 "amounts": [50, 140, 300, 650, 1400, 3000]},
]

const GEM_COST := [10, 28, 60, 130, 300, 700]      # ثمن حزم العملات بالجواهر

var _tab := 0
var _watching := false
var _layer: Control


func _init() -> void:
	bg_path = TABS[0].img


func _build() -> void:
	Play.goods_changed.connect(func():
		if _tab == 1 and not _paying:
			_select(1))
	Play.buy_failed.connect(_on_failed)
	Cloud.pay_failed.connect(func(_w): _stop(Loc.t("تعذّر التحقق من الشراء. جرّب من جديد بعد قليل")))
	Cloud.paid.connect(_on_paid)
	Play.shop()
	_select(0)


func _select(i: int) -> void:
	_tab = i
	var tb: Dictionary = TABS[i]
	_tex = load(tb.img)
	_bg_rect.texture = _tex
	if _layer:
		_layer.queue_free()
	_layer = Control.new()
	_layer.size = Vector2(W, H)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_layer)
	_host = _layer
	# التبويبان
	txt(Loc.t("العملات"), tb.tab_c, 44, Color.WHITE, Color("0a1a5a"), 7)
	txt(Loc.t("الجواهر"), tb.tab_g, 44, Color.WHITE, Color("3a0a5a"), 7)
	hit(Rect2(450, 92, 480, 100), func(): _select(0))
	hit(Rect2(940, 92, 520, 100), func(): _select(1))
	# الحزم: الكمية في الشريط، والسعر على الزر (معتَّم: الشراء غير مفعّل)
	var n := 0
	for ri in range(2):
		for ci in range(3):
			var c: Vector2 = tb.cols[ci]
			var p: Vector2 = tb.pill[ri]
			var b: Vector2 = tb.btn[ci]
			var by: Vector2 = tb.bty[ri]
			num(UiKit.fmt_int(tb.amounts[n]), Rect2(c.x, p.x + 1, c.y - c.x, p.y - p.x), 36)
			var br := Rect2(b.x, by.x, b.y - b.x, by.y - by.x)
			if i == 0:
				var pack := n
				num(UiKit.fmt_int(GEM_COST[n]), Rect2(br.position.x + 30, br.position.y, br.size.x - 90, br.size.y), 32)
				var gi := TextureRect.new()
				gi.texture = load("res://assets/ui/rewards/gem.webp")
				gi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				gi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				gi.position = Vector2(br.end.x - 78, br.position.y + 5)
				gi.size = Vector2(46, br.size.y - 10)
				gi.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_layer.add_child(gi)
				hit(Rect2(c.x, p.x - 100, c.y - c.x, by.y - p.x + 100), func(): _swap(pack))
			else:
				var price := str(Play.prices.get(Play.PACKS[n], ""))
				if price == "":
					unavailable(br, 20, true, 0.5, 24)
				else:
					var gp := n
					txt(price, br.grow_individual(-8, 0, -8, 0), 34, Color.WHITE, Color("0b4a12"), 7)
					hit(Rect2(c.x, p.x - 100, c.y - c.x, by.y - p.x + 100), func(): _pay(gp))
			n += 1
	# مكافأة الإعلان
	txt(Loc.t("مكافأة مجانية"), tb.ribbon, 34, Color.WHITE, Color("5a0a10"), 6)
	num("+" + str(Legends.BONUS_COINS if i == 0 else Legends.BONUS_GEMS), tb.side_pill, 34)
	var left := Legends.bonus_left()
	if Ads.supported() and left > 0:
		Ads.warm()
		var sb: Rect2 = tb.side_btn
		txt("%s %s" % [Loc.t("شاهد"), "%d/%d" % [Legends.BONUS_MAX - left, Legends.BONUS_MAX]], Rect2(sb.position.x + 14, sb.position.y, sb.size.x - 76, sb.size.y), 30, Color.WHITE, Color("0b4a12"), 6)
		hit(sb.grow(8), _bonus)
	elif left <= 0:
		box(tb.side_btn, Color(0.03, 0.05, 0.2, 0.75), Color(0, 0, 0, 0), 24, 0)
		txt(Loc.t("عد غدًا"), tb.side_btn, 26, Color("dfe5ff"), Color("0a1a4a"), 4)
	else:
		unavailable(tb.side_btn, 18, true, 0.5, 24)
	# الشريط السفلي: الشخصيات الأسطورية
	box(Rect2(100, 715, 1660, 105), Color("5a22b8"), Color("ffc21a"), 34, 6)
	var lx := 128.0
	for lid in Legends.PRICES:
		var f := TextureRect.new()
		f.texture = Characters.icon(lid)
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		f.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		f.position = Vector2(lx, 724)
		f.size = Vector2(88, 88)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(f)
		if not Legends.open(lid):
			UiKit.lock(_layer, Rect2(lx + 56, 778, 30, 33))
		var who: String = lid
		hit(Rect2(lx - 8, 718, 104, 100), func(): _legend(who))
		lx += 112.0
	txt(Loc.t("الشخصيات الأسطورية: جرّبها بإعلان واحد"), Rect2(610, 726, 1110, 84), 42, Color("ffe45a"), Color("2a0a5a"), 8)
	hit(Rect2(600, 715, 1150, 105), func():
		for q in Legends.PRICES:
			if not Legends.open(q):
				_legend(q)
				return
		_legend("kung"))
	topbar(tb.plus_c, tb.plus_g, Rect2(1700, 0, 160, 100), func():
		closed.emit()
		queue_free())


func _legend(id: String) -> void:
	var p := LegendPanel.open_for(self, id)
	p.closed.connect(func(): _select(_tab))


## يبادل الجواهر بالعملات.
func _swap(n: int) -> void:
	var cost: int = GEM_COST[n]
	if Settings.gems < cost:
		_toast(Loc.t("تنقصك %d جوهرة") % (cost - Settings.gems))
		return
	Settings.gems -= cost
	Rewards.give(TABS[0].amounts[n])
	Snd.sfx("rankup", -2.0)
	_select(_tab)
	_toast("+%s %s" % [UiKit.fmt_int(TABS[0].amounts[n]), Loc.t("العملات")])


# ------------------------------------------------------------------ شراء الجواهر
var _paying := false
var _wait: Control


## التقدم يُحفظ على الخادم أولًا، ثم تُفتح نافذة Google للدفع.
func _pay(n: int) -> void:
	if _paying:
		return
	_paying = true
	var h := _host
	_host = _root
	_wait = box(Rect2(-400, -200, W + 800, H + 400), Color(0.02, 0.03, 0.16, 0.70), Color(0, 0, 0, 0), 0, 0)
	_wait.mouse_filter = Control.MOUSE_FILTER_STOP
	_wait.z_index = 15
	_host = _wait
	txt(Loc.t("لحظة من فضلك..."), Rect2(400, 200 + H * 0.5 - 50, W, 100), 50, Color("ffe45a"), Color("4a1a00"), 9)
	_host = h
	var why := await Cloud.ready_to_pay()
	if not is_inside_tree():
		return
	if why != "":
		_stop({"net": Loc.t("تعذّر الاتصال: تأكد من الإنترنت أو حاول لاحقًا"), "moved": Loc.t("تقدمك مفتوح الآن على هاتف آخر")}.get(why, Loc.t("الشراء غير متاح الآن، حاول لاحقًا")))
		return
	Settings.paying = true
	Settings.save_settings()
	Play.buy(Play.PACKS[n], Cloud.id_of(Cloud.code))


func _stop(msg := "") -> void:
	_paying = false
	if _wait:
		_wait.queue_free()
		_wait = null
	if msg != "":
		_toast(msg, 3.0)


func _on_failed(why: String) -> void:
	if not _paying:
		return
	if why != "wait" and why != "owned":
		Settings.paying = false
		Settings.save_settings()
	_stop({"cancel": "", "wait": Loc.t("ننتظر تأكيد الدفع، وستصلك جواهرك وحدها"), "owned": Loc.t("نسلّمك شراءً سابقًا، لحظة...")}.get(why, Loc.t("لم يتم الشراء")))


func _on_paid(n: int) -> void:
	_stop()
	Settings.paying = false
	Settings.save_settings()
	Snd.sfx("rankup", -2.0)
	_select(1)
	RewardPopup.open(self, [{"t": "gems", "n": n}], Loc.t("شكرًا لك!"), true)


func _bonus() -> void:
	if _watching:
		return
	_watching = true
	var gems := _tab == 1
	Ads.watch(Legends.bonus_take.bind(gems))
	var ok: bool = await Ads.closed
	_watching = false
	if ok:
		Snd.sfx("rankup", -2.0)
		_select(_tab)
	else:
		_toast(Loc.t("لا يوجد إعلان الآن. تأكد من الإنترنت ثم أعد المحاولة"))


func _plus(tab: int) -> void:
	_select(tab)
