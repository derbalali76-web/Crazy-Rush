class_name SnowFx
extends Node3D
## تأثيرات قمة الثلج: رذاذ الألواح وآثارها، صوت الحفّ، جدار الانهيار، صقيع الشاشة، وألعاب نارية فوق القرية.

const CLOUDS := 64
const CHUNKS := 26
const TRAIL := 34
var _cloud: MultiMeshInstance3D
var _chunk: MultiMeshInstance3D
var _cs: Array = []
var _ks: Array = []
var _spray: Array = []          # لكل متسابق
var _trails: Array = []         # {mesh, pts, s}
var _trail_mat: StandardMaterial3D
var _carve: AudioStreamPlayer
var _frost: ShaderMaterial
var _frost_rect: ColorRect
var _fire: Array = []
var _fire_t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(logic: RaceLogic) -> void:
	_rng.seed = 5
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/powder.gdshader")
	pm.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
	_cloud = _mm(ValleyKit.mesh("s_ball"), CLOUDS, pm, true)
	_chunk = _mm(ValleyKit.mesh("s_rock_c"), CHUNKS, ValleyKit.mat("snow"), false)
	for i in range(CLOUDS):
		_cs.append([_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf() * TAU])
		_cloud.multimesh.set_instance_custom_data(i, Color(0, _rng.randf(), 0, 0))
	for i in range(CHUNKS):
		_ks.append([_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf() * TAU])
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.vertex_color_use_as_albedo = true
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in range(logic.runners.size()):
		_spray.append(_make_spray(34 if i == logic.player else 14))
		var mi := MeshInstance3D.new()
		mi.mesh = ImmediateMesh.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 60.0
		add_child(mi)
		_trails.append({"m": mi, "pts": []})
	_carve = AudioStreamPlayer.new()
	_carve.bus = "SFX"
	_carve.stream = load("res://assets/audio/s_carve.ogg")
	if _carve.stream is AudioStreamOggVorbis:
		_carve.stream.loop = true
	_carve.volume_db = -60.0
	add_child(_carve)
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_frost_rect = ColorRect.new()
	_frost_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frost_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frost = ShaderMaterial.new()
	_frost.shader = load("res://shaders/frost.gdshader")
	_frost.set_shader_parameter("noise_tex", ValleyKit.noise_tex())
	_frost_rect.material = _frost
	_frost_rect.visible = false
	layer.add_child(_frost_rect)
	for i in range(4):
		_fire.append(_make_burst([Color("ffd23a"), Color("ff5a7a"), Color("5ad0ff"), Color("8dff7a")][i]))


func _mm(mesh: Mesh, n: int, mat: Material, custom: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


func _make_spray(n: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = 0.55
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 26.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 4.2
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	var q := AbilityFx.quad("soft", false)
	q.size = Vector2(0.52, 0.52)
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.95))
	g.set_color(1, Color(0.8, 0.92, 1.0, 0.0))
	p.color_ramp = g
	add_child(p)
	return p


func _make_burst(c: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 60 if Settings.quality != Settings.Quality.LOW else 26
	p.lifetime = 1.8
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.local_coords = false
	p.spread = 180.0
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 14.0
	p.gravity = Vector3(0, -4.0, 0)
	p.damping_min = 3.0
	p.damping_max = 5.0
	var q := AbilityFx.quad("star", false)
	q.size = Vector2(1.9, 1.9)
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color.WHITE.lerp(c, 0.8))
	g.set_color(1, Color(c, 0.0))
	g.add_point(0.55, c)
	p.color_ramp = g
	add_child(p)
	return p


func update(delta: float, logic: RaceLogic, d: TrackData, ps: float, playing: bool) -> void:
	var pl := logic.runners[logic.player]
	for i in range(_spray.size()):
		var r := logic.runners[i]
		var near := absf(r.s - ps) < 45.0
		var on: bool = playing and near and r.riding and r.is_grounded() and r.state != Runner.State.FALLING and r.speed > 6.0
		_spray_step(_spray[i], r, d, near, on)
		_trail_step(_trails[i], r, d, on and r.grind < 0, near)
	# صوت الحفّ: يعلو مع السرعة والانعطاف
	var ride := playing and pl.riding and pl.is_grounded() and pl.state != Runner.State.FALLING
	var vol := -60.0
	if ride:
		vol = -19.0 + clampf(pl.speed / 22.0, 0.0, 1.0) * 5.0 + absf(pl.lat_v) * 0.9
	_carve.volume_db = lerpf(_carve.volume_db, vol, 1.0 - exp(-delta * 10.0))
	_carve.pitch_scale = clampf(0.75 + pl.speed / 50.0 + (0.45 if pl.grind >= 0 else 0.0), 0.6, 1.8)
	if _carve.volume_db > -48.0 and not _carve.playing:
		_carve.play()
	elif _carve.volume_db < -52.0 and _carve.playing:
		_carve.stop()
	_avalanche(logic, d, ps)
	# صقيع الشاشة
	var ava_near := clampf(1.0 - absf(logic.ava_s - pl.lap_prog()) / 16.0, 0.0, 1.0) if pl.lap == logic.ava_lap and logic.ava_s > 0.0 and logic.ava_s < float(SnowTrack.AVA[1]) else 0.0
	var am := maxf(clampf(pl.t_surf * 1.2, 0.0, 1.0), ava_near * 0.6)
	var cur: float = _frost_rect.get_meta("a", 0.0)
	cur = lerpf(cur, am, 1.0 - exp(-delta * 5.0))
	_frost_rect.set_meta("a", cur)
	_frost_rect.visible = cur > 0.02
	_frost.set_shader_parameter("amount", cur)
	# ألعاب نارية فوق القرية مع اقتراب النهاية
	if pl.lap >= TrackData.LAPS - 1 and pl.lap_prog() > TrackData.FINISH_S - 95.0:
		_fire_t -= delta
		if _fire_t <= 0.0:
			_fire_t = _rng.randf_range(0.35, 0.8)
			var p: CPUParticles3D = _fire[_rng.randi() % _fire.size()]
			if not p.emitting:
				var c := d.world(TrackData.FINISH_S + _rng.randf_range(12.0, 46.0), 0.0, d.base_h(TrackData.FINISH_S, 0.0))
				p.global_position = Vector3(c.x, d.road_y(TrackData.FINISH_S), c.z) + d.right_flat(TrackData.FINISH_S) * _rng.randf_range(-24.0, 24.0) + Vector3(0, _rng.randf_range(10.0, 19.0), 0)
				p.restart()
				p.emitting = true
				Snd.sfx("firework", -14.0, _rng.randf_range(0.85, 1.15))


func _spray_step(p: CPUParticles3D, r: Runner, d: TrackData, near: bool, on: bool) -> void:
	if near:
		var sd := -signf(r.lat_v) if absf(r.lat_v) > 1.0 else 0.0
		p.global_position = d.world(r.s - 0.5, r.x + sd * 0.45, r.y + 0.05)
		p.direction = (Vector3.UP * 0.9 + d.right(r.s) * sd * 1.3 - d.forward(r.s) * 0.4).normalized()
		p.initial_velocity_max = 2.6 + absf(r.lat_v) * 0.62
	if p.emitting != on:
		p.emitting = on


## أثر اللوح على الثلج: شريط أزرق محفور يتلاشى خلف المتزلج.
func _trail_step(t: Dictionary, r: Runner, d: TrackData, on: bool, near: bool) -> void:
	var pts: Array = t.pts
	var im: ImmediateMesh = t.m.mesh
	if not near:
		if not pts.is_empty():
			pts.clear()
			im.clear_surfaces()
		return
	var p := d.world(r.s, r.x, d.base_h(r.s, r.x) + 0.05)
	if pts.is_empty() or (pts[-1][0] as Vector3).distance_to(p) > 0.75:
		pts.append([p, d.right(r.s), on])
		if pts.size() > TRAIL:
			pts.pop_front()
	im.clear_surfaces()
	if pts.size() < 3:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _trail_mat)
	var n := pts.size()
	for i in range(n - 1):
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		if not a[2] or not b[2] or (a[0] as Vector3).distance_to(b[0]) > 4.0:
			continue
		var ka := float(i) / n
		var kb := float(i + 1) / n
		var q := [a[0] - a[1] * 0.17, a[0] + a[1] * 0.17, b[0] + b[1] * 0.17, b[0] - b[1] * 0.17]
		for v in [[0, ka], [1, ka], [2, kb], [0, ka], [2, kb], [3, kb]]:
			im.surface_set_color(Color(0.10, 0.27, 0.62, 0.55 * v[1]))
			im.surface_add_vertex(q[v[0]])
	im.surface_set_color(Color(0, 0, 0, 0))      # مثلث فارغ: السطح لا يكون خاليًا أبدًا
	for i in range(3):
		im.surface_add_vertex(pts[-1][0])
	im.surface_end()


func _avalanche(logic: RaceLogic, d: TrackData, ps: float) -> void:
	var a := logic.ava_s
	var show := a > float(SnowTrack.AVA[0]) - 40.0 and a < float(SnowTrack.AVA[1]) + 6.0 and absf(a - ps) < 130.0
	_cloud.visible = show
	_chunk.visible = show
	if not show:
		return
	var t := Time.get_ticks_msec() * 0.001
	var fade := smoothstep(float(SnowTrack.AVA[1]) + 6.0, float(SnowTrack.AVA[1]) - 16.0, a)
	for i in range(CLOUDS):
		var q: Array = _cs[i]
		var row := i % 3                            # أمامي منخفض، أوسط، خلفي شاهق
		var x := lerpf(-27.0, 27.0, (floorf(i / 3.0) + q[0]) / (CLOUDS / 3.0))
		var mid := smoothstep(3.5, 11.0, absf(x))      # الوسط مفتوح كي يرى اللاعب الطريق
		var sz: float = lerpf(1.3 + row * 0.5, 3.0 + row * 1.7, mid) * (0.75 + 0.5 * q[1])
		var s := clampf(a - row * 5.0 - q[2] * 4.0 + mid * 6.0 + sin(t * 1.6 + q[3]) * 1.2, 0.0, TrackData.LENGTH)
		var pos := SnowArt._p(d, s, x)
		if absf(x) > 11.0:
			pos.y = ValleyTerrain.sample(pos)
		pos.y += sz * (0.30 + 0.12 * sin(t * 3.0 + q[3])) + row * 0.8 * mid
		_cloud.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, 0.25 * sin(t + q[3])).scaled(Vector3(sz * 1.25, sz, sz)), pos))
		var cd := _cloud.multimesh.get_instance_custom_data(i)
		cd.r = lerpf(0.42, 0.96, mid) * fade
		_cloud.multimesh.set_instance_custom_data(i, cd)
	for i in range(CHUNKS):
		var k: Array = _ks[i]
		var x2 := lerpf(-17.0, 17.0, (i + k[0]) / CHUNKS)
		if absf(x2) < 2.2:
			x2 = signf(x2) * 3.2
		var u := fposmod(t * (0.8 + 0.5 * k[1]) + k[2], 1.0)
		var s2 := clampf(a + 2.0 + u * 7.0, 0.0, TrackData.LENGTH)
		var p2 := SnowArt._p(d, s2, x2)
		if absf(x2) > 11.0:
			p2.y = ValleyTerrain.sample(p2)
		p2.y += sin(u * PI) * (1.2 + 1.6 * k[1])
		_chunk.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(1, 0.3, 0.2).normalized(), -t * 7.0 + k[3]).scaled(Vector3.ONE * maxf((0.28 + 0.35 * k[1]) * fade, 0.01)), p2))
