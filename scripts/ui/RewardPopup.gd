class_name RewardPopup
extends Control
## نافذة الجوائز: صندوق ثلاثي الأبعاد يهتز ويُفتح ثم تقفز منه العملات والجواهر والأزياء. بلا صندوق تظهر الجوائز مباشرة.

signal finished

var loot: Array = []
var _hv: HeroView
var _lid: Node3D
var _chest: Node3D
var _t := 0.0
var _phase := 0            # 0 ينتظر اللمس، 1 يُفتح، 2 الجوائز، 3 انتهى
var _u := 1.0
var _btn: Button
var _title: Label
var _rays := 0.0
var _items: Array = []


static func open(host: Node, loot_: Array, title: String, chest := true) -> RewardPopup:
	var p := RewardPopup.new()
	p.loot = loot_
	host.add_child(p)
	p._build(title, chest)
	return p


func _build(title: String, chest: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	top_level = true
	z_index = 60
	var sz := get_viewport_rect().size
	size = sz
	_u = sz.y / 720.0
	var units := 2.28
	_hv = HeroView.new()
	add_child(_hv)
	_hv.setup(Rect2(0, sz.y * 0.12, sz.x, sz.y * 0.72), units)
	_hv.cam.position = Vector3(0, 0.80, -8)
	_title = UiKit.bold_label(title, int(52 * _u), Color("ffe45a"), Color("4a1a00"), int(11 * _u))
	_title.position = Vector2(0, 26 * _u)
	_title.size = Vector2(sz.x, 84 * _u)
	add_child(_title)
	_btn = UiKit.button(Loc.t("افتح!") if chest else Loc.t("رائع!"), UiKit.C_GREEN_TOP, UiKit.C_GREEN_BOT, Vector2(300, 84) * _u, int(40 * _u))
	_btn.position = Vector2((sz.x - 300 * _u) * 0.5, sz.y - 112 * _u)
	_btn.pressed.connect(_press)
	add_child(_btn)
	if chest:
		_chest = _hv.add_prop("chest", 0.0, 0.30, 2.3, 0.0)
		_lid = Node3D.new()
		_lid.position = Vector3(0, 0.26, 0.15)
		_lid.add_child(CharMeshes.prop("lid"))
		_chest.add_child(_lid)
		_hv.cam.position = Vector3(0, 1.65, -8)
		_hv.cam.look_at(Vector3(0, 0.80, 0))
	else:
		_show_items()


func _press() -> void:
	if _phase == 0 and _chest:
		_phase = 1
		_t = 0.0
		_btn.visible = false
		Snd.sfx("magic", 0.0)
	elif _phase >= 2:
		finished.emit()
		queue_free()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and _phase == 0 and _chest:      # لمس الصندوق نفسه يفتحه
		_press()


func _item_text(it: Dictionary) -> String:
	match str(it.t):
		"coins": return "+%s" % UiKit.fmt_int(int(it.n))
		"gems": return "+%d" % int(it.n)
		"trail", "emote": return Extras.label(str(it.t), int(it.k))
	return "%s: %s" % [Characters.short_name(it.id), CostumeStoreScreen.costume_name(it.id, int(it.k))]


func _show_items() -> void:
	_phase = 2
	_t = 0.0
	var n := loot.size()
	var sz := size
	var px_per_m := _hv.size.y / _hv.units
	var gap := minf(1.45, sz.x / px_per_m / maxf(n, 1) * 0.86)
	for i in range(n):
		var it: Dictionary = loot[i]
		var x := (i - (n - 1) * 0.5) * gap
		var node: Node3D
		var goal := 0.95
		if it.t in ["costume", "trail", "emote"]:
			var hid := str(it.get("id", Settings.selected_character))
			var f := _hv.add_hero(hid, int(it.k) if it.t == "costume" else Rewards.worn(hid), x, 0.22, 0.72, -1.05 if it.t == "trail" else 0.35)
			node = f.get_parent()
			goal = 0.22
			if it.t == "trail":
				_hv.run(f)
				_hv.set_trail(f, int(it.k))
			else:
				f.emote_id = int(it.k) if it.t == "emote" else 0
				var tw := f.create_tween()
				tw.tween_interval(0.7 + i * 0.25)
				tw.tween_callback(f.start_emote)
		else:
			node = _hv.add_prop("coin" if it.t == "coins" else "gem", x, 0.5, 2.6, 0.0)
		var lb := UiKit.bold_label(_item_text(it), int(44 * _u) if it.t in ["coins", "gems"] else int(34 * _u), Color.WHITE if it.t in ["coins", "gems"] else Color("ffe45a"), Color("0a1a5a"), int(10 * _u))
		lb.size = Vector2(440, 76) * _u
		lb.position = Vector2(sz.x * 0.5 + x * px_per_m - 220 * _u, sz.y * 0.695)
		lb.modulate.a = 0.0
		add_child(lb)
		_items.append({"n": node, "g": goal, "s": node.scale, "d": i * 0.25, "l": lb, "snd": false, "spin": it.t in ["coins", "gems"]})
		node.scale = Vector3.ONE * 0.001
	if n == 0:
		_title.text = Loc.t("لا شيء هذه المرة")


func _process(delta: float) -> void:
	_t += delta
	_rays += delta * 0.35
	queue_redraw()
	if _phase == 0 and _chest:
		_chest.rotation.z = sin(_t * 3.0) * 0.03
		_chest.position.y = 0.30 + absf(sin(_t * 2.4)) * 0.05
	elif _phase == 1:
		if _t < 0.7:
			_chest.rotation.z = sin(_t * 46.0) * 0.07 * (0.4 + _t)
		else:
			_chest.rotation.z = 0.0
			var k := clampf((_t - 0.7) / 0.35, 0.0, 1.0)
			_lid.rotation.x = 1.9 * (1.0 - pow(1.0 - k, 3.0)) * (1.0 + 0.10 * sin(k * PI))
			if k >= 1.0:
				Snd.sfx("firework", -3.0)
				_show_items()
	elif _phase == 2:
		if _chest:      # الصندوق ينزل ويصغر ليفسح المجال
			_chest.position.y = lerpf(_chest.position.y, 0.20, 1.0 - exp(-delta * 5.0))
			_chest.scale = _chest.scale.lerp(Vector3.ONE * 1.5, 1.0 - exp(-delta * 5.0))
		var all := true
		for e in _items:
			var k2 := clampf((_t - float(e.d)) / 0.45, 0.0, 1.0)
			if k2 > 0.0 and not e.snd:
				e.snd = true
				Snd.sfx("coin" if e.spin else "cheer", -4.0, 1.0 + float(e.d) * 0.4)
			var b := 1.0 + 0.28 * sin(k2 * PI)
			e.n.scale = (e.s as Vector3) * maxf(k2 * b, 0.001)
			e.n.position.y = lerpf(0.45, float(e.g), 1.0 - pow(1.0 - k2, 3.0)) + (0.03 * sin(_t * 3.0 + float(e.d) * 8.0) if e.spin else 0.0)
			if e.spin:
				e.n.rotation.y += delta * 2.2
			(e.l as Label).modulate.a = k2
			all = all and k2 >= 1.0
		if all and _btn and not _btn.visible:
			_btn.text = Loc.t("رائع!")
			_btn.visible = true
			_phase = 3
		elif all:
			_phase = 3
	elif _phase == 3:
		for e in _items:
			if e.spin:
				e.n.rotation.y += delta * 2.2
				e.n.position.y = float(e.g) + 0.03 * sin(_t * 3.0 + float(e.d) * 8.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.22, 0.88))
	var c := Vector2(size.x * 0.5, size.y * 0.47)
	var a := 0.10 if _phase < 2 else 0.20
	for i in range(14):
		var t0 := _rays + TAU * i / 14.0
		draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(t0), sin(t0)) * size.x * 0.75, c + Vector2(cos(t0 + 0.20), sin(t0 + 0.20)) * size.x * 0.75]), Color(1.0, 0.85, 0.35, a))
