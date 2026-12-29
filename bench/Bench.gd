extends Node
## تطبيق قياس منفصل (حزمة com.crazyrush.bench): سباق آلي على الشلالات تُطفأ فيه أجزاء الرسم واحدًا واحدًا، فيظهر أيها يأكل الوقت على الهاتف نفسه.
## لا يدخل حزمة اللعبة: مستثنى من كل قوالب التصدير، وperf-apk.yml وحده يضمه.

const PASSES := 3
const HOLD := 2.0
const SETTLE := 0.45

var race: Race
var res := {}          # اسم -> [أزمنة الإطار، زمن السكربت، زمن أوامر الرسم]
var cur := ""
var _t := 0.0
var _a := 0
var _script := 0.0
var _pre := 0
var _draw := 0.0
var _info: Label


class Tail extends Node:
	var b: Node
	func _process(_d: float) -> void:
		b._script = (Time.get_ticks_usec() - b._a) / 1000.0


func _ready() -> void:
	process_priority = -100000
	var tl := Tail.new()
	tl.b = self
	tl.process_priority = 100000
	add_child(tl)
	RenderingServer.frame_pre_draw.connect(func(): _pre = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func(): _draw = (Time.get_ticks_usec() - _pre) / 1000.0)
	var l := CanvasLayer.new()
	l.layer = 100
	add_child(l)
	_info = Label.new()
	_info.position = Vector2(40, 200)
	_info.add_theme_font_size_override("font_size", 30)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 10)
	l.add_child(_info)
	Settings.quality = 2
	Settings.hd = false
	Settings.slow = false
	Settings.res_k = 1.0
	Settings.fps_cap = 0
	Settings.tutorial_done = true
	Settings.parry_tip = true
	TrackData.layout = 4
	TrackData.LAPS = 3
	_run()


func _process(_d: float) -> void:
	_a = Time.get_ticks_usec()


func _frames(sec: float, key := "") -> void:
	var end := Time.get_ticks_usec() + int(sec * 1e6)
	var last := Time.get_ticks_usec()
	while Time.get_ticks_usec() < end:
		await get_tree().process_frame
		var n := Time.get_ticks_usec()
		if key != "":
			if not res.has(key):
				res[key] = [[], [], []]
			res[key][0].append((n - last) / 1000.0)
			res[key][1].append(_script)
			res[key][2].append(_draw)
		last = n


func _run() -> void:
	race = Race.new()
	race.skip_intro = true
	add_child(race)
	while race.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	race.autopilot = RacerAI.new(1.0, 0.3, 5)
	race._auto_cooldown = 1e9
	while race.phase != Race.Phase.RACING:
		await get_tree().process_frame
	if Engine.has_singleton("CrazyPlay"):      # الشاشة على أعلى تردد: لا يخفي سقف 60 الفروق
		Engine.get_singleton("CrazyPlay").screenRate(120.0)
	var root := get_viewport()
	var full := root.scaling_3d_scale
	var env := race.env
	var others := func(on: bool):
		for rv in race.rivals:
			rv.foxy.visible = on
			rv.foxy.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	var set_msaa := func(on: bool): root.msaa_3d = Viewport.MSAA_2X if on else Viewport.MSAA_DISABLED
	var glow := env.glow_enabled
	var view := race.view
	# مجموعات عناصر الحلبة حسب نوعها
	var grp := {"trees": [], "ground": [], "small": [], "rock": [], "fx": []}
	for g in view.find_children("*", "GeometryInstance3D", true, false):
		if g is GPUParticles3D or g is CPUParticles3D:
			grp.fx.append(g)
			continue
		var me: Mesh = g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else g.mesh if g is MeshInstance3D else null
		var n := ""
		for k in ValleyKit._mesh:
			if ValleyKit._mesh[k] == me:
				n = k
		if n.begins_with("tree") or n.begins_with("pine"):
			grp.trees.append(g)
		elif n.begins_with("cliff") or n.begins_with("wall") or n.begins_with("rock"):
			grp.rock.append(g)
		elif n == "" and g is MeshInstance3D:
			grp.ground.append(g)
		elif n != "":
			grp.small.append(g)
	var hide := func(k: String, on: bool):
		for g in grp[k]:
			if is_instance_valid(g):
				g.layers = 1 if on else 0
	# لون واحد بلا نسيج ولا إضاءة على كل العناصر: يفصل ثمن الشيدر عن ثمن المثلثات والأوامر
	var plain := StandardMaterial3D.new()
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.albedo_color = Color(0.3, 0.5, 0.3)
	var geo := view.find_children("*", "GeometryInstance3D", true, false)
	var swap := func(make: Callable, on: bool):
		view.fade.set_process(on)
		for g in geo:
			if not is_instance_valid(g) or g is GPUParticles3D or g is CPUParticles3D or not g.has_meta("fade"):
				continue
			if on:
				g.material_override = g.get_meta("was", g.material_override)
			else:
				g.set_meta("was", g.material_override)
				g.material_override = make.call(g)
	var old_mat := func(g): return g.get_meta("fade")
	var plain_mat := func(_g): return plain
	var V := [
		["الأساس", func(_on): pass],
		["القديم", func(on): swap.call(old_mat, on)],
		["لون واحد", func(on): swap.call(plain_mat, on)],
		["دقة 50%", func(on): root.scaling_3d_scale = full if on else full * 0.5],
		["بلا توهج", func(on): env.glow_enabled = glow if on else false],
		["بلا تنعيم", set_msaa],
		["بلا توهج وتنعيم وظلال", func(on):
			env.glow_enabled = glow if on else false
			set_msaa.call(on)
			race.sun.shadow_enabled = on],
		["بلا ظلال", func(on): race.sun.shadow_enabled = on],
		["بلا أشجار", func(on): hide.call("trees", on)],
		["بلا أرض", func(on): hide.call("ground", on)],
		["بلا صخور", func(on): hide.call("rock", on)],
		["بلا صغار", func(on): hide.call("small", on)],
		["بلا جزيئات", func(on): hide.call("fx", on)],
		["بلا منافسين", others],
		["بلا حلبة", func(on): view.visible = on],
	]
	await _frames(3.0)
	for p in PASSES:
		for i in V.size():
			if race.phase != Race.Phase.RACING:
				break
			_info.text = "%d / %d   %s" % [p * V.size() + i + 1, PASSES * V.size(), V[i][0]]
			V[i][1].call(false)
			await _frames(SETTLE)
			await _frames(HOLD - SETTLE, V[i][0])
			V[i][1].call(true)
			await _frames(0.1)
	_show(full)


static func _mid(a: Array) -> float:
	var s := a.duplicate()
	s.sort()
	return s[s.size() / 2] if not s.is_empty() else 0.0


static func _avg(a: Array) -> float:
	var t := 0.0
	for v in a:
		t += v
	return t / maxf(a.size(), 1.0)


func _show(full: float) -> void:
	var w := DisplayServer.window_get_size()
	var out := "Bench 2 %s\n%s | %s | %dx%d @%d | r%.2f\n" % [ProjectSettings.get_setting("application/config/version"), OS.get_model_name(), RenderingServer.get_video_adapter_name(), w.x, w.y, int(DisplayServer.screen_get_refresh_rate()), full]
	for k in res:
		out += "%s: %.1f (%.1f) | s %.1f d %.1f\n" % [k, _avg(res[k][0]), _mid(res[k][0]), _mid(res[k][1]), _mid(res[k][2])]
	print("BENCH\n", out)
	race.queue_free()
	await get_tree().process_frame
	DisplayServer.clipboard_set(out)
	_info.position = Vector2(40, 20)
	_info.add_theme_font_size_override("font_size", 24)
	_info.text = "انتهى القياس، والنتيجة منسوخة: الصقها لي في المحادثة\n" + out
	var b := Button.new()
	b.text = "نسخ"
	b.custom_minimum_size = Vector2(260, 110)
	b.add_theme_font_size_override("font_size", 40)
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 40)
	b.pressed.connect(func():
		DisplayServer.clipboard_set(out)
		b.text = "نُسخ")
	_info.get_parent().add_child(b)
