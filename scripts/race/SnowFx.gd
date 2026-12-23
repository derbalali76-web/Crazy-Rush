class_name SnowFx
extends Node3D
## تأثيرات قمة الثلج: رذاذ الألواح، أثر التزلج، وجدار الانهيار الثلجي.

const PUFFS := 46
var _wall: MultiMeshInstance3D
var _puff: MultiMeshInstance3D   # سحابة ثلج ناعمة تغطي الكتل
var _spray: Array = []          # لكل متسابق
var _rng := RandomNumberGenerator.new()
var _seeds: Array = []
var _was_surf := false


func setup(logic: RaceLogic) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ValleyKit.mesh("s_ball")
	mm.instance_count = PUFFS
	_wall = MultiMeshInstance3D.new()
	_wall.multimesh = mm
	_wall.material_override = ValleyKit.mat("snow")
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall.visible = false
	add_child(_wall)
	var pm := MultiMesh.new()
	pm.transform_format = MultiMesh.TRANSFORM_3D
	pm.use_colors = true
	var q := AbilityFx.quad("soft", false)
	q.size = Vector2.ONE
	var qm: StandardMaterial3D = q.material.duplicate()
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.billboard_keep_scale = true
	qm.vertex_color_use_as_albedo = true
	q.material = qm
	pm.mesh = q
	pm.instance_count = PUFFS * 2
	_puff = MultiMeshInstance3D.new()
	_puff.multimesh = pm
	_puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puff.visible = false
	add_child(_puff)
	_rng.seed = 5
	for i in range(PUFFS):
		_seeds.append([_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf() * TAU])
	for i in range(logic.runners.size()):
		_spray.append(_make_spray(26 if i == logic.player else 14))


func _make_spray(n: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = 0.55
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 30.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 4.2
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.1
	var q := AbilityFx.quad("soft", false)
	q.size = Vector2(0.52, 0.52)
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.95))
	g.set_color(1, Color(0.8, 0.92, 1.0, 0.0))
	p.color_ramp = g
	add_child(p)
	return p


func update(_delta: float, logic: RaceLogic, d: TrackData, ps: float, playing: bool) -> void:
	for i in range(_spray.size()):
		var r := logic.runners[i]
		var p: CPUParticles3D = _spray[i]
		var near := absf(r.s - ps) < 45.0
		var on := playing and near and r.riding and r.is_grounded() and r.state != Runner.State.FALLING and r.speed > 6.0
		if near:
			var sd := -signf(r.lat_v) if absf(r.lat_v) > 1.0 else 0.0
			p.global_position = d.world(r.s - 0.5, r.x + sd * 0.45, r.y + 0.05)
			p.direction = (Vector3.UP * 0.9 + d.right(r.s) * sd * 1.1 - d.forward(r.s) * 0.4).normalized()
			p.initial_velocity_max = 2.6 + absf(r.lat_v) * 0.42
		if p.emitting != on:
			p.emitting = on
	# جدار الانهيار: كتل ثلج متدحرجة بعرض المنحدر
	var a := logic.ava_s
	var show := a > float(SnowTrack.AVA[0]) - 40.0 and a < float(SnowTrack.AVA[1]) + 6.0 and absf(a - ps) < 120.0
	_wall.visible = show
	_puff.visible = show
	if show:
		var t := Time.get_ticks_msec() * 0.001
		var fade := smoothstep(float(SnowTrack.AVA[1]) + 6.0, float(SnowTrack.AVA[1]) - 14.0, a)
		for i in range(PUFFS):
			var q: Array = _seeds[i]
			var x := lerpf(-24.0, 24.0, (float(i) + q[0]) / PUFFS)
			# يمر حول المتسابقين: الوسط أخفض كي لا يغطي الشاشة
			var mid := smoothstep(4.0, 10.0, absf(x))
			var sz: float = lerpf(0.45, 2.1, mid) * (0.7 + 0.6 * q[1]) * fade
			var s := clampf(a - q[2] * 9.0 + 2.0 * sin(t * 2.0 + q[3]) + mid * 5.0, 0.0, TrackData.LENGTH)
			var hop := absf(sin(t * (3.0 + 2.0 * q[1]) + q[3])) * lerpf(0.5, 1.6, mid)
			var pos := SnowArt._p(d, s, x)
			if absf(x) > 11.0:
				pos.y = ValleyTerrain.sample(pos)
			_wall.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(1, 0, 0.3).normalized(), t * 4.0 + q[3]).scaled(Vector3.ONE * maxf(sz, 0.01)), pos + Vector3(0, sz * 0.5 + hop, 0)))
			for j in range(2):
				var ps2 := clampf(s - 3.0 + 5.0 * j, 0.0, TrackData.LENGTH)
				var pp := SnowArt._p(d, ps2, x + sin(t + q[3]) * 1.5)
				if absf(x) > 11.0:
					pp.y = ValleyTerrain.sample(pp)
				var w := maxf(sz * (3.6 + 1.2 * sin(t * 1.7 + q[3] + j)), 0.01)
				_puff.multimesh.set_instance_transform(i * 2 + j, Transform3D(Basis.from_scale(Vector3.ONE * w), pp + Vector3(0, w * 0.32 + 0.5 * j, 0)))
				_puff.multimesh.set_instance_color(i * 2 + j, Color(0.86 + 0.12 * j, 0.93 + 0.06 * j, 1.0, lerpf(0.30, 0.75, mid) * fade))
