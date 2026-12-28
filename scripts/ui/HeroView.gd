class_name HeroView
extends SubViewportContainer
## نافذة ثلاثية الأبعاد شفافة داخل الواجهة: تعرض مجسم الشخصية بزيّها (متجر، قائمة، منصة التتويج، جوائز).

var vp: SubViewport
var cam: Camera3D
var heroes: Array = []
var spin := 0.0                # دوران تلقائي (راديان/ث)
var drag := false              # التدوير بالإصبع
var units := 2.3               # ارتفاع المشهد بالمتر


func setup(r: Rect2, units_ := 2.3) -> HeroView:
	units = units_
	position = r.position
	size = r.size
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.size = Vector2i(r.size)
	vp.msaa_3d = Viewport.MSAA_2X if not Settings.slow else Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.80, 0.84, 1.0)
	e.ambient_light_energy = 0.42
	we.environment = e
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, PI - 0.55, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.97, 0.92)
	vp.add_child(sun)
	var back := DirectionalLight3D.new()      # ضوء خلفي سماوي يفصل الشخصية عن المشهد
	back.rotation = Vector3(-0.35, 0.75, 0)
	back.light_energy = 0.38
	back.light_color = Color(0.55, 0.80, 1.0)
	vp.add_child(back)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = units
	cam.position = Vector3(0, units * 0.5 - 0.10, -8)
	cam.rotation = Vector3(0, PI, 0)
	vp.add_child(cam)
	return self


## x بالمتر من الوسط (موجب = يمين الشاشة)، floor ارتفاع القدمين.
func add_hero(id: String, costume := 0, x := 0.0, floor_ := 0.0, scale_ := 1.0, yaw := 0.45) -> Foxy:
	var f := Foxy.create(true, id, costume)
	var hold := Node3D.new()
	hold.position = Vector3(-x, floor_, 0)
	hold.scale = Vector3.ONE * scale_
	hold.rotation.y = yaw
	hold.add_child(f)
	vp.add_child(hold)
	f.anim = Foxy.Anim.IDLE
	heroes.append(hold)
	if f is FoxyGLB and (f as FoxyGLB).face != null:
		var fc := (f as FoxyGLB).face
		fc.chatty = true
		fc.voiced = heroes.size() == 1
		if heroes.size() > 1 and is_instance_valid(_first):
			_first.voiced = false
		if fc.voiced:
			_first = fc
			fc.say.call_deferred("hi", -6.0)
	return f


var _first: CharFace


## يركض في مكانه كما في الصور المرسومة.
func run(f: Foxy, speed := 8.5) -> void:
	f.anim = Foxy.Anim.RUN
	f.run_speed = speed


## يقف ويؤدي حركته الخاصة ثم يعود للركض.
func emote(f: Foxy, sec := 2.6, back := true) -> void:
	f.anim = Foxy.Anim.IDLE
	if f.emote_id > 0 and sec == 2.6:
		sec = Extras.emote_len(f.emote_id)
	f.start_emote()
	if f is FoxyGLB and (f as FoxyGLB).face != null:
		(f as FoxyGLB).face.say("win" if randf() < 0.5 else "laugh", -4.0)
	var tw := f.create_tween()      # يموت مع المجسم إن بُدّل
	tw.tween_interval(sec)
	tw.tween_callback(func():
		f.stop_emote()
		if back:
			run(f))


## قطعة جوائز عند (x, y) بالمتر.
func add_prop(n: String, x := 0.0, y := 0.0, scale_ := 1.0, yaw := 0.0) -> Node3D:
	var hold := Node3D.new()
	hold.position = Vector3(-x, y, 0)
	hold.scale = Vector3.ONE * scale_
	hold.rotation = Vector3(0, yaw, 0)
	hold.add_child(CharMeshes.prop(n))
	vp.add_child(hold)
	return hold


var _stage: Array = []
var _road: MeshInstance3D


## مشهد الآثار: طريق تحت القدمين وكاميرا أعلى قليلًا بدل المنصة.
func road(on: bool, yaw := -1.25) -> void:
	for m in _stage:
		m.visible = not on
	if on and _road == null:
		_road = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.5, 14.0)
		_road.mesh = pm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("3036b8")
		_road.material_override = m
		_road.rotation.y = yaw
		_road.position.y = 0.19
		vp.add_child(_road)
	if _road:
		_road.visible = on
	cam.size = units * (1.16 if on else 1.0)
	cam.position = Vector3(0, units * 0.5 - 0.18 + (3.0 if on else 1.5), -8)
	cam.look_at(Vector3(0, units * 0.5 - (0.22 if on else 0.18), 0))


## منصة عرض: قرص بنفسجي بإطار ذهبي، والكاميرا تنظر من أعلى قليلًا.
func stage(r := 0.80) -> void:
	for d in [[r, 0.15, 0.0, Color("5a2ad0"), 0.0], [r * 0.90, 0.02, 0.15, Color("ffc83a"), 0.35], [r * 0.80, 0.02, 0.158, Color("8a5cff"), 0.15]]:
		var mi := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = d[0]
		cy.bottom_radius = float(d[0]) * 1.08 if d[2] == 0.0 else d[0]
		cy.height = d[1]
		cy.radial_segments = 48
		mi.mesh = cy
		var m := StandardMaterial3D.new()
		m.albedo_color = d[3]
		m.roughness = 0.35
		m.emission_enabled = float(d[4]) > 0.0
		m.emission = d[3]
		m.emission_energy_multiplier = d[4]
		mi.material_override = m
		mi.position.y = float(d[2]) + float(d[1]) * 0.5
		vp.add_child(mi)
		_stage.append(mi)
	cam.position = Vector3(0, units * 0.5 - 0.18 + 1.5, -8)
	cam.look_at(Vector3(0, units * 0.5 - 0.18, 0))


func clear() -> void:
	for h in heroes:
		h.queue_free()
	heroes.clear()


func foxy(i := 0) -> Foxy:
	return heroes[i].get_child(0) if i < heroes.size() else null


var _trail: TrailFx
var _tr_f: Foxy


## أثر خلف بطل يركض في مكانه: الأرض هي التي تتحرك.
func set_trail(f: Foxy, kind: int) -> void:
	if _trail:
		_trail.queue_free()
		_trail = null
	_tr_f = f
	_trail = TrailFx.make(kind)
	if _trail:
		vp.add_child(_trail)


func _process(delta: float) -> void:
	if _trail and is_instance_valid(_tr_f):
		var b := (_tr_f.get_parent() as Node3D).global_basis.orthonormalized()
		var on := _tr_f.anim == Foxy.Anim.RUN
		_trail.scroll(b.z * 5.0 * delta)
		_trail.tick(delta, _tr_f.global_position, b.x, on)
		_trail._p.direction = b.z + Vector3(0, 0.35, 0)
		_trail._p.initial_velocity_min = 2.0
		_trail._p.initial_velocity_max = 3.6
		_trail._p.spread = 16.0
	if spin != 0.0:
		for h in heroes:
			h.rotation.y += spin * delta


func _gui_input(ev: InputEvent) -> void:
	if drag and ev is InputEventScreenDrag or (ev is InputEventMouseMotion and drag and (ev.button_mask & 1)):
		for h in heroes:
			h.rotation.y += ev.relative.x * 0.012
		accept_event()
