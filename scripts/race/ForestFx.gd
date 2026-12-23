class_name ForestFx
extends Node3D
## تأثيرات الغابة: قوارب الورق، حبل الكرمة في اليد، نبضة القبعات، درب اليراعات، ويراعات الجو.

const TRAIL_N := 34
var _boats: Array = []
var _tp := {}
var _wake: Array = []
var _ropes: Array = []
var _k: Array = []
var _yaw: Array = []
var _trail: MultiMeshInstance3D
var _air: CPUParticles3D
var _river: AudioStreamPlayer
var _spark: CPUParticles3D


func setup(logic: RaceLogic) -> void:
	var rope := CylinderMesh.new()
	rope.top_radius = 0.075
	rope.bottom_radius = 0.075
	rope.height = 1.0
	rope.radial_segments = 6
	rope.rings = 1
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color("3f8f4a")
	for i in range(logic.runners.size()):
		var b := ValleyKit.node("f_boat", Transform3D.IDENTITY, self, "forest_boat")
		b.visible = false
		_boats.append(b)
		_k.append(0.0)
		_yaw.append(0.0)
		var r := MeshInstance3D.new()
		r.mesh = rope
		r.material_override = rm
		r.visible = false
		add_child(r)
		_ropes.append(r)
		var p := _parts(14 if i == logic.player else 8, 0.7, Color(0.85, 1.0, 1.0, 0.75), 0.55)
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 2.6
		p.gravity = Vector3(0, -5, 0)
		_wake.append(p)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = TRAIL_N * 2
	_trail = MultiMeshInstance3D.new()
	_trail.multimesh = mm
	_trail.material_override = SnowArt._glow_mat("ff", Color(0.90, 1.0, 0.35, 0.95), true)
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.extra_cull_margin = 500.0
	add_child(_trail)
	_air = _parts(46, 5.0, Color(0.85, 1.0, 0.45, 0.9), 0.17)
	_air.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_air.emission_box_extents = Vector3(13, 3.5, 16)
	_air.initial_velocity_min = 0.2
	_air.initial_velocity_max = 0.8
	_air.gravity = Vector3(0, 0.05, 0)
	_air.spread = 180.0
	_air.emitting = true
	_spark = _parts(20, 0.5, Color(1.0, 0.95, 0.4, 0.95), 0.3)
	_river = AudioStreamPlayer.new()
	_river.bus = "SFX"
	_river.stream = load("res://assets/audio/s_river.ogg")
	if _river.stream is AudioStreamOggVorbis:
		_river.stream.loop = true
	_river.volume_db = -60.0
	add_child(_river)


func _parts(n: int, life: float, c: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 55.0
	p.gravity = Vector3.ZERO
	var q := AbilityFx.quad("soft", true)
	q.size = Vector2.ONE * size
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(c.r, c.g, c.b, 0.0))
	g.set_color(1, Color(c.r, c.g, c.b, 0.0))
	g.add_point(0.2, c)
	g.add_point(0.65, c)
	p.color_ramp = g
	add_child(p)
	return p


func update(delta: float, logic: RaceLogic, d: TrackData, ps: float, playing: bool, race: Race) -> void:
	for i in range(_boats.size()):
		var r := logic.runners[i]
		var fx := race._foxy_of(i)
		var near := absf(r.s - ps) < 90.0 and fx.visible
		_k[i] = move_toward(_k[i], 1.0 if r.boating and r.state != Runner.State.FALLING else 0.0, delta * 6.0)
		var bt: Node3D = _boats[i]
		bt.visible = near and _k[i] > 0.05 and fx.body.visible
		var wk: CPUParticles3D = _wake[i]
		var em := bt.visible and r.is_grounded() and r.speed > 6.0
		if wk.emitting != em:
			wk.emitting = em
		if bt.visible:
			var fr := d.frame(r.s)
			var spin := 0.0
			if r._whirl_cd > 0.45:
				spin = TAU * smoothstep(1.2, 0.45, r._whirl_cd)
			_yaw[i] = lerpf(_yaw[i], clampf(r.lat_v / 9.0, -1.0, 1.0), 1.0 - exp(-delta * 7.0))
			var t := r.time * 5.0 + i
			var b := fr.basis * Basis(Vector3.UP, -float(_yaw[i]) * 0.42 + spin) * Basis(Vector3.BACK, -float(_yaw[i]) * 0.24 + 0.05 * sin(t)) * Basis(Vector3.RIGHT, 0.05 * sin(t * 0.7) + (0.22 if not r.is_grounded() else 0.0))
			bt.global_transform = Transform3D(b * Basis(Vector3.UP, PI) * Basis.from_scale(Vector3.ONE * 1.18 * float(_k[i])), d.world(r.s, r.x, r.y) + Vector3.UP * (0.03 + 0.04 * sin(t)))
			wk.global_position = d.world(r.s - 1.4, r.x, r.y + 0.1)
		var rp: MeshInstance3D = _ropes[i]
		rp.visible = near and r.swing >= 0
		if rp.visible:
			var a := ForestArt.anchor(d, d.swings[r.swing], r.swing_x)
			var h := d.world(r.s, r.x, r.y) + Vector3.UP * 0.55
			var dir := (a - h).normalized()
			var sd := dir.cross(Vector3.RIGHT).normalized()
			rp.global_transform = Transform3D(Basis(sd.cross(dir).normalized(), dir * a.distance_to(h), sd).orthonormalized() * Basis.from_scale(Vector3(1, a.distance_to(h), 1)), (a + h) * 0.5)
	# درب اليراعات أمام اللاعب
	var mm := _trail.multimesh
	var n := 0
	var pl := logic.runners[logic.player]
	if pl.s < TrackData.BR:
		for q in d.trails:
			if ps > float(q[1]) + 4.0 or ps < float(q[0]) - 75.0:
				continue
			var s := maxf(floorf((ps - 3.0) / 1.9) * 1.9, float(q[0]))
			while s < float(q[1]) and s < ps + 62.0 and n < mm.instance_count:
				var key := int(s * 10.0)
				if not _tp.has(key):
					var x := ForestTrack.trail_x(q, s)
					_tp[key] = d.world(s, x, d.deck_h(s, x) + 0.55) if d.solid_at(s, 0.0) else Vector3.INF
				var bp: Vector3 = _tp[key]
				if bp != Vector3.INF:
					var t2 := pl.time * 2.2 + s
					bp += Vector3(0.28 * sin(t2 * 1.3), 0.25 * sin(t2), 0.28 * cos(t2 * 1.1))
					mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * (0.62 + 0.16 * sin(t2 * 2.7))), bp))
					n += 1
				s += 1.9
	mm.visible_instance_count = n
	_air.global_position = d.world(maxf(ps, 0.0), 0.0, d.deck_h(maxf(ps, 0.0), 0.0)) + d.forward(maxf(ps, 0.0)) * 13.0 + Vector3.UP * 3.0
	_spark.global_position = d.world(pl.s, pl.x, pl.y + 0.6)
	var on := pl.glow > 0.35 and playing
	if _spark.emitting != on:
		_spark.emitting = on
	var v := -13.0 if playing and pl.boating else -60.0
	_river.volume_db = lerpf(_river.volume_db, v, 1.0 - exp(-delta * 7.0))
	if _river.volume_db > -46.0 and not _river.playing:
		_river.play()
	elif _river.volume_db < -54.0 and _river.playing:
		_river.stop()


## نبضة القبعة التي داسها المتسابق.
static func squash(view: TrackView, r: Runner) -> void:
	for q in view.meteors:
		if q.has("cap") and absf(float(q.row.s) - r.s) < 3.0 and absf(ForestTrack.cap_x(q.row, q.i, r.time) - r.x) < 2.4:
			q.sq = 1.0
