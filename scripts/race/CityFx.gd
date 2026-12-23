class_name CityFx
extends Node3D
## تأثيرات المدينة: أجنحة نفاثة على ظهور المتسابقين ولهبها، وصوت الطيران والأنبوب.

var _packs: Array = []
var _jets: Array = []
var _k: Array = []
var _wind: AudioStreamPlayer
var _view: TrackView


func setup(logic: RaceLogic, view: TrackView, race: Race) -> void:
	_view = view
	for i in range(logic.runners.size()):
		var h := Node3D.new()
		h.visible = false
		race._foxy_of(i).body.add_child(h)
		ValleyKit.node("c_wing", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 1.15), Vector3.ZERO), h, "city", false)
		_packs.append(h)
		_k.append(0.0)
		var p := CPUParticles3D.new()
		p.amount = 22 if i == logic.player else 12
		p.lifetime = 0.32
		p.local_coords = false
		p.emitting = false
		p.spread = 9.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 5.0
		p.gravity = Vector3.ZERO
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.1
		var q := AbilityFx.quad("soft", true)
		q.size = Vector2(0.42, 0.42)
		p.mesh = q
		var g := Gradient.new()
		g.set_color(0, Color(0.75, 1.0, 1.0, 0.9))
		g.set_color(1, Color(0.15, 0.35, 1.0, 0.0))
		p.color_ramp = g
		add_child(p)
		_jets.append(p)
	_wind = AudioStreamPlayer.new()
	_wind.bus = "SFX"
	_wind.stream = load("res://assets/audio/s_jet.ogg")
	if _wind.stream is AudioStreamOggVorbis:
		_wind.stream.loop = true
	_wind.volume_db = -60.0
	add_child(_wind)


func update(delta: float, logic: RaceLogic, d: TrackData, ps: float, playing: bool, race: Race) -> void:
	for i in range(_packs.size()):
		var r := logic.runners[i]
		var f := race._foxy_of(i)
		# تظهر الأجنحة قبل منصة الإقلاع بقليل وتُطوى بعد الهبوط
		var want := 0.0
		for w in d.wings:
			if r.s > float(w[0]) - 9.0 and r.s < float(w[1]) + 4.0:
				want = 1.0
		_k[i] = move_toward(_k[i], want, delta * 4.0)
		var h: Node3D = _packs[i]
		h.visible = _k[i] > 0.02 and f.visible
		if h.visible:
			var kk: float = _k[i]
			h.transform = Transform3D(Basis(Vector3.BACK, sin(r.time * 9.0) * 0.05).scaled(Vector3(lerpf(0.15, 1.0, kk), lerpf(0.5, 1.0, kk), 1.0)), Vector3(0, 1.02, 0.30))
		var j: CPUParticles3D = _jets[i]
		var on: bool = r.winging and h.visible
		if j.emitting != on:
			j.emitting = on
		if on:
			j.global_position = h.global_transform * Vector3(0, -0.42, 0.0)
			j.direction = (h.global_basis.y * -1.0).normalized()
	var pl := logic.runners[logic.player]
	var v := -60.0
	if playing and pl.winging:
		v = -11.0
	elif playing and pl.s < TrackData.BR and d.curl(pl.s) > 0.05:
		v = -19.0
	_wind.volume_db = lerpf(_wind.volume_db, v, 1.0 - exp(-delta * 9.0))
	_wind.pitch_scale = clampf(0.8 + pl.speed / 60.0 + clampf(pl.vy * 0.02, -0.15, 0.2), 0.7, 1.5)
	if _wind.volume_db > -46.0 and not _wind.playing:
		_wind.play()
	elif _wind.volume_db < -52.0 and _wind.playing:
		_wind.stop()
