class_name VolcFx
extends Node3D
## تأثيرات البركان: عربات المنجم وشررها، لهب من لُسع، سقوط الحجارة، وهزات الانفجار مع كل لفة.

var _carts: Array = []
var _sparks: Array = []
var _burn: Array = []
var _boom: Array = []
var _bi := 0
var _roll: AudioStreamPlayer
var _quake := 6.0
var lap := 0


func setup(logic: RaceLogic, view: TrackView) -> void:
	for i in range(logic.runners.size()):
		var c := ValleyKit.node("v_cart", Transform3D.IDENTITY, self, "volc")
		c.visible = false
		_carts.append(c)
		_sparks.append(_emitter(22 if i == logic.player else 10, 0.35, Color(1.0, 0.86, 0.40), Color(1.0, 0.35, 0.05), "star", 0.16, 3.0, 7.0, -12.0, 34.0))
		_burn.append(_emitter(18, 0.6, Color(1.0, 0.75, 0.25), Color(0.35, 0.2, 0.25), "soft", 0.6, 0.6, 1.8, 2.2, 30.0))
	for i in range(4):
		var b := _emitter(44, 0.85, Color(1.0, 0.80, 0.35), Color(0.45, 0.12, 0.10), "soft", 0.75, 3.0, 9.0, -9.0, 75.0)
		b.one_shot = true
		b.explosiveness = 0.95
		_boom.append(b)
	_roll = AudioStreamPlayer.new()
	_roll.bus = "SFX"
	_roll.stream = load("res://assets/audio/s_cart.ogg")
	if _roll.stream is AudioStreamOggVorbis:
		_roll.stream.loop = true
	_roll.volume_db = -60.0
	add_child(_roll)
	view.meteor_hit.connect(_on_meteor)


func _emitter(n: int, life: float, a: Color, b: Color, tex: String, size: float, v0: float, v1: float, g: float, spread: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n if Settings.quality != Settings.Quality.LOW else maxi(n / 2, 4)
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.gravity = Vector3(0, g, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var q := AbilityFx.quad(tex, true)
	q.size = Vector2.ONE * size
	p.mesh = q
	var gr := Gradient.new()
	gr.set_color(0, a)
	gr.set_color(1, Color(b, 0.0))
	p.color_ramp = gr
	add_child(p)
	return p


func _on_meteor(pos: Vector3, s: float) -> void:
	if absf(s - _ps) > 70.0:
		return
	var b: CPUParticles3D = _boom[_bi % _boom.size()]
	_bi += 1
	b.global_position = pos + Vector3(0, 0.3, 0)
	b.restart()
	b.emitting = true
	Snd.sfx("meteor", -4.0 - absf(s - _ps) * 0.28)


var _ps := 0.0


func update(delta: float, logic: RaceLogic, d: TrackData, ps: float, playing: bool, race: Race) -> void:
	_ps = ps
	var pl := logic.runners[logic.player]
	for i in range(_carts.size()):
		var r := logic.runners[i]
		var near := absf(r.s - ps) < 80.0
		var on := near and r.carting and r.state != Runner.State.FALLING
		var c: MeshInstance3D = _carts[i]
		c.visible = on and race._foxy_of(i).visible
		var sp: CPUParticles3D = _sparks[i]
		if on:
			var fr := d.frame(r.s)
			var tilt := clampf(-r.lat_v * 0.030, -0.42, 0.42)
			var hop := sin(clampf(r.t_hop / Runner.CART_HOP, 0.0, 1.0) * PI) * 0.45
			var bump := 0.02 * sin(r.s * 2.6) if r.is_grounded() else 0.0
			fr.origin = d.world(r.s, r.x, r.y + hop + bump)
			var pitch := clampf(r.vy * 0.028, -0.30, 0.30) if not r.is_grounded() else 0.0
			c.global_transform = Transform3D(fr.basis * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, pitch), fr.origin)
			sp.global_position = d.world(r.s - 0.6, r.x + 0.7 * signf(d.curve_at(r.s)), r.y + 0.1)
			sp.direction = (Vector3.UP * 0.6 - d.forward(r.s) * 1.2).normalized()
		var spk := on and r.is_grounded() and (absf(d.curve_at(r.s)) > 0.016 or absf(r.lat_v) > 3.0 or r.t_boost > 0.0)
		if sp.emitting != spk:
			sp.emitting = spk
		var bn: CPUParticles3D = _burn[i]
		var hot := near and (r.t_slow > 0.0 and r.t_invuln > 0.0 and r.state != Runner.State.STUMBLE and not d.floods.is_empty() and VolcTrack.u(r.s) < 130.0)
		if near:
			bn.global_position = d.world(r.s - 0.3, r.x, r.y + 0.7)
		if bn.emitting != hot:
			bn.emitting = hot
	var v := -60.0
	if playing and pl.carting and pl.is_grounded() and pl.state != Runner.State.FALLING:
		v = -13.0 + clampf(pl.speed - 14.0, 0.0, 8.0) * 0.5
	_roll.volume_db = lerpf(_roll.volume_db, v, 1.0 - exp(-delta * 12.0))
	_roll.pitch_scale = clampf(0.55 + pl.speed / 38.0, 0.6, 1.5)
	if _roll.volume_db > -46.0 and not _roll.playing:
		_roll.play()
	elif _roll.volume_db < -52.0 and _roll.playing:
		_roll.stop()
	if not playing:
		return
	# لفة جديدة: البركان يغضب أكثر
	var lp := mini(VolcTrack.lap(pl.lap_prog() - 26.0 + 0.001), VolcTrack.LAPS - 1) if pl.lap_prog() > 26.0 else 0
	if lp != lap:
		lap = lp
		if lap > 0:      # العودة إلى الهدوء يعلنها السباق عند اللفة الجديدة
			race.on_lap(lap)
	if lap > 0:
		_quake -= delta
		if _quake <= 0.0:
			_quake = randf_range(9.0, 14.0) if lap == 1 else randf_range(5.0, 8.0)
			race._shake = maxf(race._shake, 0.30 if lap == 1 else 0.45)
			Snd.sfx("rumble", -9.0 if lap == 1 else -4.0, randf_range(0.8, 1.1))
			race._buzz(40)
