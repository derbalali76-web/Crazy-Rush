class_name DesertFx
extends Node3D
## تأثيرات الصحراء: نعامات تحت المتسابقين بأرجل تجري، غبار، وصوت خطواتها.

var _os: Array = []
var _dust: Array = []
var _ph: Array = []
var _k: Array = []
var _run: AudioStreamPlayer


func setup(logic: RaceLogic) -> void:
	for i in range(logic.runners.size()):
		var h := Node3D.new()
		h.visible = false
		add_child(h)
		var b := Node3D.new()
		b.rotation.y = PI
		h.add_child(b)
		ValleyKit.node("d_os_body", Transform3D.IDENTITY, b, "sand_leaf")
		var nk := ValleyKit.node("d_os_neck", Transform3D(Basis(), Vector3(0, 0.36, 0.52)), b, "sand_leaf")
		var legs := []
		for sd in [-1.0, 1.0]:
			var th := ValleyKit.node("d_os_thigh", Transform3D(Basis(), Vector3(sd * 0.22, 0.0, 0.05)), b, "sand_leaf")
			var sn := ValleyKit.node("d_os_shin", Transform3D(Basis(), Vector3(0, -0.60, 0)), th, "sand_leaf")
			legs.append([th, sn])
		_os.append({"root": h, "b": b, "neck": nk, "legs": legs})
		_ph.append(float(i))
		_k.append(0.0)
		var p := CPUParticles3D.new()
		p.amount = 14 if i == logic.player else 8
		p.lifetime = 0.6
		p.local_coords = false
		p.emitting = false
		p.direction = Vector3.UP
		p.spread = 50.0
		p.initial_velocity_min = 0.6
		p.initial_velocity_max = 2.0
		p.gravity = Vector3(0, 0.6, 0)
		var q := AbilityFx.quad("soft", false)
		q.size = Vector2.ONE * 0.9
		p.mesh = q
		var g := Gradient.new()
		g.set_color(0, Color(0.95, 0.74, 0.46, 0.55))
		g.set_color(1, Color(0.95, 0.78, 0.52, 0.0))
		p.color_ramp = g
		add_child(p)
		_dust.append(p)
	_run = AudioStreamPlayer.new()
	_run.bus = "SFX"
	_run.stream = load("res://assets/audio/s_hoof.ogg")
	if _run.stream is AudioStreamOggVorbis:
		_run.stream.loop = true
	_run.volume_db = -60.0
	add_child(_run)


func update(delta: float, logic: RaceLogic, d: TrackData, ps: float, playing: bool, race: Race) -> void:
	for i in range(_os.size()):
		var r := logic.runners[i]
		var o: Dictionary = _os[i]
		var root: Node3D = o.root
		var near := absf(r.s - ps) < 80.0
		(o.b as Node3D).visible = race._foxy_of(i).body.visible      # تومض مع راكبها
		_k[i] = move_toward(_k[i], 1.0 if r.mounted and r.state != Runner.State.FALLING else 0.0, delta * 5.0)
		root.visible = near and _k[i] > 0.05 and race._foxy_of(i).visible
		var dp: CPUParticles3D = _dust[i]
		var emit := root.visible and r.is_grounded() and r.speed > 6.0
		if dp.emitting != emit:
			dp.emitting = emit
		if not root.visible:
			continue
		var air := not r.is_grounded()
		_ph[i] = float(_ph[i]) + delta * (r.speed * 0.98 if not air else 7.0)
		var ph: float = _ph[i]
		var fr := d.frame(r.s)
		var bob := 0.07 * sin(ph * 2.0) if not air else 0.0
		var hip := 1.28 + bob - (0.30 if r.state == Runner.State.SLIDE else 0.0)
		var pitch := clampf(r.vy * 0.03, -0.3, 0.35) if air else 0.03 * sin(ph * 2.0 + 0.6)
		var b := fr.basis * Basis(Vector3.BACK, -clampf(r.lat_v / Runner.MAX_LAT, -1.0, 1.0) * 0.20) * Basis(Vector3.RIGHT, pitch)
		root.global_transform = Transform3D(b.scaled(Vector3.ONE * lerpf(0.3, 1.0, _k[i])), d.world(r.s, r.x, r.y) + fr.basis.y * hip * float(_k[i]))
		dp.global_position = d.world(r.s - 0.4, r.x, r.y + 0.15)
		var nk: Node3D = o.neck
		nk.rotation.x = (0.95 if r.state == Runner.State.SLIDE else 0.0) + 0.14 * sin(ph * 2.0 + 1.2) + (0.25 if air else 0.10)
		for j in range(2):
			var a := ph + PI * j
			var th: Node3D = o.legs[j][0]
			var sn: Node3D = o.legs[j][1]
			if air:
				th.rotation.x = -0.75 if j == 0 else 0.45
				sn.rotation.x = 1.0 if j == 0 else 0.5
			else:
				th.rotation.x = -0.85 * sin(a) - 0.12
				sn.rotation.x = 0.25 + 1.25 * maxf(0.0, cos(a))
	var pl := logic.runners[logic.player]
	var v := -9.0 if playing and pl.mounted and pl.is_grounded() and pl.state != Runner.State.STUMBLE else -60.0
	_run.volume_db = lerpf(_run.volume_db, v, 1.0 - exp(-delta * 12.0))
	_run.pitch_scale = clampf(pl.speed / 17.0, 0.6, 1.4)
	if _run.volume_db > -46.0 and not _run.playing:
		_run.play()
	elif _run.volume_db < -52.0 and _run.playing:
		_run.stop()
