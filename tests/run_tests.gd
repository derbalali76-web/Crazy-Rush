extends Node
## اختبارات بلا رسوميات: godot --headless --path . res://tests/run_tests.tscn

var root: Window:
	get: return get_tree().root

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  ", msg)
	else:
		print("FAIL  ", msg)
		fails += 1


func get_root() -> Window:
	return get_tree().root


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	RaceLogic.ai_parry = false
	Loc.set_lang("ar")
	test_meshes()
	test_missions()
	test_ranking()
	test_run_forward()
	test_jump()
	test_slide()
	test_full_race_survives()
	test_track_consistency()
	test_race8()
	test_direct_strike()
	test_grid_and_punch_fixes()
	test_branch_track()
	test_waterfall_track()
	test_valley_track()
	_test_routes()
	_test_route_swipe()
	test_snow_track()
	_test_routes(5)
	_test_route_swipe(5)
	test_volcano_track()
	test_city_track()
	test_desert_track()
	test_forest_track()
	test_hits_after_drops()
	_test_routes(9)
	_test_route_swipe(9)
	_test_routes(8)
	_test_routes(7)
	_test_route_swipe(7)
	_test_routes(6)
	_test_route_swipe(6)
	for lay in [4, 5, 6, 7, 8, 9]:
		test_lanes(lay)
		test_rescue_and_boxes(lay)
	test_gorge_rescue()
	test_lane_gestures()
	test_pace()
	test_laps()
	test_punch_clash()
	test_no_instant_counter()
	test_assist()
	test_hold_control()
	test_no_clipping()
	test_six()
	test_lean_engine()
	test_voices()
	test_ghost_run()
	test_day_time()
	test_faces()
	test_camera()
	test_chaser()
	test_smooth_forks()
	test_endless_tweens()
	await test_legends()
	test_late_switch()
	test_haptics()
	test_swing_blocks()
	test_net_logic()
	test_web_room()
	test_elim()
	test_elim_net()
	test_step_down()
	test_cups_and_challenges()
	test_difficulty()
	_test_items()
	test_item_balance()
	test_abilities()
	test_prop_clearance()
	await test_foxy_clips()
	await test_foxy_glb()
	await test_effects()
	test_apart()
	await test_replay()
	await test_rewards_and_costumes()
	test_upgrades()
	test_adventure()
	print("RESULT fails=", fails)
	get_tree().quit(1 if fails > 0 else 0)


func test_meshes() -> void:
	for key in ["board", "stringer", "post", "palm_a", "palm_b"]:
		var m := TrackProtos.get_mesh(key)
		check(m != null and m.get_surface_count() > 0, "mesh proto '%s' builds" % key)
	var f := Foxy.new()
	f.build(true)
	check(f.get_child_count() > 0, "Foxy builds")
	f.free()


func _new_runner() -> Runner:
	var r := Runner.new(TrackData.new())
	r.start_race()
	return r


func test_run_forward() -> void:
	var r := _new_runner()
	for i in range(240):
		r.step(1.0 / 120.0)
	check(r.s > TrackData.START_S + 15.0, "runner auto-runs forward (s=%.1f)" % r.s)
	r.input.steer = 1.0
	for i in range(120):
		r.step(1.0 / 120.0)
	check(r.x > 0.5, "steering right moves x (x=%.2f)" % r.x)
	check(absf(r.x) <= TrackData.HALF_W + 0.01, "x stays within track")


func test_jump() -> void:
	var r := _new_runner()
	for i in range(60):
		r.step(1.0 / 120.0)
	r.input.jump = true
	var peak := 0.0
	var landed := false
	for i in range(240):
		r.step(1.0 / 120.0)
		peak = maxf(peak, r.y)
		if i > 20 and r.state == Runner.State.RUN:
			landed = true
			break
	check(peak > 1.5, "jump rises (peak=%.2f)" % peak)
	check(landed, "jump lands back to RUN")


func test_slide() -> void:
	var r := _new_runner()
	for i in range(60):
		r.step(1.0 / 120.0)
	r.input.slide = true
	r.step(1.0 / 120.0)
	check(r.state == Runner.State.SLIDE, "slide enters SLIDE")
	for i in range(150):
		r.step(1.0 / 120.0)
	check(r.state != Runner.State.SLIDE, "slide ends")


func test_full_race_survives() -> void:
	var r := _new_runner()
	var t := 0
	while r.state != Runner.State.FINISHED and t < 120 * 400:
		r.input.steer = 0.0
		# روبوت بسيط يستجيب لكل نوع عائق وللحفر
		if not r.track.pit_at(r.s + 2.2, r.x).is_empty():
			r.input.jump = true
		for o in r.track.obstacles:
			var d: float = o.s0 - r.s
			if not o.alive or d < 0.0 or d > 3.0 or o.type == "hammer":
				continue
			if r.x < o.x0 - 0.5 or r.x > o.x1 + 0.5:
				continue
			match o.type:
				"log": if d < 2.2: r.input.jump = true
				"vine": if d < 2.4: r.input.slide = true
				"crate": if d < 1.6: r.input.punch = true
		r.step(1.0 / 120.0)
		t += 1
	check(r.state == Runner.State.FINISHED, "bot reaches finish line (t=%.1fs, s=%.0f, falls=%d, stumbles=%d)" % [r.time, r.s, r.falls, r.stumbles])


func test_track_consistency() -> void:
	var d := TrackData.new()
	var ok := true
	for i in range(0, 1000, 5):
		var s := float(i)
		if not d.center(s).is_finite() or not d.forward(s).is_finite():
			ok = false
	check(ok, "track frame finite along entire length")
	check(d.solid_at(0.0, 0.0), "start area is solid")


func test_race8() -> void:
	var pr := Runner.new(TrackData.new())
	var logic := RaceLogic.new(pr, 3, 99)
	check(logic.runners.size() == RaceLogic.RACERS, "all racers in the race")
	var hit_box := [0]
	logic.racer_hit.connect(func(_v, _a): hit_box[0] += 1)
	logic.start()
	# اللاعب نفسه يُدار بنفس الذكاء الآلي لاختبار السباق كاملًا
	var pai := RacerAI.new(0.9, 0.5, 7)
	var t := 0
	var done := 0
	while t < 120 * 300:
		pai.update(1.0 / 120.0, pr, logic.runners)
		logic.step(1.0 / 120.0)
		t += 1
		done = 0
		for r in logic.runners:
			if r.state == Runner.State.FINISHED:
				done += 1
		if done == RaceLogic.RACERS:
			break
	check(done >= RaceLogic.RACERS - 1, "at least 7/8 racers finish within 300s (finished=%d, t=%.0fs)" % [done, float(t) / 120.0])
	var order := logic.standings()
	check(order.size() == RaceLogic.RACERS and order[0] != order[1], "standings produced; winner idx=%d" % order[0])
	var hits: int = hit_box[0]
	check(hits > 0, "rival punches land during the race (hits=%d)" % hits)
	var total_hit := 0
	for r in logic.runners:
		total_hit += r.times_hit
	check(total_hit == hits, "hit count consistent")
	# حماية: الضربة الثانية مباشرة لا تؤثر
	var a := Runner.new(TrackData.new())
	var v := Runner.new(TrackData.new())
	a.start_race()
	v.start_race()
	check(v.take_hit(), "first hit lands")
	check(not v.take_hit(), "victim is protected right after a hit")
	test_knockdown()


## الضربة تُسقط، والساقط ينهض ويكمل، ومن يقفز فوقه ينال دفعة، ولكمة القافز ركلة أبعد.
func test_knockdown() -> void:
	var r := _new_runner()
	for i in range(240):
		r.step(1.0 / 120.0)
	var s0 := r.s
	var tw := _new_runner()
	for i in range(240):
		tw.step(1.0 / 120.0)
	check(r.take_hit() and r.is_down(), "a hit knocks the runner down")
	var t := 0.0
	while r.state == Runner.State.STUMBLE and t < 3.0:
		r.step(1.0 / 120.0)
		tw.step(1.0 / 120.0)
		t += 1.0 / 120.0
	check(absf(t - Runner.DOWN_TIME) < 0.05 and not r.is_down() and r.is_invulnerable(), "he gets up after %.2f s and is protected" % t)
	check(r.s - s0 > 3.0 and tw.s - r.s < 16.0, "he rolls on (%.1f m) and loses %.1f m" % [r.s - s0, tw.s - r.s])
	r.ability = "bombo"
	r.t_invuln = 0.0
	check(r.take_hit() and not r.is_down(), "bombo is too heavy to fall")
	var k := _new_runner()
	for i in range(120):
		k.step(1.0 / 120.0)
	k._punch_now()
	check(not k.kicking and k.punch_range() == Runner.PUNCH_RANGE, "a punch on the ground is a punch")
	k.t_punch = -1.0
	k.input.jump = true
	for i in range(30):
		k.step(1.0 / 120.0)
	k._punch_now()
	check(k.kicking and k.punch_range() > Runner.PUNCH_RANGE, "a punch in the air is a kick")
	var lg := RaceLogic.new(Runner.new(TrackData.new()), 0, 5)
	var a: Runner = lg.runners[0]
	var b: Runner = lg.runners[1]
	b.start_race()
	a.start_race()
	b.take_hit()
	a.s = b.s
	a.x = b.x
	a.y = b.y + 1.2
	a.state = Runner.State.AIR
	a._grounded = false
	a.t_boost = 0.0
	lg._leap_over()
	check(a.t_boost > 0.0, "jumping over a fallen rival gives a small boost")


func test_direct_strike() -> void:
	var pr := Runner.new(TrackData.new())
	var logic := RaceLogic.new(pr, 0, 5)
	logic.start()
	for r in logic.runners:
		r.s = 100.0
		r.x = -5.0 + 0.0
	logic.runners[0].x = 0.0
	logic.runners[1].x = 0.3
	logic.runners[1].s = 102.5   # واقف: الضارب يقطع ~2 م قبل وصول القبضة
	for i in range(2, RaceLogic.RACERS):
		logic.runners[i].x = 5.0
		logic.runners[i].s = 300.0 + 10.0 * i
	logic.runners[0].input.punch = true
	for i in range(60):
		logic.runners[0].step(1.0 / 120.0)
	check(logic.runners[1].times_hit == 1, "punch hits rival in front (times_hit=%d)" % logic.runners[1].times_hit)
	check(logic.runners[0].t_punch_cd > 1.5 or logic.runners[0].rival_hits == 1, "rival hit sets longer cooldown")
	check(logic.runners[1].is_invulnerable(), "victim gets short protection")


func test_foxy_clips() -> void:
	var f := Foxy.new()
	f.build(true)
	root.add_child(f)
	await get_tree().process_frame
	check(f.player != null and f.player.get_animation_list().size() == 9, "9 baked clips in AnimationPlayer")
	check(f.tree != null and f.tree.tree_root is AnimationNodeStateMachine, "AnimationTree state machine exists")
	# جري: يجب أن تتحرك الساق وتنتقل الحالة إلى run
	f.anim = Foxy.Anim.RUN
	f.run_speed = 13.0
	var lo := 99.0
	var hi := -99.0
	for i in range(120):
		f._process(1.0 / 60.0)
		lo = minf(lo, f.leg_l.rotation.x)
		hi = maxf(hi, f.leg_l.rotation.x)
	check(f._cur_state == "run", "state machine reaches run")
	check(hi - lo > 1.2, "run clip swings the leg (range=%.2f)" % (hi - lo))
	# مطابقة الخطوة: ضعف السرعة -> ضعف عدد الدورات تقريبًا (لا انزلاق للقدمين)
	var cycles := []
	for sp in [9.0, 18.0]:
		f.run_speed = sp
		for i in range(30):
			f._process(1.0 / 60.0)
		var crossings := 0
		var prev: float = f.leg_l.rotation.x
		for i in range(240):
			f._process(1.0 / 60.0)
			var cur: float = f.leg_l.rotation.x
			if prev < 0.0 and cur >= 0.0:
				crossings += 1
			prev = cur
		cycles.append(crossings)
	check(cycles[1] >= cycles[0] * 1.7 and cycles[1] <= cycles[0] * 2.3, "stride rate scales with speed (%s)" % str(cycles))
	# قفز، هبوط، تعثّر، احتفال
	f.anim = Foxy.Anim.JUMP
	f.vy = 6.0
	for i in range(20):
		f._process(1.0 / 60.0)
	check(f._cur_state == "jump_up", "jump_up state")
	f.vy = -6.0
	f.height_above = 3.0
	for i in range(20):
		f._process(1.0 / 60.0)
	check(f._cur_state == "fall_air", "fall_air state")
	f.anim = Foxy.Anim.STUMBLE
	for i in range(20):
		f._process(1.0 / 60.0)
	check(f._cur_state == "stumble", "stumble state")
	f.anim = Foxy.Anim.CHEER
	for i in range(30):
		f._process(1.0 / 60.0)
	check(f._cur_state == "cheer" and f.arm_l.rotation.x > 2.0, "cheer raises arms")
	# هبوط: ثني الركبتين
	f.anim = Foxy.Anim.RUN
	for i in range(30):
		f._process(1.0 / 60.0)
	f.notify_land(true)
	var kmin := 0.0
	for i in range(10):
		f._process(1.0 / 60.0)
		kmin = minf(kmin, f.knee_l.rotation.x)
	check(kmin < -1.0, "landing bends the knees (%.2f)" % kmin)
	f.queue_free()


## أجمل لقطة: الكاميرا فوق الأرض دائمًا، والضحية في الصورة لحظة اللكمة وبعدها، ثم يعود كل شيء كما كان.
func test_replay() -> void:
	var keep := TrackData.layout
	for l in [4, 9]:
		TrackData.layout = l
		var r := Race.new()
		r.skip_intro = true
		root.add_child(r)
		while r.phase == Race.Phase.LOADING:
			await get_tree().process_frame
		r.set_process(false)
		r._countdown_t = 99.0
		r.phase = Race.Phase.RACING
		r.logic.start()
		r.autopilot = RacerAI.new(1.0, 0.0, 11)
		while r.runner.s < (880.0 if l == 4 else 150.0):
			r._slow_t = 0.0
			Engine.time_scale = 1.0
			r._process(1.0 / 60.0)
		var vi := 0 if r.logic.player != 0 else 1
		var v: Runner = r.logic.runners[vi]
		for w in range(200):
			if w < 42:
				v.s = r.runner.s + 0.9
				v.x = clampf(r.runner.x + (1.6 if r.runner.x <= 0.0 else -1.6), -4.4, 4.4)
				v.y = v.track.deck_h(v.s, v.x)
				v.state = Runner.State.RUN
			if w == 42:
				r.replay._tops.clear()
				r._on_racer_hit(vi, r.logic.player)
				r.replay._tops[0][1] = 999.0
			r._slow_t = 0.0
			Engine.time_scale = 1.0
			r._process(1.0 / 60.0)
		var s0 := r.runner.s
		r.replay.play()
		var under := 0
		var lost := 0
		var n := 0
		for w in range(420):
			var k := r.replay._rate()
			r.replay._advance(k / 30.0)
			var at := r.cam.global_position
			if at.y < r.replay._floor(at, r.runner, r.foxy.global_position.y) + 0.1:
				under += 1
			if r.replay._p > float(r.replay._top[0]) - 0.1:
				n += 1
				var p := r.cam.global_transform.affine_inverse() * (r._foxy_of(vi).global_position + Vector3.UP)
				if p.z > -0.5 or absf(p.x) > -p.z * 1.3 or absf(p.y) > -p.z * 0.75:
					lost += 1
		check(under == 0, "replay camera never goes under the ground (track %d: %d)" % [l, under])
		check(n > 60 and lost == 0, "the one who was hit stays in the picture (track %d: %d of %d)" % [l, lost, n])
		r.replay.stop()
		check(absf(r.runner.s - s0) < 0.01 and Engine.time_scale == 1.0, "replay leaves the race as it was")
		r.queue_free()
		await get_tree().process_frame
	TrackData.layout = keep


## منافس دخل طريقًا آخر بجانب اللاعب يبقى قريبًا (كان يُحسب بعيدًا عشرة كيلومترات فيختفي).
func test_apart() -> void:
	var keep := TrackData.layout
	for l in [4, 5, 7, 9]:
		TrackData.layout = l
		var d := TrackData.new()
		for k in range(d.branches.size()):
			var b: Dictionary = d.branches[k]
			if b.warp:
				continue
			check(d.apart(TrackData.br_s(k, 4.0), float(b.s0) + 2.0) < 12.0 and d.apart(float(b.s1) + 2.0, TrackData.br_s(k, float(b.len) - 3.0)) < 14.0, "rivals stay near across the fork (track %d road %d)" % [l, k])
			check(d.apart(TrackData.br_s(k, 4.0), TrackData.br_s(k, 10.0)) == 6.0, "same road distance")
	TrackData.layout = keep


## تكسّر الصناديق وبرق البركان وقماش الرايات والعباءات.
func test_effects() -> void:
	var keep := TrackData.layout
	for l in [4, 5, 6, 7]:
		TrackData.layout = l
		var sh := Shatter.new()
		root.add_child(sh)
		for k in range(6):      # أكثر مما تسعه القطع: لا خطأ
			sh.burst(Transform3D(Basis.IDENTITY, Vector3(0, 2, 0)), Vector3(0, 0, -20))
		var n: int = sh._p.size()
		for k in range(120):
			sh.step(1.0 / 60.0)
		check(n > 20 and sh._p.is_empty() and sh._free[0].size() == Shatter.MAX and sh._free[1].size() == Shatter.MAX, "crate shatters and every piece returns (track %d, %d pieces)" % [l, n])
		sh.queue_free()
	TrackData.layout = keep
	var b := Bolts.new()
	root.add_child(b)
	var cam := Camera3D.new()
	root.add_child(cam)
	var hits := 0
	var was := false
	for k in range(60 * 60):
		b.step(1.0 / 60.0, cam)
		if b._node.visible and not was:
			hits += 1
		was = b._node.visible
	check(hits >= 4 and hits <= 11, "lightning is calm: %d strikes a minute" % hits)
	b.queue_free()
	cam.queue_free()
	for n in ValleyKit.CLOTH:
		var m := ValleyKit.cloth_mesh(n)
		check(m != null and m.surface_get_array_len(0) > 60, "cloth mesh %s" % n)
	for id in ["arthur", "lulu", "fox", "zain"]:
		var f := Foxy.create(false, id) as FoxyGLB
		root.add_child(f)
		check(not f._cloth.is_empty(), "%s has moving cloth" % id)
		f.queue_free()
	await get_tree().process_frame


func test_foxy_glb() -> void:
	var f := Foxy.create(true)
	check(f is FoxyGLB, "Foxy.create returns the GLB-rigged Foxy")
	var g := f as FoxyGLB
	root.add_child(f)
	await get_tree().process_frame
	check(g.skeleton != null and g.skeleton.get_bone_count() >= 19, "GLB skeleton has %d bones" % g.skeleton.get_bone_count())
	var names: Array = Array(g.gplayer.get_animation_list())
	var need := ["idle", "run", "dash", "jump", "fall", "land", "slide", "stumble", "pit_fall", "victory", "turn_l", "turn_r", "punch", "punch_l"]
	var missing := []
	for n in need:
		if not (n in names):
			missing.append(n)
	check(missing.is_empty(), "GLB has all required clips (missing=%s)" % str(missing))
	var thigh := g.skeleton.find_bone("thigh.L")
	f.anim = Foxy.Anim.RUN
	var cyc := []
	for sp in [9.0, 18.0]:
		f.run_speed = sp
		for i in range(30):
			f._process(1.0 / 60.0)
		var crossings := 0
		var prev := g.skeleton.get_bone_pose_rotation(thigh).get_euler().x
		var lo := 9.0
		var hi := -9.0
		for i in range(240):
			f._process(1.0 / 60.0)
			var cur := g.skeleton.get_bone_pose_rotation(thigh).get_euler().x
			lo = minf(lo, cur)
			hi = maxf(hi, cur)
			if prev < 0.0 and cur >= 0.0:
				crossings += 1
			prev = cur
		cyc.append(crossings)
		check(hi - lo > 0.8, "GLB run swings the thigh (range %.2f at speed %.0f)" % [hi - lo, sp])
	check(cyc[1] >= cyc[0] * 1.7 and cyc[1] <= cyc[0] * 2.3, "GLB stride rate scales with speed (%s)" % str(cyc))
	for pair in [[Foxy.Anim.JUMP, 6.0, "jump"], [Foxy.Anim.JUMP, -6.0, "fall"], [Foxy.Anim.STUMBLE, 0.0, "stumble"],
			[Foxy.Anim.FALL, 0.0, "pit_fall"], [Foxy.Anim.CHEER, 0.0, "victory"], [Foxy.Anim.SLIDE, 0.0, "slide"]]:
		f.anim = pair[0]
		f.vy = pair[1]
		for i in range(20):
			f._process(1.0 / 60.0)
		check(g._gstate == pair[2], "GLB state %s reached (got %s)" % [pair[2], g._gstate])
	f.anim = Foxy.Anim.RUN
	for i in range(30):
		f._process(1.0 / 60.0)
	f.notify_land(true)
	f._process(1.0 / 60.0)
	check(g._gstate == "land", "GLB landing clip triggers on notify_land")
	f.lean = 1.0
	for i in range(40):
		f._process(1.0 / 60.0)
	var bp: float = g.gtree.get("parameters/sm/run/turn/blend_position")
	check(bp > 0.9, "GLB turn blend follows steering lean (%.2f)" % bp)
	f.start_punch()
	for i in range(8):
		f._process(1.0 / 60.0)
	check(g.punch_t >= 0.0, "GLB punch fires")
	var troot := g.gtree.tree_root as AnimationNodeBlendTree
	var shot_r := troot.get_node("shot") as AnimationNodeOneShot
	var shot_l := troot.get_node("shot_l") as AnimationNodeOneShot
	var pa: Animation = g.gplayer.get_animation("punch")
	var nr := 0
	var nl := 0
	for t in range(pa.get_track_count()):
		var tp := String(pa.track_get_path(t))
		if shot_r.is_path_filtered(pa.track_get_path(t)):
			nr += 1
			check(tp.ends_with(".R"), "right filter only touches right-side bones (%s)" % tp)
		if shot_l.is_path_filtered(pa.track_get_path(t)):
			nl += 1
			check(tp.ends_with(".L"), "left filter only touches left-side bones (%s)" % tp)
	check(nr == 2 and nl == 2, "punch filters cover arm+forearm on each side (r=%d l=%d)" % [nr, nl])
	for cid in Characters.LIST:
		check(Foxy.has_model(cid), "%s has its own model" % cid)
		var rv: FoxyGLB = Foxy.create(false, cid)
		get_root().add_child(rv)
		var same: bool = rv.skeleton.get_bone_count() == f.skeleton.get_bone_count()
		for b in range(f.skeleton.get_bone_count()):
			same = same and rv.skeleton.find_bone(f.skeleton.get_bone_name(b)) >= 0
		check(same, "%s shares the game skeleton" % cid)
		for cl in FoxyGLB.LOOPED + ["land", "punch", "punch_l"]:
			check(rv.gplayer.has_animation(cl), "%s has clip %s" % [cid, cl])
		rv.queue_free()
	var ghost := f.make_ghost()
	check(ghost != null and ghost.find_children("*", "MeshInstance3D", true, false).size() == f._meshes.size(), "GLB ghost copy built")
	ghost.free()
	f.queue_free()


func test_grid_and_punch_fixes() -> void:
	var pr := Runner.new(TrackData.new())
	var logic := RaceLogic.new(pr, 3, 7)
	# --- شبكة بصفّين: لا تداخل
	var mind := 99.0
	var rows := {}
	for i in range(RaceLogic.RACERS):
		var a: Runner = logic.runners[i]
		rows[snappedf(a.s, 0.01)] = rows.get(snappedf(a.s, 0.01), 0) + 1
		for j in range(i + 1, RaceLogic.RACERS):
			var b: Runner = logic.runners[j]
			mind = minf(mind, Vector2(a.x - b.x, a.s - b.s).length())
	check(mind >= 2.1, "start grid: min distance between racers %.2f m (>= 2.1)" % mind)
	check(rows.size() == 2, "start grid has exactly two rows (%s)" % str(rows))
	var maxs := 0.0
	var mins := 99.0
	for r in logic.runners:
		maxs = maxf(maxs, r.s)
		mins = minf(mins, r.s)
	check(absf((maxs - mins) - RaceLogic.ROW_GAP) < 0.001, "row stagger equals ROW_GAP (%.2f m) to the same finish line" % (maxs - mins))
	var same_row_min := 99.0
	for i in range(RaceLogic.RACERS):
		for j in range(i + 1, RaceLogic.RACERS):
			if absf(logic.runners[i].s - logic.runners[j].s) < 0.01:
				same_row_min = minf(same_row_min, absf(logic.runners[i].x - logic.runners[j].x))
	check(same_row_min >= 2.99, "same-row lateral spacing %.2f m (>= 3.0)" % same_row_min)
	# --- اللكمة: لحظة الإصابة عند وصول القبضة + دفع جانبي + ضربة جانبية
	check(Runner.PUNCH_HIT_AT >= 0.18 and Runner.PUNCH_HIT_AT <= 0.24, "punch resolves when the fist arrives (%.2f s)" % Runner.PUNCH_HIT_AT)
	var pr2 := Runner.new(TrackData.new())
	var lg := RaceLogic.new(pr2, 0, 5)
	lg.start()
	for r in lg.runners:
		r.s = 100.0
		r.x = -5.0
	for i in range(2, RaceLogic.RACERS):
		lg.runners[i].x = 5.0
		lg.runners[i].s = 300.0 + 10.0 * i
	lg.runners[0].x = 0.0
	lg.runners[1].x = 1.7          # جانبي (على اليمين) وأمام قليلًا
	lg.runners[1].s = 100.8
	check(lg.punch_side(0) > 0.0, "punch aims right toward the rival on the right")
	lg.runners[1].x = -1.7
	check(lg.punch_side(0) < 0.0, "punch aims left toward the rival on the left")
	var x0: float = lg.runners[1].x
	lg.runners[0].input.punch = true
	var hit_time := -1.0
	for i in range(80):
		lg.runners[0].step(1.0 / 120.0)
		lg.runners[1].step(1.0 / 120.0)
		if hit_time < 0.0 and lg.runners[1].times_hit == 1:
			hit_time = float(i) / 120.0
	check(lg.runners[1].times_hit == 1, "side punch connects with a rival 1.7 m to the side")
	check(hit_time >= 0.18 and hit_time <= 0.26, "hit registered at fist arrival (%.2f s)" % hit_time)
	var moved: float = lg.runners[1].x - x0
	check(moved < -1.0 and moved > -2.1, "victim shoved sideways away from attacker (%.2f m)" % moved)
	# --- ذراع الجري أوضح: مدى حركة الكتف والمرفق في المقطع
	var f := Foxy.new()
	f.build(false)
	var zs := []
	f.anim = Foxy.Anim.RUN
	f.run_speed = 13.0
	f.lean = 0.0
	f._lean_s = 0.0
	for k in range(24):
		f._phase = TAU * float(k) / 24.0
		f._compute_target(0.0)
		zs.append(absf(f._target[Foxy.P_ALZ]))
	var zmin: float = zs.min()
	check(zmin >= 0.35, "run arms stay abducted away from torso (min z %.2f rad)" % zmin)
	f.free()

	# --- تخطيط الحلبة المتعرجة (تجريبي): انحناء آمن، لا يقترب المسار من نفسه، والطول/خط النهاية ثابتان
	var base := TrackData.new()
	TrackData.layout = 1
	var wd := TrackData.new()
	TrackData.layout = 0
	check(wd.pos.size() == base.pos.size(), "winding layout keeps same length")
	check(wd.max_curvature() <= 1.0 / 55.0, "winding layout radius >= 55 m (k=%.4f)" % wd.max_curvature())
	check(wd.min_self_distance() >= 80.0, "winding layout never nears itself (%.1f m)" % wd.min_self_distance())
	check(absf(wd.total_turn_deg()) > 45.0, "winding layout really turns (%.0f deg)" % wd.total_turn_deg())
	check(base.max_curvature() <= 0.0041, "default layout unchanged (k=%.4f)" % base.max_curvature())

	# --- ترتيب عقبات حلبة الغابة: إيقاع قابل للتجاوز والخط الأخير نظيف
	TrackData.layout = 1
	var jd := TrackData.new()
	TrackData.layout = 0
	var hs := jd.hazard_stats()
	check(hs.min_gap >= 9.0, "jungle hazards spaced >= 9 m (min %.1f)" % hs.min_gap)
	check(hs.last <= 910.0, "jungle final straight is hazard-free (last %.0f)" % hs.last)
	check(hs.max_pit <= 8.0, "jungle pits jumpable (max %.0f m)" % hs.max_pit)
	check(jd.coins.size() >= 100, "jungle has coins (%d)" % jd.coins.size())


## الطرق البديلة: كل طريق يُدخل من جانبه، يلتحم بلا قفزة في الموضع، والأزمنة متقاربة.
func _test_routes(lay := 4) -> void:
	TrackData.layout = lay
	TrackData.gold = -1
	var d := TrackData.new()
	check(d.branches.size() == (3 if TrackData.is_city() else 4), "all alternative routes")
	var times: Array = []
	for k in range(-1, 4):
		var T := 0.0
		var jump := 0.0
		var done := 0
		for sd in range(4):
			var r := Runner.new(TrackData.new())
			var ai := RacerAI.new(1.0, 0.0, sd)
			for q in range(d.branches.size()):
				ai._routes[d.branches[q].id + "*"] = q == k
			for q in range(d.choices.size() if TrackData.has_warps() else 0):
				var pk := "w%.0f" % float(d.choices[q].s0)
				if int(d.choices[q].k) == k:
					ai._routes[pk] = q
				elif not ai._routes.has(pk):
					ai._routes[pk] = -1
			ai._routes["A"] = false
			ai._routes["B"] = false
			r.start_race()
			var t := 0.0
			var last := d.world(r.s, r.x, r.y)
			var pr := r.prog()
			while t < 170.0 and r.state != Runner.State.FINISHED:
				ai.update(1.0 / 120.0, r, [])
				var was := r.s
				r.step(1.0 / 120.0)
				t += 1.0 / 120.0
				var now := d.world(r.s, r.x, r.y)
				if absf(r.s - was) > 1000.0:
					jump = maxf(jump, now.distance_to(last))
				last = now
				pr = r.prog()
			T += t
			done += 1 if r.state == Runner.State.FINISHED else 0
		check(done == 4, "route %d always finishes" % k)
		check(jump < 1.3 or TrackData.has_warps(), "route %d joins without a visible jump (%.2f m)" % [k, jump])
		times.append(T / 4.0)
	check(times.max() - times.min() < 6.5, "routes take similar time: %s" % [times])
	TrackData.layout = 0


## سحبة واحدة تكفي لتبديل الطريق من أي موضع على العرض، حتى من الحافة المقابلة، وبعد المفترق بقليل.
func _test_route_swipe(lay := 4) -> void:
	TrackData.layout = lay
	TrackData.gold = -1
	var d := TrackData.new()
	check(d.choices.size() == (6 if lay == 4 else 7 if lay == 6 else 3 if lay == 7 else 4), "all route choices")
	for i in range(d.choices.size()):
		var c: Dictionary = d.choices[i]
		for x0 in [-5.4, -1.8, 0.0, 1.8, 5.4]:
			for mode in ["take", "stay", "late", "back"]:
				var r := Runner.new(TrackData.new())
				r.track.obstacles.clear()
				r.track.pits.clear()
				r.track.launches.clear()
				r.track.kickers.clear()
				r.track.floods.clear()
				r.track.wings.clear()
				r.start_race()
				r.speed = Runner.BASE_SPEED
				r.s = float(c.s0) - 30.0
				r.x = x0
				r.y = r.track.deck_h(r.s, x0)
				var sg := int(c.sg)
				var jump := 0.0
				var last := d.world(r.s, r.x, r.y)
				var sent := false
				for q in range(460):
					var past: bool = r.s >= TrackData.BR or r.s > float(c.s0) + (3.0 if int(c.k) < 0 else 12.0)
					if not sent and mode in ["take", "stay"]:
						r.input.swipe = sg if mode == "take" else -sg
						sent = true
					elif not sent and mode == "late" and past:
						r.input.swipe = sg
						sent = true
					elif mode == "back":
						if q == 0:
							r.input.swipe = sg
						elif not sent and (fposmod(r.s, TrackData.BR) > 12.0 if r.s >= TrackData.BR else (int(c.k) < 0 and past)):
							r.input.swipe = -sg
							sent = true
					r.step(1.0 / 120.0)
					var now := d.world(r.s, r.x, r.y)
					jump = maxf(jump, now.distance_to(last))
					last = now
				var on: bool = (r.s >= TrackData.BR) if int(c.k) >= 0 else r.x * sg > 2.0
				var want: bool = mode in ["take", "back"]      # بعد المفترق لا انتقال عبر الجدار
				check(on == want or mode == "late", "%s: %s from x=%.1f (s=%.0f x=%.1f)" % [c.name, mode, x0, r.s, r.x])
				var rl := r.track.rails(r.s)
				check(r.x > rl.x - 0.4 and r.x < rl.y + 0.4 and r.falls == 0, "%s: %s ends on the road (x=%.1f)" % [c.name, mode, r.x])
				check(jump < (1.3 if int(c.k) >= 0 else 1.7), "%s: %s is smooth (%.2f)" % [c.name, mode, jump])
	TrackData.layout = 0


## نظام المسارات: سحبة = مسار، لا انجراف في المنعطفات، ولا عبور جدار بين طريقين مهما سحب اللاعب.
func test_lanes(lay: int) -> void:
	TrackData.layout = lay
	TrackData.gold = -1
	var clean := func() -> Runner:
		var q := Runner.new(TrackData.new())
		q.lanes = true
		q.track.obstacles.clear()
		q.track.pits.clear()
		q.track.launches.clear()
		q.track.kickers.clear()
		q.track.gates.clear()
		q.track.floods.clear()
		q.track.rails_ice.clear()
		q.track.hops.clear()
		q.track.swings.clear()
		q.track.trails.clear()
		q.track.flows.clear()
		q.track.rings.clear()
		q.start_race()
		q.speed = Runner.BASE_SPEED
		return q
	var r: Runner = clean.call()
	r.s = 30.0      # موضع بعيد عن المفارق
	while r.track.choices.any(func(c0): return float(c0.s0) > r.s - 45.0 and float(c0.s0) < r.s + 45.0) or r.track.is_ride(r.s) or r.track.is_ride(r.s + 40.0) or range(9).any(func(q0): return absf(r.track.deck_h(r.s + q0 * 5.0, 4.0) - r.track.deck_h(r.s + q0 * 5.0, 0.0)) + absf(r.track.deck_h(r.s + q0 * 5.0, -4.0) - r.track.deck_h(r.s + q0 * 5.0, 0.0)) > 0.3):
		r.s += 5.0
	r.y = r.track.deck_h(r.s, 0.0)
	var seen := []
	for sw in [1, 1, -1, -1, -1]:
		r.input.swipe = sw
		for f in range(96):
			r.step(1.0 / 120.0)
		seen.append(snappedf(r.x, 0.1))
	check(absf(seen[0] - 4.0) < 0.25 and absf(seen[1] - 4.0) < 0.25 and absf(seen[2]) < 0.25 and absf(seen[3] + 4.0) < 0.25 and absf(seen[4] + 4.0) < 0.25, "lanes %d: a step moves one lane in 0.8 s: %s" % [lay, seen])
	# يتبع الإصبع: ينتقل بقدر السحبة ويبقى حيث تُرك، بلا قفز في السرعة ولا جذب إلى منتصف مسار
	r.lane = 1
	r.x = 0.0
	r._ln_v = 0.0
	var acc := 0.0
	var top := 0.0
	for f in range(200):
		var v0: float = r._ln_v
		if f < 12:
			r.input.drag = 0.4 / 12.0
		r.step(1.0 / 60.0)
		acc = maxf(acc, absf(r._ln_v - v0) * 60.0)
		top = maxf(top, absf(r._ln_v))
	check(absf(r.x - 1.6) < 0.05 and acc < 170.0 and top < 10.0, "lanes %d: follows the finger and stays there (x=%.2f, accel %.0f, top %.1f m/s)" % [lay, r.x, acc, top])
	# الوسط من البداية إلى النهاية بلا لمس: لا انجراف ولا دخول طريق بديل
	r = clean.call()
	var off := 0.0
	var br := false
	var t := 0.0
	while r.state != Runner.State.FINISHED and t < 200.0:
		r.step(1.0 / 60.0)
		t += 1.0 / 60.0
		if not r.carting and r.t_glide <= 0.0:
			off = maxf(off, absf(r.x))
		br = br or r.s >= TrackData.BR
	check(r.state == Runner.State.FINISHED and off < 0.35 and not br, "lanes %d: hands off, curves turn by themselves (off %.2f m)" % [lay, off])
	# سحب عشوائي مجنون: كل انتقال بين طريقين يحدث عند بداية الطريق أو نهايته فقط
	var bad := 0
	var used := {}
	for sd in range(6):
		r = clean.call()
		var rng := RandomNumberGenerator.new()
		rng.seed = sd + lay * 10
		t = 0.0
		while r.state != Runner.State.FINISHED and t < 200.0:
			if rng.randf() < 0.05 and sd % 2 == 0:
				r.input.swipe = 1 if rng.randf() < 0.5 else -1
			elif sd % 2 == 1 and rng.randf() < 0.25:
				r.input.drag = rng.randf_range(-0.5, 0.5)
			var s0 := r.s
			var sx := r.x
			var w0 := r.track.world(r.s, r.x, r.y)
			r.step(1.0 / 60.0)
			t += 1.0 / 60.0
			if (s0 >= TrackData.BR) != (r.s >= TrackData.BR):
				var k := TrackData.br_of(maxf(s0, r.s))
				used[k] = true
				var b: Dictionary = r.track.branches[k]
				var ok := s0 < float(b.s0) and fposmod(r.s, TrackData.BR) < 2.0 if r.s >= TrackData.BR else fposmod(s0, TrackData.BR) > float(b.len) - 2.0
				if not ok and not TrackData.has_warps():      # بعد المفترق مباشرة: مسموح ما دام سطح واحد يجمعهما (لا فراغ بين الطريقين ولا درجة)
					var ca := r.track.center(s0)
					var cb := r.track.center(r.s)
					var l := fposmod(maxf(s0, r.s), TrackData.BR)
					ok = l < 60.0 and Vector2(ca.x - cb.x, ca.z - cb.z).length() < TrackData.HALF_W + TrackData.BR_HALF and absf(r.track.world(r.s, r.x, r.track.deck_h(r.s, r.x)).y - r.track.world(s0, sx, r.track.deck_h(s0, sx)).y) < 1.3
				if not ok or not TrackData.has_warps() and r.track.world(r.s, r.x, r.y).distance_to(w0) > 1.4:
					bad += 1
			var rl := r.track.rails(r.s)
			if r.x < minf(rl.x, -4.6) - 1.8 or r.x > maxf(rl.y, 4.6) + 1.8:
				bad += 1
		if r.falls > 0 or r.state != Runner.State.FINISHED:
			bad += 1
	check(bad == 0 and used.size() > 0, "lanes %d: wild swiping never crosses a wall (%d bad, routes used %s)" % [lay, bad, used.keys()])
	# لمس لافتة المفترق يذهب مباشرة إلى المسار الخارجي
	var c: Dictionary = r.track.choices[0]
	r = clean.call()
	r.s = float(c.s0) - 26.0
	r.lane = 0 if float(c.sg) > 0.0 else 2
	r.x = r.lane_x(r.lane)
	r.y = r.track.deck_h(r.s, r.x)
	r.input.route = int(c.sg)
	for f in range(240):
		r.step(1.0 / 120.0)
	check(r.s >= TrackData.BR or int(c.k) < 0, "lanes %d: tapping the sign takes the route" % lay)
	TrackData.layout = 0


## من يسقط في أي حفرة، من أي مسار وفي أي حلبة، ينزل بعدها ولا يعود إليها. والصناديق تُلتقط من كل مسار.
func test_rescue_and_boxes(lay: int) -> void:
	TrackData.layout = lay
	TrackData.gold = -1
	var ref := TrackData.new()
	var bad: Array = []
	var slow := 0.0
	var n := 0
	for p in ref.pits:
		if p.has("per") or p.get("hop", false):
			continue
		for li in range(3):
			var r := Runner.new(TrackData.copy_of(ref))
			r.lanes = true
			r.track.obstacles.clear()
			r.track.launches.clear()
			r.start_race()
			r.speed = Runner.BASE_SPEED
			r.s = float(p.s0) - 1.0
			r.lane = li
			r.x = r.lane_x(li)
			if (int(p.mask) & (1 << TrackData.col_of(r.x))) == 0:
				continue
			r.y = r.track.deck_h(r.s, r.x)
			var t := 0.0
			var fell := -1.0
			n += 1
			while t < 6.0:
				r.step(1.0 / 60.0)
				t += 1.0 / 60.0
				if r.falls > 0 and fell < 0.0:
					fell = t
				if fell >= 0.0 and r.state == Runner.State.RUN:
					break
			if fell < 0.0:
				continue
			if r.state != Runner.State.RUN or r.falls != 1 or r.s < float(p.s1) or not r.track.solid_at(r.s, r.x):
				bad.append("%.0f/%d->%.0f" % [p.s0, li, r.s])
			slow = maxf(slow, t - fell)
			# ثانية بعد الإنقاذ بلا لمس: لا يسقط من جديد في الحفرة نفسها
			for q in range(25):
				r.step(1.0 / 60.0)
			if r.falls > 1:
				bad.append("again %.0f/%d" % [p.s0, li])
	check(n > 0 and bad.is_empty() and slow < 2.6, "rescue %d: %d pit lanes, always set down after the pit in <= %.1f s %s" % [lay, n, slow, bad])
	var lg := RaceLogic.new(Runner.new(TrackData.copy_of(ref)), 0, 5)
	var r2 := lg.runners[0]
	r2.lanes = true
	r2.state = Runner.State.RUN
	var miss := 0
	for b in lg.items.boxes:
		for hand in ["", "coconut"]:
			b.off = 0.0
			r2.item = hand
			r2.t_roll = 0.0
			r2.coins_got = 0
			r2.s = float(b.s) - 1.6
			r2.lane = r2.near_lane(b.x)
			r2.x = r2.lane_x(r2.lane)
			r2.y = r2.track.deck_h(r2.s, r2.x) + (maxf(float(b.y) - 0.6, 0.0))
			for q in range(16):
				lg.items.pre_step(0, 1.0 / 60.0)
				r2.s += 0.28
				r2.y = r2.track.deck_h(r2.s, r2.x) + (maxf(float(b.y) - 0.6, 0.0))
			if float(b.off) <= 0.0 or hand != "" and r2.coins_got != 3:
				miss += 1
	check(miss == 0, "boxes %d: every box is eaten from its lane, full hand gives coins (%d missed of %d)" % [lay, miss, lg.items.boxes.size() * 2])
	# كل بوابة وحلقة وتيار في وسط مسار لا يسده عائق
	var blocked := 0
	for list in [ref.gates, ref.rings]:
		for g in list:
			for o in ref.obs_near(g.s):
				if o.type in ["crate", "drone"] and absf(float(o.s) - float(g.s)) < 1.5 and absf(float(o.x) - float(g.x)) < 1.3 and (list == ref.gates or int(o.get("lv", -1)) == int(g.get("lv", -2))):
					blocked += 1
	check(blocked == 0, "features %d: gates and rings are free (%d blocked)" % [lay, blocked])
	TrackData.layout = 0


## وادي الفطر: السقوط الأول إلى القبعة التالية، والثاني يعبر الوادي كله.
func test_gorge_rescue() -> void:
	TrackData.layout = 9
	var r := Runner.new(TrackData.new())
	r.lanes = true
	r.track.obstacles.clear()
	r.start_race()
	r.speed = Runner.BASE_SPEED
	r.s = 190.0
	r.lane = 1
	r.y = r.track.deck_h(r.s, 0.0)
	var t := 0.0
	while r.s < 290.0 and t < 40.0:      # يلتزم بمسار لا قبعة فيه دائمًا
		r.lane = 2 if r.hopping and r.hop_row == 2 else r.lane
		r.step(1.0 / 60.0)
		t += 1.0 / 60.0
	check(r.falls <= 2 and t < 14.0 and r.s >= 290.0, "gorge without steering: %d falls, crossed in %.1f s" % [r.falls, t])
	TrackData.layout = 0


func test_lane_gestures() -> void:
	var tc := TouchControls.new()
	tc.lanes = true
	tc.input = RunnerInput.new()
	var sum := [0.0]
	var drag := func(pts: Array) -> Array:
		var out := []
		sum[0] = 0.0
		tc._new_finger(0, pts[0], false)
		for p in pts:
			tc._move(0, p)
			sum[0] += tc.input.drag
			if tc.input.jump:
				out.append("J")
			if tc.input.slide:
				out.append("S")
			tc.input.clear_events()
		return out
	var line := func(a: Vector2, b: Vector2) -> Array:
		var o := []
		for k in range(21):
			o.append(a.lerp(b, k / 20.0))
		return o
	check(drag.call(line.call(Vector2(400, 400), Vector2(525, 410))) == [] and sum[0] > 0.95 and sum[0] < 1.8, "gesture: a thumb-wide drag = one lane (%.2f)" % sum[0])
	check(drag.call(line.call(Vector2(400, 400), Vector2(345, 395))) == [] and sum[0] < -0.4 and sum[0] > -0.8, "gesture: a short drag = a small move (%.2f)" % sum[0])
	check(drag.call(line.call(Vector2(400, 400), Vector2(410, 280))) == ["J"] and absf(sum[0]) < 0.05, "gesture: up = jump, no side move")
	check(drag.call(line.call(Vector2(400, 400), Vector2(560, 400)) + line.call(Vector2(560, 400), Vector2(400, 400))) == [] and absf(sum[0]) < 0.12, "gesture: going back returns the racer (%.2f)" % sum[0])
	check(drag.call(line.call(Vector2(400, 400), Vector2(500, 400)) + line.call(Vector2(500, 400), Vector2(500, 480))) == ["S"] and sum[0] > 0.7, "gesture: right then down without lifting")
	check(drag.call(line.call(Vector2(400, 400), Vector2(400, 320)) + line.call(Vector2(400, 320), Vector2(480, 320))) == ["J"] and sum[0] > 0.5, "gesture: up then right without lifting")
	check(drag.call(line.call(Vector2(400, 400), Vector2(405, 403))) == [] and sum[0] == 0.0, "gesture: a small tremble does nothing")
	# إصبع باقٍ على الشاشة لا يمنع الآخر، وسحبة تبدأ فوق زر تُحسب
	tc._new_finger(1, Vector2(200, 500), false)
	drag.call(line.call(Vector2(700, 400), Vector2(640, 400)))
	check(sum[0] < -0.4, "gesture: a second finger drags while the first rests")
	tc._new_finger(2, Vector2(1400, 600), true)
	for k in range(12):
		tc._move(2, Vector2(1400 - k * 6, 600))
	check(tc.input.drag < -0.4, "gesture: a drag that starts on a button counts")
	tc.input.clear_events()
	tc._up(2, Vector2.ZERO)
	tc._move(2, Vector2(1000, 600))
	check(tc.input.drag == 0.0, "gesture: a lifted finger is forgotten")
	# المهام: لا كتابة على القرص مع كل عملة، والحفظ عند الخروج
	Missions.reset_for_tests()
	Missions.save()
	Missions.add("coins")
	check(Missions._dirty, "missions: coins do not write to disk one by one")
	Missions.flush()
	check(not Missions._dirty, "missions: saved when leaving the race")
	tc.free()


func test_cups_and_challenges() -> void:
	Ranking.reset_for_tests()
	Ranking.start_cup(1)
	var rv := Ranking.cup_rivals(1, "fox")
	check(rv.size() == 5 and rv == Ranking.cup_rivals(1, "fox"), "cup: same rivals through the cup %s" % [rv])
	var seen := []
	for k in range(5):
		seen.append(Ranking.cup_track(1))
		Ranking.report_race(2, 0)
		Ranking.report_cup([rv[0], "me", rv[1], rv[2]])
	check(seen == Ranking.CUPS[1]["tracks"] and Ranking.cup_done(1), "cup: plays its five tracks in order")
	check(Ranking.cup_rank(1) == 2 and Ranking.cup_table(1)[0][1] == 50 and Ranking.cup_reward(1) == 720, "cup: points decide the place and the prize")
	check(Ranking.claim_cup(1) == 720 and not Ranking.in_cup, "cup: claimed")
	Ranking.start_cup(1)
	check(Ranking.cup_progress(1) == 0 and Ranking.cup_table(1).is_empty() and Ranking.in_cup, "cup: can be replayed")
	var swapped := Ranking.cup_rivals(1, "fox")
	var now_me: String = swapped[0]
	check(not Ranking.cup_rivals(1, now_me).has(now_me), "cup: switching to a rival's character replaces him")
	Ranking.in_cup = false
	Ranking.report_race(1, 0)
	check(Ranking.cup_progress(1) == 0, "cup: normal races do not count")
	for q in Ranking.CUPS:
		check(q["tracks"].size() == int(q["races"]) and q["tracks"].all(func(id): return TrackSelect.TRACKS.any(func(x): return x.id == id)), "cup tracks exist")
	Ranking.reset_for_tests()
	Challenges.reset_for_tests()
	check(not Challenges.report("forest", 2) and Challenges.report("forest", 3) and not Challenges.report("forest", 4), "challenge: announced once")
	check(Challenges.claim(1) == 100 and Challenges.goal(1) == 6 and not Challenges.done(1) and Challenges.progress(1) == 4, "challenge: next star is harder")
	Challenges.report("forest", 20)
	check(Challenges.claim(1) == 250 and Challenges.claim(1) == 600 and Challenges.claim(1) == 0 and Challenges.finished(1), "challenge: three stars then done")
	Challenges.reset_for_tests()


func _test_items() -> void:
	TrackData.layout = 4
	TrackData.gold = 1
	var lg := RaceLogic.new(Runner.new(TrackData.new()), 0, 9)
	check(lg.items != null and lg.items.boxes.size() > 40, "item boxes on the valley track")
	for r in lg.runners:
		r.track.obstacles.clear()
	lg.start()
	var a := lg.runners[0]
	var b := lg.runners[1]
	for q in ItemLogic.THROWN:
		lg.items.shots.clear()
		for r in lg.runners:
			r.s = 20.0
			r.x = 0.0
			r.y = 0.0
			r.speed = 0.0
			r.t_invuln = 0.0
			r.t_item_safe = 0.0
			r.t_bubble = 0.0
			r.state = Runner.State.RUN
		b.s = 32.0
		lg.runners[2].s = 300.0
		lg.runners[3].s = 300.0
		a.item = q
		var hits := [0]
		var cb := func(v, _by, _k): hits[0] += 1 if v == 1 else 0
		lg.items.hit.connect(cb)
		lg.items.use(0)
		for i in range(150):
			lg.items.step(1.0 / 60.0)
		check(hits[0] == 1 and a.item == "", "%s hits the racer ahead" % q)
		b.t_invuln = 0.0
		b.t_item_safe = 0.0
		b.state = Runner.State.RUN
		b.t_bubble = 5.0
		lg.items._strike(1, 0, q)
		check(hits[0] == 1 and b.t_bubble == 0.0, "bubble blocks %s" % q)
		lg.items.hit.disconnect(cb)
	var rng := RandomNumberGenerator.new()
	for lay in ItemLogic.KITS:
		TrackData.layout = lay
		var kit := ItemLogic.kit()
		var seen := {}
		for rk in range(4):
			var tot := 0
			for v in ItemLogic.odds(rk).values():
				tot += v
			check(tot > 50 and tot < 110, "odds of rank %d on layout %d are balanced (%d)" % [rk, lay, tot])
			for i in range(60):
				seen[ItemLogic.pick(rk, rng)] = true
		check(seen.size() == 5 and seen.has_all(kit) and seen.has_all(ItemLogic.SHARED), "layout %d gives its own two items and the shared three" % lay)
		for k in kit:
			check(ResourceLoader.exists("res://assets/ui/items/%s.webp" % k) and ItemFx.MODEL.has(k) or k == "bees", "%s has an icon and a model" % k)
	TrackData.layout = 4
	for q in ItemLogic.TRAPS:      # الفخاخ: تصيب من يدوسها خلف صاحبها مرة واحدة
		lg.traps.clear()
		for r in lg.runners:
			r.s = 300.0
			r.state = Runner.State.RUN
			r.t_item_safe = 0.0
			r.t_slip = 0.0
			r.t_slow = 0.0
			r.t_bubble = 0.0
			r._grounded = true
		a.s = 42.0
		a.x = 0.0
		a.item = q
		lg.items.use(0)
		check(lg.traps.size() == 2, "%s leaves two on the road" % q)
		b.s = float(lg.traps[0].s)
		b.x = float(lg.traps[0].x)
		b.y = b.track.deck_h(b.s, b.x)
		var hits := [0]
		var cb := func(v, _by, k): hits[0] += 1 if v == 1 and k == q else 0
		lg.items.hit.connect(cb)
		lg._update_traps(0.016)
		lg._update_traps(0.016)
		lg.items.hit.disconnect(cb)
		check(hits[0] == 1, "%s catches the racer once (%d)" % [q, hits[0]])
		check(b.vy > 8.0 if q == "mush" else b.t_slow > 1.5 if q == "gum" else b.t_slip > 1.0, "%s has its own effect" % q)
	TrackData.gold = -1
	TrackData.layout = 0


## سباق كامل على كل حلبة: أداتاها تُستعملان وتصيبان، ولا حلبة تمطر الإصابات أكثر من غيرها بكثير.
func test_item_balance() -> void:
	for lay in ItemLogic.KITS:
		TrackData.layout = lay
		TrackData.gold = -1
		var hits := {}
		var used := {}
		var secs := 0.0
		for sd in range(2):
			var lg := RaceLogic.new(Runner.new(TrackData.new()), 0, 40 + sd)
			lg.ais[0] = RacerAI.new(0.85, 0.3, sd)
			lg.items.hit.connect(func(_v, _b, k): hits[k] = int(hits.get(k, 0)) + 1)
			lg.items.used.connect(func(_i, k): used[k] = int(used.get(k, 0)) + 1)
			lg.start()
			for q in range(60 * 150):
				lg.step(1.0 / 60.0)
				if lg.runners.all(func(r): return r.state == Runner.State.FINISHED):
					break
			secs += lg.runners[0].time
		var own := 0
		for k in ItemLogic.kit():
			own += int(hits.get(k, 0))
			check(int(used.get(k, 0)) > 0 and int(hits.get(k, 0)) > 0, "layout %d: %s used %d, hit %d" % [lay, k, used.get(k, 0), hits.get(k, 0)])
		var per := own / maxf(secs, 1.0) * 60.0 / RaceLogic.RACERS
		check(per > 0.2 and per < 4.0, "layout %d: %.1f own-item hits a minute per racer (%s) in %.0f s" % [lay, per, str(hits), secs / 2.0])
	TrackData.layout = 0


## قمة الثلج: تزلج، بوابات، شقلبة، منحدرات قفز، انهيار، وتضاريس مطابقة.
func test_snow_track() -> void:
	TrackData.layout = 5
	TrackData.gold = -1
	var d := TrackData.new()
	check(d.max_curvature() <= 1.0 / 22.0, "snow radius >= 22 m (k=%.4f)" % d.max_curvature())
	check(d.min_self_distance() > 40.0, "snow track never crosses itself")
	check(d.road_y(1500.0) < d.road_y(20.0) - 90.0, "snow track is a real descent (%.0f m)" % (d.road_y(20.0) - d.road_y(1500.0)))
	var map: Image = load("res://assets/snow/terrain.res")
	check(absf(float(map.get_meta("sig")) - ValleyTerrain.signature(d)) < 0.1, "snow terrain matches the track (run tools/bake_terrain.gd)")
	check(d.hazard_stats().last <= 1450.0, "snow final straight is hazard-free")
	for l in d.launches:
		var lr := Runner.new(TrackData.new())
		lr.track.obstacles.clear()
		lr.start_race()
		lr.s = float(l.s) - 1.0
		lr.y = lr.track.deck_h(lr.s, 0.0)
		lr.speed = 5.0
		for i in range(300):
			lr.step(1.0 / 120.0)
			if lr.is_grounded() and lr.s > float(l.g1):
				break
		check(lr.falls == 0 and lr.s > float(l.g1), "snow launch at %.0f always lands (s=%.0f)" % [l.s, lr.s])
	# القفزة العادية ترتفع ~2 م فوق السطح أينما كان، حتى بعد هبوط كبير (كانت تقذف المتسابق 9 أمتار)
	for sj in [100.0, 430.0, 800.0, 1410.0]:
		var jr := Runner.new(TrackData.new())
		jr.track.obstacles.clear()
		jr.start_race()
		jr.s = sj
		jr.y = jr.track.deck_h(sj, 0.0)
		jr.input.jump = true
		var top := 0.0
		for k4 in range(80):
			jr.step(1.0 / 120.0)
			top = maxf(top, jr.y - jr.track.base_h(jr.s, jr.x))
		check(top > 1.6 and top < 2.6, "a jump at s=%.0f rises normally (%.2f m)" % [sj, top])
	for q in [["flip", 0.0], ["wobble", 0.62], ["", -1.0]]:      # شقلبة مبكرة تنجح، ومتأخرة تهتز
		var r := Runner.new(TrackData.new())
		r.track.obstacles.clear()
		r.start_race()
		r.speed = 17.0
		var k: Dictionary = r.track.kickers[0]
		r.s = float(k.s) - 2.0
		r.x = k.x
		r.y = r.track.deck_h(r.s, r.x)
		var ev: Array = []
		r.trick.connect(func(n): ev.append(n))
		var air := -1.0
		for i in range(200):
			if "kick" in ev and air < 0.0:
				air = 0.0
			if air >= 0.0:
				if float(q[1]) >= 0.0 and absf(air - float(q[1]) - 0.05) < 0.004:
					r.input.jump = true
				air += 1.0 / 120.0
			r.step(1.0 / 120.0)
		check("kick" in ev, "kicker throws the runner")
		check(q[0] == "" and not ("flip" in ev or "wobble" in ev) or q[0] in ev, "trick outcome %s: %s" % [q[0], ev])
	var g := Runner.new(TrackData.new())
	g.start_race()
	g.s = float(g.track.gates[0].s) - 3.0
	g.x = g.track.gates[0].x
	var pass_n := [0]
	g.gate_passed.connect(func(c, _i): pass_n[0] = c)
	for i in range(60):
		g.step(1.0 / 120.0)
	check(pass_n[0] == 1 and g.t_boost > 0.0, "slalom gate gives a boost")
	# السكك: من يدخلها من بدايتها ينزلق حتى آخرها ثم يطير، ومن يقفز عنها ينفصل
	for i in range(d.rails_ice.size()):
		for hop in [false, true]:
			var rr := Runner.new(TrackData.new())
			rr.start_race()
			rr.speed = 17.0
			var q2: Dictionary = rr.track.rails_ice[i]
			rr.s = float(q2.s0) - 2.0
			rr.x = float(q2.x) + 0.5
			rr.y = rr.track.deck_h(rr.s, rr.x)
			var ev2: Array = []
			rr.trick.connect(func(n): ev2.append(n))
			var rode := 0.0
			for k3 in range(200):
				if hop and rode > 5.0:
					rr.input.jump = true
				var s_b := rr.s
				rr.step(1.0 / 120.0)
				if rr.grind >= 0:
					rode += rr.s - s_b
			check("grind" in ev2 and rr.grind < 0 and rr.stumbles == 0 and rr.falls == 0, "rail %d %s: clean (stumbles %d, %s)" % [i, "hop" if hop else "ride", rr.stumbles, ev2])
			check(hop or rode > float(q2.s1) - float(q2.s0) - 2.0 and "grind_end" in ev2, "rail %d ridden to its end (%.1f m)" % [i, rode])
	# سباق كامل: الجميع يصل، والانهيار يحمل الجميع
	var pr := Runner.new(TrackData.new())
	var lg := RaceLogic.new(pr, 0, 77)
	lg.ais[0] = RacerAI.new(0.8, 0.4, 5)
	lg.start()
	var t := 0.0
	while t < 170.0 and not lg.runners.all(func(r2): return r2.state == Runner.State.FINISHED):
		lg.step(1.0 / 120.0)
		t += 1.0 / 120.0
	check(t < 125.0, "snow race: everybody finishes (%.0f s)" % t)
	check(lg.runners.filter(func(r3): return r3.surfed).size() >= 3, "the avalanche carries the racers")
	TrackData.layout = 0


## بعد القفزات الكبيرة ينخفض الطريق أمتارًا: العوائق والعملات يجب أن تبقى فعّالة.
func test_hits_after_drops() -> void:
	for lay in [4, 5, 7, 8, 9]:
		TrackData.layout = lay
		TrackData.gold = -1
		var d := TrackData.new()
		var miss: Array = []
		for o in d.obstacles:
			if not (o.type in ["log", "vine"]):
				continue
			var r := Runner.new(TrackData.new())
			r.track.pits.clear()
			r.start_race()
			r.s = float(o.s) - 3.0
			r.x = clampf(0.5 * (float(o.x0) + float(o.x1)), -4.0, 4.0)
			r.y = r.track.deck_h(r.s, r.x)
			r.speed = 14.0
			for q in range(60):
				r.step(1.0 / 120.0)
			if r.stumbles == 0:
				miss.append(int(o.s))
		check(miss.is_empty(), "layout %d: every bar trips whoever ignores it (missed %s)" % [lay, miss])
		var cm := 0
		var cn := 0
		for i in range(0, d.coins.size(), 9):
			var c: Vector3 = d.coins[i]
			if c.z > 1.0 or d.is_wing(c.x):
				continue
			var r2 := Runner.new(TrackData.new())
			r2.track.obstacles.clear()
			r2.track.pits.clear()
			r2.start_race()
			r2.s = c.x - 1.5
			r2.x = c.y
			r2.y = r2.track.deck_h(r2.s, r2.x)
			r2.speed = 14.0
			for q in range(24):
				r2.step(1.0 / 120.0)
			cn += 1
			if r2.coins_got == 0:
				cm += 1
		check(cm == 0, "layout %d: coins on the road are collectable (%d of %d missed)" % [lay, cm, cn])
	TrackData.layout = 0


## المدينة: طيران بثلاثة ارتفاعات، أنبوب، جسور ضوئية، ترام.
func test_city_track() -> void:
	TrackData.layout = 7
	TrackData.gold = -1
	var d := TrackData.new()
	check(d.max_curvature() <= 1.0 / 21.0, "city radius >= 21 m (k=%.4f)" % d.max_curvature())
	# الجسور الضوئية: في كل لحظة وصول يوجد مسار مضاء طوال العبور
	var stuck := 0
	for g in CityTrack.GRID:
		var t := 0.0
		while t < CityTrack.BEAT * 3.0:
			d.now = t
			var ok := false
			for x in TrackData.COLX:
				if d.clear_ahead(float(g[0]) - 4.0, x) > 20.0:
					ok = true
			if not ok:
				stuck += 1
			t += 0.1
	check(stuck == 0, "city: a lit lane is always open (%d stuck)" % stuck)
	# الطيران: ينفتح الجناحان، وكل سحبة ارتفاع واحد، ثم هبوط على الطريق
	var r := Runner.new(TrackData.new())
	r.track.obstacles.clear()
	r.start_race()
	r.s = 425.0
	r.speed = Runner.BASE_SPEED
	r.y = r.track.deck_h(r.s, 0.0)
	for q in range(300):
		r.step(1.0 / 120.0)
	check(r.winging and r.wing_lv == 1 and absf(r.y - r.track.deck_h(r.s, 0.0) - float(CityTrack.LV[1])) < 0.6, "city: wings open after the ramp (y=%.1f)" % r.y)
	r.input.jump = true
	for q in range(90):
		r.step(1.0 / 120.0)
	check(r.wing_lv == 2 and absf(r.y - r.track.deck_h(r.s, 0.0) - float(CityTrack.LV[2])) < 0.4, "city: swipe up = one level up (y=%.1f)" % r.y)
	for k in range(3):
		r.input.slide = true
		for q in range(60):
			r.step(1.0 / 120.0)
	check(r.wing_lv == 0, "city: swipes down reach the lowest level")
	var guard := 0
	while (r.winging or not r.is_grounded()) and guard < 3000:
		r.step(1.0 / 120.0)
		guard += 1
	check(r.s > 640.0 and r.s < 662.0 and r.falls == 0 and absf(r.y - r.track.deck_h(r.s, r.x)) < 0.05, "city: lands on the roof (s=%.0f falls=%d)" % [r.s, r.falls])
	# الأنبوب: الجدار طريق، والموضع مستمر عند دخوله وخروجه
	var jump := 0.0
	for x in [-5.0, 0.0, 5.0]:
		var s := 815.0
		while s < 1030.0:
			jump = maxf(jump, d.world(s, x, d.base_h(s, 0.0)).distance_to(d.world(s + 0.5, x, d.base_h(s + 0.5, 0.0))))
			s += 0.5
	var hh := d.base_h(920.0, 0.0)
	var surf := d.center(920.0) + d.lateral(920.0, 7.0) + Vector3.UP * hh
	check(d.world(920.0, 7.0, hh).distance_to(surf) < 0.01, "city: runners stand on the tube wall, not inside it")
	check(jump < 0.8, "city: tube surface is continuous (%.2f)" % jump)
	check(d.world(920.0, 8.0, d.base_h(920.0, 0.0)).y - d.world(920.0, 0.0, d.base_h(920.0, 0.0)).y > 3.5 and d.rails(920.0).y > 8.0, "city: tube walls are runnable")
	# سباق كامل من أربعة
	for sd in range(3):
		var pr := Runner.new(TrackData.new())
		var lg := RaceLogic.new(pr, sd, 90 + sd)
		lg.ais[sd] = RacerAI.new(0.9, 0.2, sd)
		lg.start()
		var t2 := 0.0
		while t2 < 170.0 and not lg.runners.all(func(q2): return q2.state == Runner.State.FINISHED):
			lg.step(1.0 / 60.0)
			t2 += 1.0 / 60.0
		check(lg.runners.all(func(q2): return q2.state == Runner.State.FINISHED), "city: everybody finishes (%.0f s)" % t2)
	TrackData.layout = 0


## الغابة: قبعات قافزة، كروم، قوارب، تيارات، دوامات، ويراعات.
func test_forest_track() -> void:
	TrackData.layout = 9
	TrackData.gold = -1
	var d := TrackData.new()
	check(d.max_curvature() <= 1.0 / 21.0, "forest radius >= 21 m (k=%.4f)" % d.max_curvature())
	check(d.min_self_distance() > 40.0, "forest track never crosses itself")
	var map: Image = load("res://assets/forest/terrain.res")
	check(absf(float(map.get_meta("sig")) - ValleyTerrain.signature(d)) < 0.1, "forest terrain matches the track (run tools/bake_terrain.gd)")
	# كل صف قبعات يُبلغ من أي قبعة في الصف السابق خلال زمن قفزة واحدة
	for h in d.hops:
		for i in range(1, h.rows.size()):
			var worst := 0.0
			for a in h.rows[i - 1].xs:
				var bd := 99.0
				for b in h.rows[i].xs:
					bd = minf(bd, absf(float(a) - float(b)))
				worst = maxf(worst, bd + float(h.rows[i - 1].amp) + float(h.rows[i].amp) - ForestTrack.CAP_R)
			var tm := (float(h.rows[i].s) - float(h.rows[i - 1].s)) / (Runner.BASE_SPEED * 1.35)
			check(worst < Runner.MAX_LAT * tm, "caps row %.0f reachable (%.1f m in %.2f s)" % [h.rows[i].s, worst, tm])
	for skill in [1.0, 0.0]:      # من يصوّب يعبر، ومن يترك المقود يسقط ثم يعود ولا يعلق
		var r := Runner.new(TrackData.new())
		r.track.obstacles.clear()
		r.start_race()
		r.speed = Runner.BASE_SPEED
		r.s = 188.0
		r.x = 0.0
		r.y = r.track.deck_h(r.s, 0.0)
		var ai := RacerAI.new(1.0, 0.0, 3)
		var ev: Array = []
		r.trick.connect(func(n): ev.append(n))
		var t := 0.0
		while r.s < 290.0 and t < 40.0:
			if skill > 0.5 or r.falls > 0:
				ai._forest_air(r) if r.hopping else null
			r.step(1.0 / 120.0)
			t += 1.0 / 120.0
		check(r.s >= 290.0 and (r.falls == 0) == (skill > 0.5) and "bounce" in ev, "mushroom gorge, %s: falls=%d t=%.1f" % ["steering" if skill > 0.5 else "hands off", r.falls, t])
	# الكرمة: توقيت صحيح أسرع من لا شيء، وكلاهما يصل
	var spd := []
	for tap in [-1.0, 0.4, 0.85]:
		var r := Runner.new(TrackData.new())
		r.track.obstacles.clear()
		r.start_race()
		r.speed = Runner.BASE_SPEED
		r.s = 846.0
		r.y = r.track.deck_h(r.s, 0.0)
		var ev: Array = []
		r.trick.connect(func(n): ev.append(n))
		var sent := false
		var t := 0.0
		while r.s < 880.0 and t < 10.0:
			if tap > 0.0 and not sent and r.swing == 0 and r.swing_u() > tap:
				r.input.jump = true
				sent = true
			r.step(1.0 / 120.0)
			t += 1.0 / 120.0
		check(r.falls == 0 and "grab" in ev and ("swing_perfect" in ev) == (tap > 0.7), "vine with tap at %.2f: %s" % [tap, ev])
		spd.append(t)
	check(spd[2] < spd[0] and absf(spd[1] - spd[0]) < 0.05, "good timing pays: %s" % [spd])
	# النهر: التيار أسرع والدوامة أبطأ
	var tms := []
	for q in ["none", "flow", "whirl"]:
		var r := Runner.new(TrackData.new())
		if q != "flow":
			r.track.flows.clear()
		r.track.obstacles = r.track.obstacles.filter(func(o): return o.type == "whirl" and q == "whirl" and absf(float(o.s) - 502.0) < 1.0)
		r.start_race()
		r.speed = Runner.BASE_SPEED
		r.s = 476.0
		r.y = r.track.deck_h(r.s, 0.0)
		var t := 0.0
		while r.s < 520.0 and t < 10.0:
			if r.s < 503.0:
				r.x = 2.6 if q == "flow" else -2.6 if q == "whirl" else 2.6
			r.step(1.0 / 120.0)
			t += 1.0 / 120.0
		tms.append(t)
	check(tms[1] < tms[0] - 0.1 and tms[2] > tms[0] + 0.2, "river: current helps, whirlpool costs %s" % [tms])
	var g := Runner.new(TrackData.new())
	g.track.obstacles.clear()
	g.track.pits.clear()
	g.start_race()
	g.s = 40.0
	while g.s < 110.0:
		g.x = ForestTrack.trail_x(g.track.trails[0], g.s)
		g.step(1.0 / 120.0)
	check(g.glow >= 0.99, "following the fireflies fills the glow (%.2f)" % g.glow)
	for sd in range(3):
		var pr := Runner.new(TrackData.new())
		var lg := RaceLogic.new(pr, sd, 90 + sd)
		lg.ais[sd] = RacerAI.new(0.9, 0.2, sd)
		lg.start()
		var t2 := 0.0
		while t2 < 170.0 and not lg.runners.all(func(q2): return q2.state == Runner.State.FINISHED):
			lg.step(1.0 / 60.0)
			t2 += 1.0 / 60.0
		check(lg.runners.all(func(q2): return q2.state == Runner.State.FINISHED), "forest: everybody finishes (%.0f s)" % t2)
	TrackData.layout = 0


## الصحراء: نعام، بوابات، أبواب، أشواك، زوابع.
func test_desert_track() -> void:
	TrackData.layout = 8
	TrackData.gold = -1
	var d := TrackData.new()
	check(d.max_curvature() <= 1.0 / 19.5, "desert radius >= 19.5 m (k=%.4f)" % d.max_curvature())
	var map: Image = load("res://assets/desert/terrain.res")
	check(absf(float(map.get_meta("sig")) - ValleyTerrain.signature(d)) < 0.1, "desert terrain matches the track (run tools/bake_terrain.gd)")
	# البوابات: من كل موضع، كل سحبة تنقل بوابة واحدة، وبلا سحب ندخل ما أمامنا
	for w in [600.0, 1310.0]:
		var lk := -1
		var rk := -1
		for c in d.choices:
			if is_equal_approx(float(c.s0), w):
				if float(c.sg) < 0.0:
					lk = int(c.k)
				else:
					rk = int(c.k)
		for q in [[0.0, [], -1], [0.0, [-1], lk], [0.0, [1], rk], [-4.0, [], lk], [4.0, [], rk], [4.0, [-1], -1], [-4.0, [1], -1], [4.0, [-1, -1], lk], [-4.0, [1, 1], rk], [0.0, [1, -1], -1], [5.4, [1], rk]]:
			var r := Runner.new(TrackData.new())
			r.track.obstacles.clear()
			r.start_race()
			r.speed = Runner.BASE_SPEED
			r.s = w - 24.0
			r.x = q[0]
			r.y = r.track.deck_h(r.s, r.x)
			var i := 0
			for f in range(240):
				if f % 12 == 0 and i < q[1].size():
					r.input.swipe = q[1][i]
					i += 1
				r.step(1.0 / 120.0)
			var got := TrackData.br_of(r.s) if r.s >= TrackData.BR else -1
			check(got == int(q[2]) and r.falls == 0 and absf(r.x) < 6.0, "desert portal %.0f from x=%.1f swipes %s -> %d (got %d, x=%.1f)" % [w, q[0], q[1], q[2], got, r.x])
	# القفز على النعامة: أعلى، ورفرفة ثانية واحدة تطيل الطيران
	var air := []
	for q in [[100.0, false], [232.0, false], [232.0, true]]:
		var r := Runner.new(TrackData.new())
		r.track.obstacles.clear()
		r.track.pits.clear()
		r.start_race()
		r.speed = Runner.BASE_SPEED
		r.s = q[0]
		r.y = r.track.deck_h(r.s, 0.0)
		for f in range(20):
			r.step(1.0 / 120.0)
		var s0 := r.s
		r.input.jump = true
		r.step(1.0 / 120.0)
		for f in range(400):
			if q[1] and f in [40, 60]:
				r.input.jump = true
			r.step(1.0 / 120.0)
			if r.is_grounded():
				break
		air.append(r.s - s0)
	check(air[1] > air[0] * 1.1 and air[2] > air[1] * 1.25 and air[2] < air[1] * 2.2, "ostrich jumps farther, one flutter only: %s" % [air])
	# الأبواب والأشواك: تُصيب من في غير موضعه، وتترك طريقًا دائمًا
	for o in d.obstacles:
		if o.type == "door":
			check(float(o.amp) + Runner.DOOR_GAP <= d.half_w(o.s) + 0.01, "door opening stays on the road")
	for q in [["door", 1.0, 0], ["door", -1.0, 1], ["spikes", 0.7, 0], ["spikes", 0.0, 1]]:
		var r := Runner.new(TrackData.new())
		var o: Dictionary = r.track.obstacles.filter(func(v): return v.type == q[0])[0]
		r.track.obstacles = [o]
		r.start_race()
		r.speed = Runner.BASE_SPEED
		r.s = float(o.s) - 6.0
		var hit := false
		for f in range(70):
			r.time = 10.0
			if q[0] == "door":
				r.x = DesertTrack.door_x(o, r.time) + (3.4 if float(q[1]) < 0.0 else 0.0)
			else:
				r.x = 0.5 * (float(o.x0) + float(o.x1))
				r.time = (0.6 if float(q[1]) < 0.5 else 2.2) - float(o.phase) * 2.8 + 2.8
			r.y = r.track.deck_h(r.s, r.x)
			r.step(1.0 / 120.0)
			hit = hit or r.stumbles > 0
		check(hit == (int(q[2]) == 1), "desert %s %s" % [q[0], "hits" if int(q[2]) == 1 else "lets you pass"])
	for sd in range(3):
		var pr := Runner.new(TrackData.new())
		var lg := RaceLogic.new(pr, sd, 90 + sd)
		lg.ais[sd] = RacerAI.new(0.9, 0.2, sd)
		lg.start()
		var t2 := 0.0
		while t2 < 170.0 and not lg.runners.all(func(q2): return q2.state == Runner.State.FINISHED):
			lg.step(1.0 / 60.0)
			t2 += 1.0 / 60.0
		check(lg.runners.all(func(q2): return q2.state == Runner.State.FINISHED), "desert: everybody finishes (%.0f s)" % t2)
	TrackData.layout = 0


## البركان: حلقة من ثلاث لفات تتغير، عربات على السكك، مدّ حمم، وحجارة تسقط.
func test_volcano_track() -> void:
	TrackData.layout = 6
	TrackData.gold = -1
	var d := TrackData.new()
	var L := VolcTrack.L
	check(d.center(5.0).distance_to(d.center(5.0 + L)) < 0.1 and d.center(300.0).distance_to(d.center(300.0 + 2.0 * L)) < 0.1, "volcano: the loop really closes")
	check(d.center(62.0).distance_to(d.center(383.0)) > 8.0, "volcano: bridge clears the start straight")
	var sig: Array = []
	for q in range(3):
		var a: Array = []
		for p in d.pits:
			if p.s0 >= q * L and p.s0 < (q + 1) * L:
				a.append([int(p.s0 - q * L), p.mask])
		sig.append(str(a))
	check(sig[0] != sig[1] and sig[1] != sig[2], "volcano: every lap has a different road")
	var map: Image = load("res://assets/volcano/terrain.res")
	check(absf(float(map.get_meta("sig")) - ValleyTerrain.signature(d)) < 0.1, "volcano terrain matches the track (run tools/bake_terrain.gd)")
	# العربة: تركب وتنزل، وسحبة تنقل سكة واحدة تمامًا
	var r := Runner.new(TrackData.new())
	r.track.obstacles.clear()
	r.track.pits.clear()
	r.start_race()
	r.s = VolcTrack.CART[0] - 6.0
	r.speed = Runner.BASE_SPEED
	r.y = r.track.deck_h(r.s, 0.0)
	for q in range(200):
		r.step(1.0 / 120.0)
	check(r.carting and absf(r.x) < 0.3, "volcano: boards the cart (x=%.2f)" % r.x)
	r.input.swipe = 1
	for q in range(70):
		r.step(1.0 / 120.0)
	check(absf(r.x - 4.0) < 0.35, "volcano: one swipe = one rail (x=%.2f)" % r.x)
	r.input.swipe = 1
	for q in range(70):
		r.step(1.0 / 120.0)
	check(absf(r.x - 4.0) < 0.35, "volcano: no rail beyond the last (x=%.2f)" % r.x)
	r.input.swipe = -1
	for q in range(1300):
		r.step(1.0 / 120.0)
		if not r.carting:
			break
	check(not r.carting and absf(r.x) < 0.6 and r.falls == 0, "volcano: leaves the cart (s=%.0f x=%.2f)" % [r.s, r.x])
	# مدّ الحمم: يلسع من يبقى أسفل، ولا يمس الممشى العلوي
	for up in [false, true]:
		var b := Runner.new(TrackData.new())
		b.track.obstacles.clear()
		b.track.pits.clear()
		b.start_race()
		b.s = L + 36.0
		b.x = 4.0 if up else -4.0
		b.y = b.track.deck_h(b.s, b.x)
		b.speed = 12.0
		var bev: Array = []
		b.trick.connect(func(n): bev.append(n))
		for q in range(int(VolcTrack.FLOOD_T * 120.0)):
			b.step(1.0 / 120.0)
			b.s = minf(b.s, L + 70.0)
		check(("burn" in bev) != up, "volcano: flood burns only the low street (up=%s)" % up)
	# سباق كامل من أربعة
	for sd in range(3):
		var pr := Runner.new(TrackData.new())
		var lg := RaceLogic.new(pr, sd, 90 + sd)
		lg.ais[sd] = RacerAI.new(0.9, 0.2, sd)
		lg.start()
		var t := 0.0
		while t < 170.0 and not lg.runners.all(func(q2): return q2.state == Runner.State.FINISHED):
			lg.step(1.0 / 60.0)
			t += 1.0 / 60.0
		check(lg.runners.all(func(q2): return q2.state == Runner.State.FINISHED), "volcano: everybody finishes (%.0f s)" % t)
	TrackData.layout = 0


## المستويات الثلاثة: منافسو الصعب أسرع من المتوسط، والمتوسط أسرع من السهل.
func test_difficulty() -> void:
	TrackData.gold = -1
	for lay in [4, 5, 6, 7, 8, 9]:
		TrackData.layout = lay
		var tm: Array = []
		for lv in range(3):
			RaceLogic.level = lv
			var T := 0.0
			for sd in range(3):
				var pr := Runner.new(TrackData.new())
				var lg := RaceLogic.new(pr, 0, 40 + sd)
				lg.ais[0] = RacerAI.new(0.85, 0.3, sd)      # لاعب ثابت المستوى
				lg.start()
				var t := 0.0
				while t < 170.0 and not lg.runners.all(func(r2): return r2.state == Runner.State.FINISHED):
					lg.step(1.0 / 60.0)
					t += 1.0 / 60.0
				for i in range(1, 4):
					T += lg.runners[i].finish_time if lg.runners[i].state == Runner.State.FINISHED else 170.0
			tm.append(snappedf(T / 9.0, 0.1))
		check(tm[0] > tm[1] + 1.5 and tm[1] > tm[2] + 1.0, "layout %d levels really differ (easy, medium, hard): %s" % [lay, tm])
	RaceLogic.level = 1
	TrackData.layout = 0


func test_valley_track() -> void:
	# السقوط في ثغرة الجسر يُحسب سريعًا حتى لو انزلق اللاعب تحت الألواح
	TrackData.layout = 4
	var fr := Runner.new(TrackData.new())
	fr.track.obstacles.clear()
	fr.start_race()
	fr.s = 247.5
	fr.x = -4.0
	fr.speed = 14.0
	fr._grounded = false
	fr.y = fr.track.deck_h(247.5, -4.0) - 0.7
	var back := -1.0
	for i in range(480):
		fr.step(1.0 / 120.0)
		if fr.falls == 1 and fr.state == Runner.State.RUN:
			back = i / 120.0
			break
	TrackData.layout = 0
	check(back > 0.0 and back < 2.6, "fall under the bridge deck respawns fast (%.1f s)" % back)
	TrackData.layout = 4
	var d := TrackData.new()
	TrackData.layout = 0
	check(d.max_curvature() <= 1.0 / 23.0, "valley radius >= 23 m (k=%.4f)" % d.max_curvature())
	# حيث يمر المسار فوق نفسه: ارتفاع كافٍ بين الطبقتين
	var clear := 99.0
	for i in range(0, 1440, 4):
		for j in range(i + 60, 1440, 4):
			var a := d.center(float(i))
			var b := d.center(float(j))
			if Vector2(a.x - b.x, a.z - b.z).length() < 15.0:
				clear = minf(clear, absf(d.road_y(float(i)) - d.road_y(float(j))))
	check(clear > 9.0, "stacked track layers keep headroom (%.1f m)" % clear)
	var map: Image = load("res://assets/valley/terrain.res")
	check(absf(float(map.get_meta("sig")) - ValleyTerrain.signature(d)) < 0.1, "terrain map matches the track (run tools/bake_terrain.gd)")
	# كل منصة إطلاق توصل حتى المتعثر إلى الضفة الأخرى
	for l in d.launches:
		TrackData.layout = 4
		var lr := Runner.new(TrackData.new())
		lr.track.obstacles.clear()
		lr.start_race()
		lr.s = float(l.s) - 1.0
		lr.y = lr.track.deck_h(lr.s, 0.0)
		lr.speed = 5.0
		for i in range(300):
			lr.step(1.0 / 120.0)
			if lr.is_grounded() and lr.s > float(l.g1):
				break
		TrackData.layout = 0
		check(lr.falls == 0 and lr.s > float(l.g1), "launch at %.0f always lands (s=%.0f falls=%d)" % [l.s, lr.s, lr.falls])
	var hs := d.hazard_stats()
	check(hs.last <= 1366.0, "valley final straight is hazard-free (last %.0f)" % hs.last)
	var rl := _bot_route(false, false, 1.0, 7, 4)
	var rh := _bot_route(true, true, 1.0, 7, 4)
	check(rl.finish > 0.0 and rl.falls <= 1, "valley low route finishes (t=%.1f, falls=%d)" % [rl.finish, rl.falls])
	check(rh.finish > 0.0 and rh.falls <= 1, "valley high route finishes (t=%.1f, falls=%d)" % [rh.finish, rh.falls])
	check(rh.finish < rl.finish - 0.3, "valley cliff path is faster (%.1f vs %.1f)" % [rh.finish, rl.finish])


# ------------------------------------------------------------------ حلبة التفرعات (layout 2، تجريبية)
func _bot_route(high_a: bool, high_b: bool, skill: float, seed_v: int, lay := 2) -> Dictionary:
	TrackData.layout = lay
	var tr := TrackData.new()
	var r := Runner.new(tr)
	var ai := RacerAI.new(skill, 0.0, seed_v)
	ai._routes = {"A": high_a, "B": high_b, "A*": false, "B*": false, "C*": false, "D*": false}
	r.start_race()
	var t := 0.0
	var max_y := -99.0
	var min_y := 99.0
	var mA0 := -1.0
	var mA1 := -1.0
	while t < 160.0 and r.state != Runner.State.FINISHED:
		ai.update(1.0 / 120.0, r, [])
		r.step(1.0 / 120.0)
		t += 1.0 / 120.0
		max_y = maxf(max_y, tr.center(r.s).y + r.y)
		min_y = minf(min_y, tr.center(r.s).y + r.y)
		if mA0 < 0.0 and r.s >= 262.0:
			mA0 = t
		if mA1 < 0.0 and r.s >= 420.0:
			mA1 = t
	TrackData.layout = 0
	return {"finish": r.finish_time if r.state == Runner.State.FINISHED else -1.0, "falls": r.falls, "stum": r.stumbles, "a_time": mA1 - mA0, "span": max_y - min_y}


func test_branch_track() -> void:
	TrackData.layout = 2
	var d := TrackData.new()
	check(d.has_heights and d.forks.size() == 2 and d.tunnels.size() == 2, "branch layout: 2 forks, 2 tunnels")
	# ارتفاعات حقيقية: العمود العلوي أعلى من السفلي بمقدار ≥ 6 م في ذروة التفرع
	check(d.deck_h(340.0, -4.0) - d.deck_h(340.0, 4.0) >= 6.5, "fork A: high lane is >= 6.5 m above low lane")
	check(d.deck_h(780.0, 4.0) - d.deck_h(780.0, -4.0) >= 5.5, "fork B: high lane is >= 5.5 m above low lane")
	check(not d.solid_at(300.0, 0.0) and d.solid_at(340.0, 0.0), "fork A: divider void with a drop/crossing window at 340")
	check(d.ceiling_at(330.0, 4.0) < 10.0 and d.ceiling_at(330.0, -4.0) == INF, "tunnel ceiling only over the low lane")
	var cl := 0.0
	for i in range(0, 1000, 5):
		cl = maxf(cl, absf(d.center(float(i) + 5.0).y - d.center(float(i)).y) / 5.0)
	check(cl < 0.20, "centerline slope stays comfortable (max %.3f)" % cl)
	TrackData.layout = 0
	# مسارات مفروضة: كلها تُنهى بلا سقوط، والعلوي أسرع (جائزة السرعة)
	var rl := _bot_route(false, false, 1.0, 7)
	var rh := _bot_route(true, true, 1.0, 7)
	check(rl.finish > 0.0 and rl.falls == 0, "tunnel/low route finishes cleanly (t=%.1f, falls=%d)" % [rl.finish, rl.falls])
	check(rh.finish > 0.0 and rh.falls == 0, "high/shortcut route finishes cleanly (t=%.1f, falls=%d)" % [rh.finish, rh.falls])
	check(rh.finish < rl.finish - 1.5, "shortcut gives a time reward (%.1fs vs %.1fs)" % [rh.finish, rl.finish])
	check(rh.span > 8.0, "real vertical range experienced (%.1f m)" % rh.span)
	# 8 متسابقين على الحلبة المتفرعة
	TrackData.layout = 2
	var pr := Runner.new(TrackData.new())
	var logic := RaceLogic.new(pr, 3, 321)
	logic.start()
	var pai := RacerAI.new(0.85, 0.4, 5)
	var t := 0
	var bad_rank := 0
	var used_high := {"A": 0, "B": 0}
	for i in range(RaceLogic.RACERS):
		var a = logic.ais[i]
		if a != null:
			pass
	while t < 120 * 240:
		pai.update(1.0 / 120.0, pr, logic.runners)
		logic.step(1.0 / 120.0)
		t += 1
		if t % 120 == 0:
			var st := logic.standings()
			var prev_s := 1e9
			var unfinished_ok := true
			for k in st:
				var rr := logic.runners[k]
				if rr.state != Runner.State.FINISHED:
					if rr.s > prev_s + 0.001:
						unfinished_ok = false
					prev_s = rr.s
			if not unfinished_ok:
				bad_rank += 1
		var all_done := true
		for rr in logic.runners:
			if rr.state != Runner.State.FINISHED:
				all_done = false
		if all_done:
			break
	var fin := 0
	var falls := 0
	for rr in logic.runners:
		if rr.state == Runner.State.FINISHED:
			fin += 1
		falls += rr.falls
	for i in range(RaceLogic.RACERS):
		var a = logic.ais[i]
		if a != null:
			for k in ["A", "B"]:
				if a._routes.get(k, false):
					used_high[k] += 1
	TrackData.layout = 0
	check(fin >= RaceLogic.RACERS - 1, "branch: >= 7/8 racers finish (finished=%d, falls=%d, t=%.0fs)" % [fin, falls, float(t) / 120.0])
	check(bad_rank == 0, "branch: rank order consistent with distance (violations=%d)" % bad_rank)
	check(used_high.A > 0 and used_high.A < 7, "AI splits between routes at fork A (high=%d/7)" % used_high.A)


func test_missions() -> void:
	Missions.reset_for_tests()
	check(Missions.progress("day", 0) == 0, "missions: starts at 0")
	for i in range(3):
		Missions.report_race(2 if i < 2 else 1, 106.0)
	check(Missions.is_done("day", 0), "missions: 3 races done")
	check(Missions.is_done("day", 1), "missions: win done")
	check(Missions.is_done("day", 3), "missions: fast done (<110s)")
	check(not Missions.is_done("week", 3), "missions: weekly fast needs <102s")
	check(Missions.claim("day", 0) == 50, "missions: claim pays reward")
	check(Missions.claim("day", 0) == 0, "missions: no double claim")
	check(Missions.claim("day", 2) == 0, "missions: unfinished can't be claimed")
	Missions.add("coins", 60)
	check(Missions.progress("day", 2) == 50, "missions: progress capped at goal")
	check(not Missions.chest_ready("day"), "chest: not ready at start")
	for i in range(6):
		Missions.add("races", 99)
		Missions.add("wins", 99)
		Missions.add("coins", 999)
		Missions.add("ability", 99)
		Missions.add("hits", 99)
	Missions.report_race(1, 30.0)
	for i in range(6):
		Missions.claim("day", i)
	check(Missions.chest_ready("day"), "chest: ready after all claimed")
	var rw := Missions.open_chest("day")
	check(int(rw.get("gems", 0)) == 3, "chest: gives 3 gems")
	check(Missions.open_chest("day").is_empty(), "chest: opens once")
	Missions.reset_for_tests()


func test_ranking() -> void:
	Ranking.reset_for_tests()
	Ranking.start_cup(0)
	for i in range(3):
		Ranking.report_race(1, 10)
	check(Ranking.cup_done(0), "tournament: 3 races complete cup 1")
	check(Ranking.score(true) == 330, "ranking: points = rank bonus + coins")
	check(Ranking.claim_cup(0) == 500, "tournament: claim pays 500")
	check(Ranking.claim_cup(0) == 0, "tournament: no double claim")
	Ranking.report_race(2, 0)
	check(Ranking.cup_progress(1) == 0, "tournament: other cups untouched")
	Ranking.reset_for_tests()


# ------------------------------------------------------------------ حلبة الشلالات (layout 3)
func test_waterfall_track() -> void:
	TrackData.layout = 3
	var d := TrackData.new()
	TrackData.layout = 0
	check(d.has_heights and d.forks.size() == 1 and d.tunnels.size() == 1, "waterfall layout: 1 fork with a tunnel")
	check(d.canyon.size() == 2, "waterfall layout: two canyon bridges")
	var big := 0
	for p in d.pits:
		if float(p.s1) - float(p.s0) >= 8.0 and int(p.mask) == 7:
			big += 1
	check(big >= 2, "waterfall layout: two full-width waterfall jumps (%d)" % big)
	check(d.max_curvature() <= 1.0 / 50.0, "waterfall layout radius >= 50 m (k=%.4f)" % d.max_curvature())
	check(d.min_self_distance() >= 60.0, "waterfall layout never nears itself (%.1f m)" % d.min_self_distance())
	var cl := 0.0
	for i in range(0, 1000, 5):
		cl = maxf(cl, absf(d.center(float(i) + 5.0).y - d.center(float(i)).y) / 5.0)
	check(cl < 0.20, "waterfall centerline slope comfortable (max %.3f)" % cl)
	var hs := d.hazard_stats()
	check(hs.min_gap >= 4.0, "waterfall hazards spaced >= 4 m (fork lanes are separate) (min %.1f)" % hs.min_gap)
	check(hs.last <= 1366.0, "waterfall final straight is hazard-free (last %.0f)" % hs.last)
	var rl := {}
	var rh := {}
	for sd in [7, 8, 9]:      # متوسط ثلاثة سباقات: تعثر واحد عابر لا يحكم على طريق كامل
		var a := _bot_route(false, false, 1.0, sd, 3)
		var b := _bot_route(true, true, 1.0, sd, 3)
		for k in a:
			rl[k] = float(rl.get(k, 0.0)) + float(a[k]) / 3.0
			rh[k] = float(rh.get(k, 0.0)) + float(b[k]) / 3.0
	check(rl.finish > 0.0 and rl.falls <= 1.0, "waterfall low/tunnel route finishes (t=%.1f, falls=%.1f)" % [rl.finish, rl.falls])
	check(rh.finish > 0.0 and rh.falls <= 1.0, "waterfall high route finishes (t=%.1f, falls=%.1f)" % [rh.finish, rh.falls])
	check(rh.finish < rl.finish - 0.3, "waterfall shortcut is faster (%.1f vs %.1f, stumbles %d vs %d)" % [rh.finish, rl.finish, rh.stum, rl.stum])
	TrackData.layout = 0


func test_prop_clearance() -> void:
	# كل عنصر زينة يبقى خارج مساحة القيادة (حافة اللوحة ≥ 7.2 م من المحور، أو ≥ 5.5 م للأشجار شفافة الزوايا)
	for k in WaterfallArt.SIZE.keys():
		if k in ["gate", "beam", "hammer_head", "crate", "log", "pad", "vine1", "vine2", "vine3", "fence", "rope", "arrows", "sign", "sign_right", "lamp", "tent"]:
			continue
		var w: float = float(WaterfallArt.SIZE[k][0])
		for sc in [0.45, 1.0, 1.6]:
			var xm := WaterfallArt._xmin(k, sc)
			var edge: float = xm - w * sc * 0.5
			var lim := 5.5 if k in ["oak", "pine", "pink_tree"] else 7.2
			check(edge >= lim, "prop %s x%.2f clears the road (edge %.1f)" % [k, sc, edge])


func test_abilities() -> void:
	for pid in Characters.LIST:
		check(Characters.is_playable(pid) and Foxy.has_model(pid), "%s is playable with a model" % pid)
		var rv := Characters.rivals_for(pid, 3)
		check(rv.size() == 3 and not rv.has(pid) and not Characters.rivals_for(pid, 3, 7).has(pid), "rivals exclude %s: %s" % [pid, rv])
	var peak := {}
	for pid in ["fox", "robo"]:
		var r := Runner.new(TrackData.new())
		r.ability = pid
		r.start_race()
		for i in range(60):
			r.step(1.0 / 120.0)
		r.input.special = true
		var top := 0.0
		for i in range(150):
			r.step(1.0 / 120.0)
			top = maxf(top, r.y - r.track.deck_h(r.s, r.x))
		peak[pid] = top
		check(r.t_dash_cd > 0.0, "%s ability starts its cooldown" % pid)
	check(peak["robo"] > 3.0 and peak["fox"] < 1.0, "rocket jump rises high (%.1f m), dash stays low" % peak["robo"])
	_test_new_abilities()
	# اللكمة الخارقة تصيب خصمًا على بُعد لا تبلغه اللكمة العادية، وتنتهي بعد ضربة واحدة
	for pid in ["fox", "bombo"]:
		var pr := Runner.new(TrackData.new())
		pr.ability = pid
		var lg := RaceLogic.new(pr, 3, 5)
		lg.start()
		for i in range(RaceLogic.RACERS):
			lg.ais[i] = null
			lg.runners[i].x = 5.0
			lg.runners[i].s = 20.0
			lg.runners[i].speed = 13.0
		pr.s = 50.0
		pr.x = 0.0
		lg.runners[0].s = 53.4
		lg.runners[0].x = 0.0
		if pid == "bombo":
			pr.input.special = true
		else:
			pr.input.punch = true
		for i in range(40):
			lg.step(1.0 / 120.0)
		check((lg.runners[0].times_hit == 1) == (pid == "bombo"), "%s hits a rival 3.4 m ahead: %d" % [pid, lg.runners[0].times_hit])
		check(not pr.super_punch, "super punch ends after one strike (%s)" % pid)


## متسابقان على أرض خالية: 0 صاحب القدرة، 1 خصم؛ الباقي بعيدون.
func _ability_pair(pid: String, ds: float, dx := 0.0) -> RaceLogic:
	var pr := Runner.new(TrackData.new())
	pr.ability = pid
	var lg := RaceLogic.new(pr, 0, 5)
	lg.start()
	for i in range(RaceLogic.RACERS):
		lg.ais[i] = null
		lg.runners[i].track.obstacles.clear()
		lg.runners[i].speed = Runner.BASE_SPEED
		lg.runners[i].s = 50.0 if i == 0 else (50.0 + ds if i == 1 else 20.0 - i * 6.0)
		lg.runners[i].x = dx if i == 1 else 0.0
	return lg


func _test_new_abilities() -> void:
	# أشرطة السرعة صادقة: من شريطه أطول أسرع فعلًا
	var sp := {}
	for pid in Characters.LIST:
		var rs := Runner.new(TrackData.new())
		rs.set_character(pid)
		sp[pid] = rs.k_speed
	var honest := true
	for a in sp:
		for b in sp:
			if int(Characters.stats(a)[0]) > int(Characters.stats(b)[0]) and sp[a] <= sp[b]:
				honest = false
	check(honest, "speed bars match real speed: %s" % sp)
	# الميزات الدائمة
	var ar := Runner.new(TrackData.new())
	ar.set_character("arthur")
	ar.start_race()
	check(not ar.take_hit() and ar.state != Runner.State.STUMBLE, "arthur shield blocks first hit")
	ar.t_invuln = 0.0
	check(ar.take_hit() and ar.state == Runner.State.STUMBLE, "arthur shield is spent after one hit")
	var bm := Runner.new(TrackData.new())
	bm.set_character("bombo")
	bm.start_race()
	bm.take_hit()
	check(bm.t_stumble < Runner.STUMBLE_TIME * 0.6, "bombo recovers faster")
	for pid in Characters.LIST:
		check(Characters.TRAIT.has(pid), "trait for %s" % pid)
	for pid in ["dino", "arthur"]:
		var lg := _ability_pair(pid, 5.0)
		lg.runners[0].input.special = true
		lg.step(1.0 / 120.0)
		check(lg.runners[1].t_slow > 0.0 and lg.runners[2].t_slow <= 0.0 and lg.runners[0].t_slow <= 0.0, "%s slows only the near rival" % pid)
	var lt := _ability_pair("lulu", -6.0)
	lt.runners[0].input.special = true
	for i in range(80):
		lt.step(1.0 / 120.0)
	check(lt.runners[1].t_slip > 0.0 and lt.runners[0].t_slip <= 0.0, "lulu trap catches the follower, not her")
	var lk := _ability_pair("kung", -2.0)
	lk.runners[0].input.special = true
	lk.step(1.0 / 120.0)
	lk.runners[1].input.punch = true
	for i in range(40):
		lk.step(1.0 / 120.0)
	check(lk.runners[0].times_hit == 0 and lk.runners[1].times_hit == 1, "kung returns the punch")
	var lb := _ability_pair("batboot", -2.0)
	lb.runners[0].input.special = true
	lb.step(1.0 / 120.0)
	lb.runners[1].input.punch = true
	for i in range(40):
		lb.step(1.0 / 120.0)
	check(lb.runners[0].times_hit == 0 and lb.runners[0].state == Runner.State.SLIDE, "batboot slide resists the punch")
	var rb := _ability_pair("bibo", 20.0).runners[0]
	rb.input.special = true
	var hop := []      # ارتفاع كل وثبة
	var top := 0.0
	for i in range(200):
		rb.step(1.0 / 120.0)
		var hh := rb.y - rb.track.deck_h(rb.s, rb.x)
		if i > 0 and top > 0.3 and (hh < 0.02 or rb.hops == 0 and hop.is_empty()):
			hop.append(top)
			top = 0.0
		top = maxf(top, hh)
	check(hop.size() == 2 and hop[1] > hop[0] + 0.5 and hop[0] > 0.9, "bibo hops twice by himself, the second one higher %s" % [hop])
	# التصدي: المنافس يرفع قبضته، واللاعب يضغط زر اللكم
	for tap in [-1, 12, 40, 62]:      # بلا ضغط، مبكر مع بداية الرفع، في الوقت، متأخر بعد الإصابة
		RaceLogic.level = 1
		var lp := _ability_pair("fox", -1.6)
		lp.runners[1].wind_up(0.38)
		for i in range(80):
			if i == tap:
				lp.runners[0].input.punch = true
			lp.step(1.0 / 100.0)
		var saved: bool = lp.runners[0].times_hit == 0 and lp.runners[1].times_hit == 1
		check(saved == (tap == 40), "parry: tap at frame %d (you %d, rival %d)" % [tap, lp.runners[0].times_hit, lp.runners[1].times_hit])
	for pid in ["fox", "zain"]:
		var rz := _ability_pair(pid, 20.0).runners[0]
		rz.track.obstacles.append({"type": "log", "s": 56.0, "s0": 55.6, "s1": 56.4, "x": 0.0, "x0": -2.0, "x1": 2.0, "y0": 0.0, "y1": 0.8, "alive": true})
		rz.input.special = true
		for i in range(80):
			rz.step(1.0 / 120.0)
		check((rz.stumbles == 0) == (pid == "zain"), "%s vs log during ability: %d stumbles" % [pid, rz.stumbles])


func test_rewards_and_costumes() -> void:
	# كل زي له مجسم ونسيج وصورة، وعلى الهيكل المشترك
	var bad := []
	var heavy := 0
	for id in Characters.LIST:
		for k in range(0, Rewards.COSTUMES_N + 1):
			if not CharMeshes.has(id, k) or not ResourceLoader.exists(CharMeshes.path(id, k) + ".webp"):
				bad.append("%s_%d" % [id, k])
				continue
			var m := CharMeshes.mesh(id, k)
			var tri: int = m.surface_get_array_index_len(0) / 3
			heavy = maxi(heavy, tri)
			var ab := m.get_aabb()
			if ab.size.y < 1.4 or ab.size.y > 2.6 or m.surface_get_format(0) & Mesh.ARRAY_FORMAT_BONES == 0:
				bad.append("%s_%d size %s" % [id, k, ab.size])
			if k > 0 and Characters.look(id, k) == Characters.portrait(id):
				bad.append("%s_%d picture" % [id, k])
	check(bad.is_empty(), "84 outfits are complete (%s)" % str(bad))
	check(heavy < 16000, "heaviest outfit has %d triangles" % heavy)
	# الشراء واللبس
	var st = root.get_node_or_null("Settings")
	var own := st == null
	if own:      # وضع السكربت لا يحمّل الـ autoload
		st = load("res://scripts/autoload/Settings.gd").new()
		st.name = "Settings"
		root.add_child(st)
		await get_tree().process_frame
	Rewards.reset_for_tests()
	st.total_coins = 1000
	st.gems = 0
	st.xp = 0
	check(Rewards.buy("ziko", 1) == Rewards.price(1) - 1000 and not Rewards.owns("ziko", 1) and st.total_coins == 1000, "costume purchase refused without enough coins")
	st.total_coins = 6000
	check(Rewards.buy("ziko", 1) == 0 and Rewards.owns("ziko", 1) and Rewards.worn("ziko") == 1 and st.total_coins == 6000 - Rewards.price(1), "costume bought, paid and worn")
	Rewards.wear("ziko", 3)
	check(Rewards.worn("ziko") == 1, "a costume that is not owned cannot be worn")
	Rewards.wear("ziko", 0)
	check(Rewards.worn("ziko") == 0 and Rewards.worn("fox") == 0, "back to the default outfit")
	check(Rewards.buy("ziko", 1) == 0 and st.total_coins == 6000 - Rewards.price(1), "an owned costume is never paid twice")
	Rewards._loaded = false
	check(Rewards.owns("ziko", 1) and Rewards.worn("ziko") == 1, "owned costumes survive a restart")
	# الآثار والتعابير
	for kind in ["trail", "emote"]:
		var lst := Extras.list(kind)
		check(lst.size() == 8 and int(lst[0].price) == 0, "%s list has eight entries, first one free" % kind)
		for k in range(lst.size()):
			check((k < CostumeStoreScreen.SHOT_T.size() and k < CostumeStoreScreen.SHOT_YAW.size() if kind == "emote" else Extras.icon(kind, k) != null) and str(lst[k].name) != "", "%s %d has an icon and a name" % [kind, k])
		st.total_coins = 100
		check(Rewards.buy_extra(kind, 3) == int(lst[3].price) - 100 and not Rewards.has_extra(kind, 3), "%s refused without enough coins" % kind)
		st.total_coins = 9000
		check(Rewards.buy_extra(kind, 3) == 0 and Rewards.equipped(kind) == 3 and st.total_coins == 9000 - int(lst[3].price), "%s bought and equipped" % kind)
		Rewards.equip(kind, 5)
		check(Rewards.equipped(kind) == 3, "a %s that is not owned cannot be equipped" % kind)
		Rewards.equip(kind, 0)
		check(Rewards.equipped(kind) == 0 and Rewards.buy_extra(kind, 3) == 0 and st.total_coins == 9000 - int(lst[3].price), "an owned %s is never paid twice" % kind)
	for k in range(1, Extras.EMOTES.size()):
		for q in range(0, 40):
			var ps := CharMoves.shared(k, q * 0.08)
			for lm in ["r", "l", "lr", "ll"]:
				if ps.has(lm) and (not (ps[lm][0] as Vector3).is_finite() or (ps[lm][0] as Vector3).length() < 0.5):
					check(false, "emote %d limb %s is valid at %.2f" % [k, lm, q * 0.08])
			if (ps.pos as Vector3).y < -0.25 or (ps.pos as Vector3).y > 1.4:
				check(false, "emote %d stays near the ground" % k)
	for k in range(1, Extras.TRAILS.size()):
		var tf := TrailFx.make(k)
		root.add_child(tf)
		for q in range(60):
			tf.tick(0.033, Vector3(sin(q * 0.1), 0, -q * 0.4), Vector3.RIGHT, true, q > 30)
		check(tf._pts.size() <= TrailFx.N and tf._pow > 0.9 and tf._im.get_surface_count() == 1, "trail %d draws one strip" % k)
		tf.tick(0.033, Vector3(0, 0, 90), Vector3.RIGHT, true)
		check(tf._pts.size() == 2, "trail %d restarts after a respawn" % k)
		tf.free()
	check(TrailFx.make(0) == null, "no trail node when none is chosen")
	# جوائز السباق والصندوق
	Rewards.reset_for_tests()
	st.total_coins = 0
	st.xp = 0
	var a := Rewards.race(1, 40, 1)
	var b := Rewards.race(4, 40, 1)
	check(int(a.bonus) > int(b.bonus) and int(a.gems) == 1 and int(b.gems) == 0 and int(a.stars) == 3 and int(b.stars) == 1, "better places pay more (%s / %s)" % [a, b])
	check(st.total_coins == 80 + int(a.bonus) + int(b.bonus), "race coins and place bonus are paid once")
	check(Rewards.open_chest().is_empty(), "no chest before ten stars")
	for i in range(2):
		Rewards.race(1, 0)
	check(Rewards.chests() == 1 and Rewards.stars() == 0, "ten stars make a chest (%d stars, %d chests)" % [Rewards.stars(), Rewards.chests()])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var c0: int = st.total_coins
	var loot := Rewards.open_chest(rng)
	check(not loot.is_empty() and st.total_coins > c0 and Rewards.chests() == 0, "the chest pays %s" % str(loot))
	st.gems = Rewards.CHEST_GEMS - 1
	check(Rewards.buy_box().is_empty() and st.gems == Rewards.CHEST_GEMS - 1, "box of the day refused without enough gems")
	var honest := true
	var suits := 0
	for d in range(400):      # ما يُعرض هو ما يُسلَّم، مرة في اليوم، حتى بعد نفاد الأزياء
		Rewards.now_override = 86400.0 * (30000 + d) + 40000.0
		st.gems = 25
		var shown := Rewards.box()
		var same := shown.hash() == Rewards.box().hash()
		var cb: int = st.total_coins
		var paid := Rewards.buy_box()
		honest = honest and same and paid.hash() == shown.hash() and st.gems == 25 - Rewards.CHEST_GEMS and st.total_coins == cb + int(shown[-1].n) and Rewards.buy_box().is_empty() and st.gems == 15 and Rewards.box().hash() == shown.hash()
		for it in shown:
			suits += int(it.t == "costume")
	Rewards.now_override = -1.0
	check(honest and suits >= 40, "box of the day: shows exactly what it gives, once a day (%d costumes)" % suits)
	Rewards._d.owned = {}
	var got := 0
	for i in range(80):      # لا يتكرر زي، وتنفد الأزياء دون خطأ
		Rewards._d.chests = 1
		for it in Rewards.open_chest(rng):
			got += int(it.t == "costume")
	check(got >= 10 and got <= 72, "80 chests gave %d costumes" % got)
	for id in Characters.LIST:
		for k in range(1, 7):
			Rewards.unlock(id, k)
	check(Rewards.random_costume(rng).is_empty(), "no costume left to give when all are owned")
	# الهدية اليومية: سبعة أيام متتالية، ثم العودة إلى البداية عند الانقطاع
	Rewards.reset_for_tests()
	var day := 86400.0
	for d in range(7):
		Rewards.now_override = day * (20000 + d) + 3600.0 * 5
		check(Rewards.daily_ready() and Rewards.daily_index() == d and Rewards.daily_done() == d, "day %d of the streak is ready" % (d + 1))
		var g := Rewards.claim_daily(rng)
		check(not g.is_empty() and not Rewards.daily_ready() and Rewards.claim_daily().is_empty(), "day %d paid once" % (d + 1))
		if d == 6:
			check(g.any(func(x): return x.t == "costume"), "the seventh day always gives a costume")
			check(Rewards.daily_done() == 7, "all seven days show as done")
	Rewards.now_override = day * 20007 + 3600.0 * 5
	check(Rewards.daily_index() == 0 and Rewards.daily_done() == 0, "a new week starts from day one")
	Rewards.claim_daily(rng)
	Rewards.now_override = day * 20010
	check(Rewards.daily_ready() and Rewards.daily_index() == 0, "missing a day restarts the streak")
	Rewards.now_override = -1.0
	# المستوى لا يهبط عند الشراء، وجوائزه بالترتيب
	Rewards.reset_for_tests()
	st.xp = Rewards.XP_PER_LEVEL * 4 + 10
	st.total_coins = 9000
	var l0 := Rewards.player_level()
	Rewards.buy("fox", 1)
	check(Rewards.player_level() == l0 and l0 == 5, "spending coins keeps the level (%d)" % l0)
	var n := 0
	var gems0: int = st.gems
	while Rewards.level_ready() and n < 20:
		Rewards.claim_level(rng)
		n += 1
	check(n == 4 and st.gems == gems0 + 5, "four level rewards claimed in order (%d)" % n)
	Rewards.reset_for_tests()
	Rewards.save()
	st.total_coins = 0
	st.gems = 0
	st.xp = 0
	Rewards.reset_for_tests()
	if own:
		st.queue_free()


## إيقاع السباق يتصاعد، والتحويل بين الزمنين متعاكس تمامًا.
func test_pace() -> void:
	for k in range(3):
		var p := Pace.new(k)
		var ok := true
		var last := 0.0
		for i in range(1, 400):
			var tau := i * 0.5
			ok = ok and absf(p.real(p.sim(tau)) - tau) < 0.0005 and p.sim(tau) > last and p.at(tau) >= p.at(tau - 0.5)
			last = p.sim(tau)
		check(ok and p.at(0.0) < p.at(100.0), "pace %d: rises from %.2f to %.2f and converts both ways" % [k, p.at(0.0), p.at(100.0)])


## سباق من لفتين في كل حلبة: الكل يصل، والتقدم لا ينقطع عند القوس، والترتيب يحسب اللفات، والصناديق والعملات تعود.
func test_laps() -> void:
	for lay in [4, 5, 6, 7, 8, 9]:
		TrackData.layout = lay
		TrackData.gold = 0
		var one := 0.0
		for laps in [1, 2]:
			TrackData.LAPS = laps
			var pr := Runner.new(TrackData.new())
			var lg := RaceLogic.new(pr, 0, 41)
			var ids := ["fox", "ziko", "dino", "kung", "robo", "bibo"]
			for i in range(RaceLogic.RACERS):
				lg.runners[i].set_character(ids[i])
			var passed := [0, 0, 0, 0, 0, 0]
			var refill := [true]
			for i in range(RaceLogic.RACERS):
				lg.runners[i].lap_started.connect(func(_l: int):
					passed[i] += 1
					refill[0] = refill[0] and not lg.runners[i].coin_alive.has(0) and lg.runners[i].track.obstacles.all(func(o): return o.alive))
			lg.start()
			var pai := RacerAI.new(0.9, 0.5, 7)
			var last := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
			var jump := 0.0
			var back := 0.0
			var t := 0.0
			var ava := [0]
			lg.avalanche_started.connect(func(): ava[0] += 1)
			while t < 500.0:
				pai.update(1.0 / 60.0, pr, lg.runners)
				lg.step(1.0 / 60.0)
				t += 1.0 / 60.0
				var done := 0
				for i in range(RaceLogic.RACERS):
					var r := lg.runners[i]
					if t > 0.5 and r.state != Runner.State.FINISHED and absf(r.prog() - last[i]) > 0.0:
						jump = maxf(jump, r.prog() - last[i])
						back = minf(back, r.prog() - last[i])
					last[i] = r.prog()
					done += int(r.state == Runner.State.FINISHED)
				if done == RaceLogic.RACERS:
					break
			var fin := lg.runners.map(func(r): return snappedf(r.finish_time, 0.1))
			if laps == 1:
				one = pr.finish_time
				check(fin.min() > 0.0, "laps %d x1: all finish %s" % [lay, fin])
			else:
				check(fin.min() > 0.0 and passed.min() == 1 and passed.max() == 1, "laps %d x2: all finish after one warp each %s %s" % [lay, fin, passed])
				check(refill[0], "laps %d x2: crates and coins return" % lay)
				check(pr.finish_time > one * 1.7 and pr.finish_time < one * 2.3, "laps %d x2: twice as long (%.1f vs %.1f)" % [lay, pr.finish_time, one])
				check(jump < 60.0 and back > -25.0, "laps %d x2: progress is continuous (max step %.1f, min %.1f)" % [lay, jump, back])
				var st := lg.standings()
				check(lg.runners[st[0]].finish_time <= lg.runners[st[3]].finish_time, "laps %d x2: standings by time" % lay)
				if lay == 5:
					check(ava[0] == 2, "laps 5 x2: one avalanche per lap (%d)" % ava[0])
	TrackData.LAPS = 1
	TrackData.layout = 0


## هاتفان على رسائل متأخرة: كل واحد يحاكي لاعبه، والضربات والأدوات والترتيب واحدة عند الاثنين.
## لكمتان متقابلتان: الأسبق تفوز والأخرى تُلغى. على جهاز واحد، وبين هاتفين بينهما تأخير.
func test_punch_clash() -> void:
	RaceLogic.RACERS = 4
	TrackData.layout = 7
	TrackData.gold = 0
	var place := func(lg: RaceLogic, a: int, b: int) -> void:
		for i in range(4):
			var r := lg.runners[i]
			r.lanes = true
			r.time = 20.0
			r.s = 24.0 if i in [a, b] else 200.0 + 20.0 * i
			r.x = -0.6 if i == a else 0.6 if i == b else 0.0
			r._aim(r.x)
	for late in [0, 1, 6, 20]:      # بفارق كم إطار (1/120 ث) لكم اللاعب بعد منافسه
		var lg := RaceLogic.new(Runner.new(TrackData.new()), 0, 5)
		for i in range(4):
			lg.runners[i].set_character("fox")
		lg.start()
		place.call(lg, 0, 1)
		var won := []
		var off := [0, 0]
		lg.punch_won.connect(func(w: int, l: int): won.append([w, l]))
		for i in range(2):
			lg.runners[i].punch_cancelled.connect(func(): off[i] += 1)
		for f in range(90):
			if f == 0:
				lg.runners[1].input.punch = true
			if f == late:
				lg.runners[0].input.punch = true
			for i in range(2):
				lg.runners[i].step(1.0 / 120.0)
			lg.runners[1].s = lg.runners[0].s
		var hit := [lg.runners[0].times_hit, lg.runners[1].times_hit]
		check(hit[0] + hit[1] == 1 and won.size() == 1 and off[0] + off[1] == 1, "punch clash %d frames: one winner %s, hits %s, cancelled %s" % [late, won, hit, off])
		if late > 0:
			check(hit == [1, 0] and off[0] == 1, "punch clash %d frames: the first punch wins" % late)
	for gap in [-8, -2, 2, 8]:      # هاتفان بتأخير 45 مللي ثانية: أيهما سبق بكم إطار (1/60)
		var ph := []
		var clock := [0.0]
		for me in range(2):
			var lg := RaceLogic.new(Runner.new(TrackData.new()), me * 2, 77)
			for i in range(4):
				lg.runners[i].set_character("fox")
			ph.append([lg, []])
		for me in range(2):
			var lg: RaceLogic = ph[me][0]
			lg.go_online([false, true, false, true], me == 0, func(i: int, ev: Array, _to: int):
				ph[1 - me][1].append([clock[0] + 0.045, i, ev.duplicate(true)]))
			lg.start()
			place.call(lg, 0, 2)
		var dt := 1.0 / 60.0
		for f in range(70):
			clock[0] += dt
			for me in range(2):
				var lg: RaceLogic = ph[me][0]
				while not ph[me][1].is_empty() and ph[me][1][0][0] <= clock[0]:
					var m: Array = ph[me][1].pop_front()
					lg.net_event(m[1], m[2])
				if f == 12 + (maxi(gap, 0) if me == 1 else maxi(-gap, 0)):
					lg.runners[me * 2].input.punch = true
				lg.t_sim += dt
				lg.runners[me * 2].step(dt)
				lg.runners[2 - me * 2].s = lg.runners[me * 2].s
				lg.runners[2 - me * 2].x = 0.6 if me == 0 else -0.6
		var first: int = 0 if gap > 0 else 2
		var loser: int = 2 - first
		var lt: Runner = ph[loser / 2][0].runners[loser]
		var wt: Runner = ph[first / 2][0].runners[first]
		check(lt.times_hit == 1 and wt.times_hit == 0, "net punch clash %d: first punch wins (loser hit %d, winner hit %d)" % [gap, lt.times_hit, wt.times_hit])
	TrackData.layout = 0
	RaceLogic.RACERS = RaceLogic.FULL


## من لُكم لا يرد في اللحظة نفسها، ولو ضغط زره كل إطار، ولو كان عنده درع أو فقاعة.
func test_no_instant_counter() -> void:
	TrackData.layout = 7
	TrackData.gold = 0
	for kind in ["plain", "bubble", "arthur", "bombo"]:
		var lg := RaceLogic.new(Runner.new(TrackData.new()), 0, 5)
		for i in range(4):
			lg.runners[i].set_character(kind if i == 1 and kind in ["arthur", "bombo"] else "fox")
		lg.start()
		for i in range(4):
			var r := lg.runners[i]
			r.lanes = true
			r.time = 20.0
			r.s = 24.0 if i < 2 else 200.0 + 20.0 * i
			r.x = -0.6 if i == 0 else 0.6 if i == 1 else 0.0
			r._aim(r.x)
		if kind == "bubble":
			lg.runners[1].t_bubble = 5.0
		var back := [-1.0]
		var hit_t := [-1.0]
		var clock := [0.0]
		lg.runners[0].punch_strike.connect(func(): hit_t[0] = clock[0])
		lg.runners[1].punch_started.connect(func():
			if hit_t[0] >= 0.0 and back[0] < 0.0:
				back[0] = clock[0])
		for f in range(480):
			clock[0] = f / 120.0
			if f == 0:
				lg.runners[0].input.punch = true
			elif f > 4:
				lg.runners[1].input.punch = true      # يضغط بلا توقف، وقبضته مرفوعة لحظة الإصابة
			for i in range(2):
				lg.runners[i].step(1.0 / 120.0)
			lg.runners[1].s = lg.runners[0].s
			if back[0] >= 0.0:
				break
		var wait: float = back[0] - hit_t[0]
		check(lg.runners[0].times_hit == 0 and wait >= (0.95 if kind in ["bubble", "arthur"] else 1.75), "no instant counter punch (%s): %.2f s later" % [kind, wait])
	TrackData.layout = 0


## مساعد القيادة: مبتدئ يحرك إصبعه قليلًا ولا يقفز أبدًا يصل بأخطاء قليلة، ومن لا يلمس الشاشة إطلاقًا لا تلعب اللعبة عنه.
func test_assist() -> void:
	for lay in [4, 5, 6, 7, 8, 9]:
		TrackData.layout = lay
		TrackData.gold = 0
		var res := []
		for a in [[0, 0.0], [0, 0.004], [1, 0.004], [2, 0.004], [2, 0.0]]:
			var r := Runner.new(TrackData.new())
			r.lanes = true
			r.assist = a[0]
			r.rate = 0.7
			r.start_race()
			var t := 0.0
			while t < 400.0 and r.state != Runner.State.FINISHED:
				if fmod(t, 1.6) < 0.1:      # لمسة خفيفة كل ثانية ونصف، يمينًا ثم يسارًا
					r.input.drag += a[1] * (1.0 if fmod(t, 3.2) < 1.6 else -1.0)
				r.step(1.0 / 60.0)
				t += 1.0 / 60.0
			res.append([r.state == Runner.State.FINISHED, r.stumbles + r.falls, r.falls, snappedf(r.finish_time, 0.1)])
		print("ASSIST ", lay, " ", res)
		check(res[3][0] and res[3][1] <= 14, "assist %d: a beginner on Easy finishes with few mistakes %s" % [lay, res[3]])
		check(res[3][1] < res[1][1] * 0.6, "assist %d: far fewer mistakes with help (%d vs %d, avoid only %d)" % [lay, res[3][1], res[1][1], res[2][1]])
		check(res[4][1] >= 4 and res[4][3] > res[3][3], "assist %d: the game does not play itself (hands off: %d mistakes, %.1f s vs %.1f s)" % [lay, res[4][1], res[4][3], res[3][3]])
	TrackData.layout = 0


## المعلقات المتأرجحة: كل ما يلمسه الجسم يصدمه، في كل لحظة من التأرجح.
func test_swing_blocks() -> void:
	for lay in [4, 5, 6, 7, 8, 9]:
		TrackData.layout = lay
		TrackData.gold = 0
		var tr := TrackData.new()
		var n := 0
		var miss := 0
		var seen := {}
		for o in tr.obstacles:
			if not o.type in ["hammer", "roller"] or seen.get(o.type, 0) >= 3:
				continue
			seen[o.type] = seen.get(o.type, 0) + 1
			for k in range(24):
				for px in [-4.0, -2.0, 0.0, 2.0, 4.0]:
					var r := Runner.new(tr)
					r.start_race()
					r.state = Runner.State.RUN
					r.lanes = true
					r.x = px
					r._aim(px)
					r.speed = 12.0
					r.s = float(o.s0) + (float(o.s1) - float(o.s0)) * 0.5 - 2.4
					r.y = tr.deck_h(r.s, px)
					r._grounded = true
					r.time = 30.0 + k * 0.17
					if not tr.solid_at(r.s, px) or not tr.solid_at(r.s + 3.0, px):
						continue
					var touch := false      # هل دخلت الكتلة المرئية جسم المتسابق؟
					for f in range(50):
						r.step(1.0 / 120.0)
						if r.stumbles > 0:
							break
						var c := Vector3.ZERO
						if o.type == "hammer":
							c = r.hammer_head(o, r.time)
						else:
							c = Vector3(o.s0 * 0.5 + o.s1 * 0.5, r.roller_x(o, r.time), float(o.radius))
						var y0 := r.rel_y()
						if absf(c.x - r.s) < 0.25 and Vector2(absf(c.y - r.x), c.z - clampf(c.z, y0 + 0.1, y0 + 1.6)).length() < float(o.radius) * 0.85:
							touch = true
					n += 1
					if touch and r.stumbles == 0:
						miss += 1
		if n > 0:
			check(miss == 0, "layout %d: swinging blocks always block when they touch (%d of %d missed)" % [lay, miss, n])
	TrackData.layout = 0


func test_net_logic() -> void:
	RaceLogic.RACERS = 4      # غرفة الأصدقاء
	for lay in [4, 7, 9]:
		TrackData.layout = lay
		TrackData.gold = 0
		var bots := [false, true, false, true]
		var chars := ["fox", "kung", "bombo", "lulu"]
		var ph := []                 # [منطق، بريد وارد، سائق]
		var hits := [[], []]
		for me in range(2):
			var r := Runner.new(TrackData.new())
			var slot := me * 2
			var lg := RaceLogic.new(r, slot, 77)
			for i in range(4):
				lg.runners[i].set_character(chars[i])
			ph.append([lg, [], RacerAI.new(0.9, 0.9, 5 + me)])
		var clock := [0.0]
		for me in range(2):
			var lg: RaceLogic = ph[me][0]
			lg.go_online(bots, me == 0, func(i: int, ev: Array, _to: int):
				ph[1 - me][1].append([clock[0] + 0.045, 0, i, ev.duplicate(true)]))
			lg.racer_hit.connect(func(v: int, by: int): hits[me].append("%d<%d" % [v, by]))
			lg.items.hit.connect(func(v: int, by: int, k: String): hits[me].append("%d<%d %s" % [v, by, k]))
			lg.start()
			lg.runners[me * 2].lanes = true
		var dt := 1.0 / 60.0
		var worst := 0.0
		var sum := 0.0
		var n := 0
		var rng := RandomNumberGenerator.new()
		rng.seed = lay
		var f := 0
		while clock[0] < 150.0 and not (ph[0][0].humans_done() and ph[1][0].humans_done()):
			clock[0] += dt
			f += 1
			for me in range(2):
				var lg: RaceLogic = ph[me][0]
				var inbox: Array = ph[me][1]
				while not inbox.is_empty() and inbox[0][0] <= clock[0]:
					var m: Array = inbox.pop_front()
					if m[1] == 0:
						lg.net_event(m[2], m[3])
					else:
						lg.net_state(m[2], m[3])
				if lg.runners[me * 2].item != "":
					lg.items.auto_player = true
				ph[me][2].update(dt, lg.runners[me * 2], lg.runners)
				lg.step(dt)
				if f % 2 == 0:
					for e in lg.pack_states():
						if rng.randf() > 0.05:      # رسائل تضيع
							ph[1 - me][1].append([clock[0] + 0.045, 1, e[0], e[1]])
			if f % 20 == 0 and clock[0] > 1.0:
				for i in range(4):
					var d: float = absf(ph[0][0].runners[i].prog() - ph[1][0].runners[i].prog())
					worst = maxf(worst, d)
					sum += d
					n += 1
		for g in range(30):      # آخر الرسائل
			clock[0] += dt
			for me in range(2):
				for m in ph[me][1]:
					if m[1] == 0:
						ph[me][0].net_event(m[2], m[3])
					else:
						ph[me][0].net_state(m[2], m[3])
				ph[me][1].clear()
		hits[0].sort()
		hits[1].sort()
		var same: bool = hits[0] == hits[1]
		var sa: Array = ph[0][0].standings().filter(func(i): return not bots[i])
		var sb: Array = ph[1][0].standings().filter(func(i): return not bots[i])
		check(ph[0][0].humans_done() and ph[1][0].humans_done(), "net %d: both players finish on both phones" % lay)
		check(sum / maxf(n, 1.0) < 0.5 and worst < 9.0, "net %d: racers match (average %.2f m, worst %.2f m at 45 ms)" % [lay, sum / maxf(n, 1.0), worst])
		check(same and hits[0].size() > 0, "net %d: every hit is the same on both phones (%d vs %d)" % [lay, hits[0].size(), hits[1].size()])
		check(sa == sb, "net %d: same order %s %s" % [lay, sa, sb])
		# خروج لاعب: يتولاه الحاسوب ويصل إلى النهاية
		var lg2: RaceLogic = ph[0][0]
		lg2.runners[2].state = Runner.State.AIR
		lg2.runners[2].s = 200.0
		lg2.runners[2].y = 1.0
		lg2.runners[2]._grounded = false
		lg2.take_over(2)
		var t2 := 0.0
		while lg2.runners[2].state != Runner.State.FINISHED and t2 < 200.0:
			lg2.step(dt)
			t2 += dt
		check(lg2.runners[2].state == Runner.State.FINISHED and not lg2.is_remote(2), "net %d: a player who left is taken over and finishes" % lay)
	TrackData.layout = 0
	RaceLogic.RACERS = RaceLogic.FULL


## القيادة بالضغط: نعومة البداية والتوقف، نقرة = خطوة، والحركة نفسها عند 30 و60 و120 إطارًا.
func test_hold_control() -> void:
	TrackData.layout = 4
	TrackData.gold = -1
	var ends := []
	for fps in [30, 60, 120]:
		var out := []
		for q in [0.05, 0.25, 0.9]:      # نقرة، ضغطة قصيرة، ضغطة طويلة
			var r := Runner.new(TrackData.new())
			r.lanes = true
			r.rate = 0.75
			r.track.obstacles.clear()
			r.start_race()
			r.s = 60.0
			r.x = -5.2 if q > 0.5 else 0.0
			r._aim(r.x)
			var x0 := r.x
			r.input.hold_tap = true
			var t := 0.0
			var peak := -99.0
			var rel := 0.0
			var jerk := 0.0
			var v0 := 0.0
			while t < 1.8:
				r.input.hold = 1.0 if t < q - 0.0001 else 0.0
				var xw := r.x
				r.step(1.0 / fps * r.rate)
				t += 1.0 / fps
				if t <= q + 0.0001:
					rel = r.x
				peak = maxf(peak, r.x)
				var v: float = (r.x - xw) * fps
				jerk = maxf(jerk, absf(v - v0) / 60.0 * fps)
				v0 = v
			out.append([snappedf(r.x - x0, 0.01), snappedf(r.x - rel, 0.01), snappedf(peak - r.x, 0.001), snappedf(jerk, 0.1)])
		ends.append(out)
	print("HOLD ", ends)
	var a: Array = ends[1]
	check(a[0][0] > 0.9 and a[0][0] < 1.6, "hold: a tap = one clear step (%.2f m)" % a[0][0])
	check(a[2][0] > 5.0, "hold: a long press crosses the road (%.2f m in 0.9 s)" % a[2][0])
	check(a[1][1] < 0.95 and a[2][1] < 1.0, "hold: it stops soon after the finger lifts %s" % [a])
	check(a.all(func(q): return q[2] < 0.02), "hold: never swings back %s" % [a])
	check(a.all(func(q): return q[3] < 2.6), "hold: no sudden change of side speed %s" % [a])
	for k in range(3):
		check(absf(ends[0][k][0] - ends[2][k][0]) < 0.26, "hold: same move at 30 and 120 fps (%.2f / %.2f)" % [ends[0][k][0], ends[2][k][0]])
	# الحساسية: الفرق بين أول الشريط وآخره واضح
	var far := []
	for sv in [0.5, 1.0, 1.6]:
		var rs := Runner.new(TrackData.new())
		rs.lanes = true
		rs.rate = 0.75
		rs.track.obstacles.clear()
		rs.glide_k = Runner.sense(sv)
		rs.start_race()
		rs.s = 60.0
		rs.x = -4.5
		rs._aim(rs.x)
		for q in range(30):
			rs.input.hold = 1.0
			rs.step(rs.rate / 60.0)
		far.append(snappedf(rs.x + 4.5, 0.01))
	check(far[1] > far[0] * 1.4 and far[2] > far[1] * 1.3, "hold: sensitivity really changes the steering %s" % [far])
	# اللمسات
	var tc := TouchControls.new()
	tc.lanes = true
	tc.input = RunnerInput.new()
	tc.view = Vector2(1584, 720)
	var play := func(steps: Array) -> Array:      # [وقت مللي ثانية، إصبع، حدث، موضع]
		var out := []
		tc.reset_fingers()
		tc.clock = 0
		var i := 0
		while tc.clock < 1000:
			while i < steps.size() and steps[i][0] <= tc.clock:
				match steps[i][2]:
					"d": tc._down(steps[i][1], steps[i][3])
					"m": tc._move(steps[i][1], steps[i][3])
					"u": tc._up(steps[i][1], Vector2.ZERO)
				i += 1
			tc._h_tick(0.016)
			var k := ("J" if tc.input.jump else "") + ("S" if tc.input.slide else "") + ("R" if tc.input.hold > 0.3 else "L" if tc.input.hold < -0.3 else "")
			if k != "" and (out.is_empty() or out[-1] != k):
				out.append(k)
			tc.input.clear_events()
			tc.clock += 16
		return out
	var R := Vector2(1000, 300)
	var L := Vector2(200, 400)
	tc.scheme = TouchControls.SIDES
	check(play.call([[0, 0, "d", R], [400, 0, "u"]]) == ["R"], "sides: hold right")
	check(play.call([[0, 0, "d", L], [40, 0, "u"]]) == ["L"], "sides: a quick tap still steps")
	var sw: Array = play.call([[0, 0, "d", R], [16, 0, "m", R + Vector2(3, -20)], [32, 0, "m", R + Vector2(4, -60)], [48, 0, "m", R + Vector2(4, -120)], [90, 0, "u"]])
	check(sw == ["J"], "sides: swipe up = jump only %s" % [sw])
	sw = play.call([[0, 0, "d", R], [30, 0, "m", R + Vector2(3, 50)], [60, 0, "u"]])
	check(sw == ["S"], "sides: swipe down = slide only %s" % [sw])
	sw = play.call([[0, 0, "d", L], [300, 1, "d", R], [330, 1, "m", R + Vector2(0, -30)], [350, 1, "m", R + Vector2(2, -70)], [390, 1, "u"], [700, 0, "u"]])
	check("R" not in sw and ("JL" in sw or "J" in sw) and sw[0] == "L" and sw[-1] == "L", "sides: jump with the other thumb while turning %s" % [sw])
	sw = play.call([[0, 0, "d", L], [300, 1, "d", R], [600, 1, "u"], [900, 0, "u"]])
	check(sw == ["L", "R", "L"], "sides: the last finger wins, then back %s" % [sw])
	sw = play.call([[0, 0, "d", R], [200, 0, "m", R - Vector2(60, 0)], [500, 0, "u"]])
	check(sw == ["R", "L"], "sides: sliding the thumb back flips the turn %s" % [sw])
	var slow_drift := [[0, 0, "d", R]]
	for k in range(40):
		slow_drift.append([20 + k * 20, 0, "m", R + Vector2(0, -1.5 * k)])
	sw = play.call(slow_drift)
	check(sw == ["R"], "sides: a slow drift of the thumb is not a jump %s" % [sw])
	tc.scheme = TouchControls.THUMB
	sw = play.call([[0, 0, "d", L], [50, 0, "m", L + Vector2(70, 0)], [300, 0, "m", L - Vector2(60, 0)], [600, 0, "u"]])
	check(sw == ["R", "L"], "thumb: follows the left thumb both ways %s" % [sw])
	check(play.call([[0, 0, "d", R], [80, 0, "u"]]) == ["J"], "thumb: tap on the right = jump")
	check(play.call([[0, 0, "d", R], [30, 0, "m", R + Vector2(0, 60)], [80, 0, "u"]]) == ["S"], "thumb: swipe down on the right = slide")
	tc.scheme = TouchControls.TILT
	check(play.call([[0, 0, "d", L], [80, 0, "u"]]) == ["J"], "tilt: tap anywhere = jump")
	tc.free()
	# يقود السباق كله بالضغط
	for lay in [4, 5, 6, 7, 8, 9]:
		TrackData.layout = lay
		TrackData.gold = 0
		var res := []
		for mode in range(2):
			var r2 := Runner.new(TrackData.new())
			r2.lanes = true
			r2.rate = 0.75
			var ai := RacerAI.new(0.9, 0.0, 7)
			ai.press = mode == 1
			r2.start_race()
			var t2 := 0.0
			while t2 < 400.0 and r2.state != Runner.State.FINISHED:
				ai.update(1.0 / 60.0, r2, [r2])
				r2.step(1.0 / 60.0)
				t2 += 1.0 / 60.0
			res.append([r2.state == Runner.State.FINISHED, r2.stumbles, r2.falls, snappedf(r2.finish_time, 0.1)])
		check(res[1][0] and res[1][1] + res[1][2] <= res[0][1] + res[0][2] + 4 and res[1][3] < res[0][3] * 1.08, "hold %d: a whole race by pressing %s vs dragging %s" % [lay, res[1], res[0]])
	TrackData.layout = 0


## وجه كل شخصية بكل زي: فك وعينان وجفون مربوطة، والأوزان مجموعها واحد (وإلا تشقق الوجه)، والفم ينغلق وينفتح فعلًا.
func test_faces() -> void:
	var bad := []
	for id in FaceData.D:
		for c in range(7):
			var f := Foxy.create(false, id, c) as FoxyGLB
			root.add_child(f)
			if f.face == null or f._meshes.is_empty():
				bad.append("%s_%d no face" % [id, c])
				f.free()
				continue
			var a := (f._meshes[0].mesh as ArrayMesh).surface_get_arrays(0)
			var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var used := {}
			for i in range(0, ws.size(), 4):
				var s := 0.0
				for q in range(4):
					s += ws[i + q]
					if ws[i + q] > 0.3:
						used[bs[i + q]] = true
				if absf(s - 1.0) > 0.01:
					bad.append("%s_%d weights %.3f" % [id, c, s])
					break
			var sk := f._meshes[0].skin
			var need := ["jaw", "eye.L", "eye.R"] + ([] if FaceData.D[id].has("led") else ["lid.L"]) + (["brow.R"] if FaceData.D[id].has("brow") and c < 6 else [])
			for i in range(sk.get_bind_count()):
				var bn := String(sk.get_bind_name(i))
				if bn == "":
					bn = f.skeleton.get_bone_name(sk.get_bind_bone(i))
				if used.has(i):
					need.erase(bn)
			if not need.is_empty():
				bad.append("%s_%d missing %s" % [id, c, need])
			var jb := f.skeleton.find_bone("jaw")
			f.face.open = 0.0
			f.face.apply()
			var p0 := f.skeleton.get_bone_pose(jb) * Vector3(0, 0.2, 0)
			f.face.open = 1.2
			f.face.apply()
			if p0.distance_to(f.skeleton.get_bone_pose(jb) * Vector3(0, 0.2, 0)) < 0.015:
				bad.append("%s_%d mouth still" % [id, c])
			f.free()
	check(FaceData.D.size() == 12 and bad.is_empty(), "faces: 84 outfits have a living face %s" % [bad.slice(0, 5)])


## محرك APK مخفف: كل صنف حُذفت وحدته يوقف السباق على الهاتف مع أنه يعمل هنا.
## الأصوات المختارة كلها موجودة، ولا ملف صوت غيرها.
func test_voices() -> void:
	var want := ["race", "quest", "go", "voice/win"]
	var src := FileAccess.get_file_as_string("res://scripts/autoload/Snd.gd")
	for n in ["click", "coin", "gift", "punch", "hit", "jump", "fall", "boost", "cheer"]:
		want.append("s_" + n)
	for i in range(1, 7):
		want.append("voice/laugh%d" % i)
	for i in range(1, 4):
		want.append("voice/ow%d" % i)
	var bad := want.filter(func(n): return not ResourceLoader.exists("res://assets/audio/%s.ogg" % n))
	for id in Characters.ROSTER:
		if not src.contains('"%s": [' % id):
			bad.append(id)
	check(bad.is_empty(), "voices: every picked sound exists and every racer has a voice %s" % [bad])


## الطيف: يُحفظ ويُقرأ، ويعود إلى المكان نفسه في الزمن نفسه، والفرق صحيح.
func test_ghost_run() -> void:
	var g := GhostRun.new()
	g.id = "lulu"
	g.time = 30.0
	for i in range(1800):
		var t := i / 60.0
		g.record(t, 14.0 * t, Transform3D(Basis(Vector3.UP, sin(t)), Vector3(sin(t) * 3.0, 0, -14.0 * t)), 1, 0.0)
	check(absi(g.count() - 300) <= 60, "ghost: about ten samples a second (%d)" % g.count())
	var ok := g.save("_test*2")
	var h := GhostRun.open("_test*2")
	check(ok and h != null and h.id == "lulu" and h.count() == g.count(), "ghost: saved and read back")
	var worst := 0.0
	for i in range(290):
		var t := i * 0.1 + 0.03
		worst = maxf(worst, h.at(t).origin.distance_to(Vector3(sin(t) * 3.0, 0, -14.0 * t)))
	check(worst < 0.12, "ghost: follows the recorded run (%.3f m)" % worst)
	check(absf(h.gap(11.0, 140.0) - 1.0) < 0.05 and absf(h.gap(19.5, 280.0) + 0.5) < 0.05, "ghost: gap in seconds")
	check(FileAccess.get_file_as_bytes(GhostRun.path("_test*2")).size() < 60000, "ghost: small file")
	var fa := FileAccess.open(GhostRun.path("_test*2"), FileAccess.WRITE)
	fa.store_string("broken")
	fa.close()
	check(GhostRun.open("_test*2") == null, "ghost: a damaged file is ignored")
	DirAccess.remove_absolute(GhostRun.path("_test*2"))


func test_day_time() -> void:
	var bad := []
	for q in TrackSelect.TRACKS:
		if not DayTime.OPTS.has(q.id) or DayTime.OPTS[q.id].size() < 2:
			bad.append(q.id)
	for id in DayTime.OPTS:
		for i in range(1, DayTime.OPTS[id].size()):
			var env := Environment.new()
			env.sky = Sky.new()
			var sun := DirectionalLight3D.new()
			DayTime.apply(id, i, env, sun)
			if env.adjustment_color_correction == null or env.sky.sky_material == null or not DayTime.NAMES.has(DayTime.kind(id, i)):
				bad.append("%s %d" % [id, i])
			sun.free()
	check(bad.is_empty() and DayTime.kind("city", 9) == "sunset", "times: every track has another time of day %s" % [bad])


func test_lean_engine() -> void:
	var gone := RegEx.create_from_string("\\b(FastNoiseLite|NoiseTexture[23]D|RegEx|CSG\\w+|GridMap|GLTF\\w+|FBX\\w+|WebRTC\\w+|Navigation\\w+|ZIPReader|ZIPPacker|AudioStreamMP3|AudioStreamInteractive|AudioStreamPlaylist|AudioStreamSynchronized|UPNP|JSONRPC|Camera(Server|Feed|Texture)|CryptoKey|X509Certificate|StreamPeerTLS|LightmapGI|RayCast3D|RigidBody3D|CharacterBody3D|StaticBody3D|Area3D)\\b")
	var bad := []
	var seen := 0
	var dirs := ["res://scripts"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for q in DirAccess.get_directories_at(d):
			if q != "dev":
				dirs.append(d + "/" + q)
		for q in DirAccess.get_files_at(d):
			if not q.ends_with(".gd"):
				continue
			seen += 1
			for ln in FileAccess.get_file_as_string(d + "/" + q).split("\n"):
				var m := gone.search(ln.get_slice("#", 0))
				if m:
					bad.append("%s: %s" % [q, m.get_string()])
	check(seen > 50 and bad.is_empty(), "lean engine: no script uses a class the phone build lacks (%d files, %s)" % [seen, bad])


## ستة متسابقين: مسافات الانطلاق، من تحت الممشى لا يدخل حفرته، المطاردة تعود إلى الكتف ولا تتجاوزه، وبطولة قديمة تكمل.
func test_six() -> void:
	check(RaceLogic.RACERS == 6 and RaceLogic.FULL == 6, "six: a normal race has six racers")
	for n in [2, 3, 4, 6]:
		RaceLogic.RACERS = n
		var g := RaceLogic._grid()
		var xs := g.map(func(v): return v.x)
		xs.sort()
		var ok: bool = absf(xs[0] + xs[-1]) < 0.01 and xs[-1] < 4.9
		for i in range(n - 1):
			ok = ok and xs[i + 1] - xs[i] > 1.7
		check(ok, "six: start line for %d is centred and spaced %s" % [n, xs])
	RaceLogic.RACERS = RaceLogic.FULL
	# كل ممشى عالٍ فيه حفرة: من يركض تحته ويضغط نحوه يبقى على طريقه
	var bad := []
	var tried := 0
	for lay in [4, 6]:
		TrackData.layout = lay
		TrackData.gold = -1
		var d := TrackData.new()
		d.obstacles.clear()
		for s0 in range(20, int(TrackData.FINISH_S) - 5):
			for c in [0, 1, 2]:
				var x0: float = TrackData.COLX[c]
				for dir in [-1, 1]:
					if c + dir < 0 or c + dir > 2:
						continue
					var x1: float = TrackData.COLX[c + dir]
					if d.solid_at(s0, x0) and not d.solid_at(s0, x1) and d.deck_h(s0, x1) - d.deck_h(s0, x0) > 0.9:
						var w := Runner.new(d)
						w.lanes = true
						w.start_race()
						w.s = s0
						w.x = x0
						w.y = d.deck_h(s0, x0)
						tried += 1
						var nx := w._wall_stop(x0 + dir * 1.9)
						if TrackData.col_of(nx + dir * 0.3) != c:
							bad.append([lay, s0, c, nx])
	check(tried > 20 and bad.is_empty(), "six: nobody slips under a raised path into its gap (%d spots, bad %s)" % [tried, bad.slice(0, 4)])
	TrackData.layout = 0
	RaceLogic.level = 1
	check(RaceLogic.rubber(-3.0, true) == 1.0 and RaceLogic.rubber(3.0, false) == 1.0, "six: beside you only skill counts")
	check(RaceLogic.rubber(-30.0, true) > RaceLogic.rubber(-30.0, false) and RaceLogic.rubber(-30.0, false) > 1.0 and RaceLogic.rubber(30.0, false) < 1.0, "six: the two nearest chasers push harder")
	Ranking.reset_for_tests()
	Ranking.tables[1] = {"me": 20, "zain": 12, "robo": 9, "lulu": 15}
	Ranking.prog[1] = 2
	var rv := Ranking.cup_rivals(1, "fox")
	check(rv.size() == 5 and rv.has("zain") and int(Ranking.tables[1]["me"]) == 20 and Ranking.cup_rank(1) == 1 and Ranking.cup_progress(1) == 2, "six: a cup begun with four keeps its points %s" % [Ranking.tables[1]])
	Ranking.reset_for_tests()


## لا يخترق أحد شيئًا: عربتان لا تتداخلان، والكتف لا يغوص في جدار الممشى، ومن يتعثر بجذع يقفز فوقه.
func test_no_clipping() -> void:
	TrackData.layout = 6
	TrackData.gold = -1
	var lg := RaceLogic.new(Runner.new(TrackData.new()), 0, 5)
	lg.start()
	for i in range(4):
		var r := lg.runners[i]
		r.time = 20.0
		r.s = 446.0 + (0.3 * i if i < 3 else 60.0)
		r.x = 0.0
		r.y = r.track.deck_h(r.s, 0.0)
		r.speed = 16.0
		r.carting = true
		r.cart_lane = 1
	var most := 0.0
	var gap := 0.0
	for f in range(70):
		for i in range(3):
			lg.runners[i].cart_lane = 1
		lg._separate(1.0 / 60.0)
		for i in range(3):
			lg.runners[i].step(1.0 / 60.0)
		gap = minf(absf(lg.runners[0].s - lg.runners[1].s), absf(lg.runners[1].s - lg.runners[2].s))
		most = maxf(most, gap)
	check(gap > 1.5, "clip: carts on one rail move apart (%.2f m)" % gap)
	# جدار الممشى العالي على اليمين: الجسم يقف قبله بعرضه
	var w := Runner.new(TrackData.new())
	w.lanes = true
	w.track.obstacles.clear()
	w.start_race()
	w.s = 40.0
	w.x = 0.0
	w._aim(0.0)
	var worst := -9.0
	while w.s < 58.0:
		w.input.hold = 1.0
		w.step(1.0 / 60.0)
		if w.y < 0.6 and w.track.solid_at(w.s, 4.0) and w.track.deck_h(w.s, 4.0) > 1.0:
			worst = maxf(worst, w.x)
	check(worst < 2.0 - Runner.WALL_X + 0.2 and worst > 0.9, "clip: the body stops beside the ledge wall (x %.2f)" % worst)
	# جذع بعرض الطريق
	TrackData.layout = 4
	var g := Runner.new(TrackData.new())
	g.lanes = true
	g.start_race()
	var log_o: Dictionary = {}
	for o in g.track.obstacles:
		if o.type == "log" and float(o.x0) <= -5.0:
			log_o = o
			break
	g.s = float(log_o.s0) - 12.0
	g.x = clampf(-2.0, float(log_o.x0) + 1.0, float(log_o.x1) - 1.0)
	g._aim(g.x)
	g.speed = 14.0
	g.t_invuln = 0.0
	var deep := 0.0
	var t := 0.0
	while g.s < float(log_o.s1) + 2.0 and t < 5.0:
		g.step(1.0 / 60.0)
		t += 1.0 / 60.0
		if g.s > float(log_o.s0) + 0.15 and g.s < float(log_o.s1) - 0.15:
			deep = maxf(deep, 0.9 - g.rel_y())
	check(g.stumbles == 1 and deep < 0.45, "clip: tripping on a log goes over it, not through it (deepest %.2f m, %d stumble)" % [deep, g.stumbles])
	TrackData.layout = 0


## الكاميرا: المتسابق داخل وسط الشاشة دائمًا، والحركة ناعمة، والنتيجة نفسها عند 30 و60 إطارًا.
## من يقترب من الخلف: تبتعد الكاميرا وترتفع فيظهر فوق الحافة السفلى، ثم تعود بنعومة بعد زواله.
func test_chaser() -> void:
	TrackData.layout = 4
	var r := Runner.new(TrackData.new())
	r.start_race()
	r.s = 60.0
	var c := RaceCam.new()
	c.d = r.track
	c.snap()
	for i in range(60):
		c.update(r, 1.0 / 60.0)
	var see := func(back: float) -> float:      # زاوية رأس من خلفه تحت محور الكاميرا، بالدرجات
		var xf := c.update(r, 1.0 / 60.0)
		var q := xf.affine_inverse() * r.track.world(r.s - back, r.x, r.track.deck_h(r.s - back, r.x) + 1.5)
		return rad_to_deg(atan2(-q.y, -q.z))
	var p0 := c.pos
	c.chase = 1.0
	var jump := 0.0
	for i in range(120):
		var was := c.pos
		c.update(r, 1.0 / 60.0)
		jump = maxf(jump, (c.pos - was).length())
	check(see.call(3.0) < c.fov * 0.5, "chaser 3 m behind is on screen (%.0f deg)" % see.call(3.0))
	check(jump < 0.09, "camera moves back smoothly (%.3f m a frame)" % jump)
	c.chase = 0.0
	for i in range(180):
		c.update(r, 1.0 / 60.0)
	check((c.pos - p0).length() < 0.05, "camera returns after the chase")


func test_camera() -> void:
	for lay in [4, 5, 6, 7, 8, 9]:
		TrackData.layout = lay
		TrackData.gold = 0
		var ends := []
		for fps in [60, 30]:
			var r := Runner.new(TrackData.new())
			r.lanes = true
			r.rate = 0.75
			var ai := RacerAI.new(0.92, 0.0, 7)
			ai.press = true
			var c := RaceCam.new()
			c.d = r.track
			c.calm = true
			r.start_race()
			c.snap()
			var wide := 0.0
			var tall := Vector2(1, 0)
			var turn := 0.0
			var was := 0.0
			var bad := 0
			var n := 0
			var xs := 0.0
			var t := 0.0
			var last := Vector3.ZERO
			for fr in range(45 * fps):
				for q in range(120 / fps):      # السباق نفسه في الحالتين، والكاميرا وحدها أقل إطارات
					ai.update(r.rate / 120.0, r, [r])
					r.step(r.rate / 120.0)
				t += 1.0 / fps
				var xf := c.update(r, 1.0 / fps)
				if not xf.is_finite():
					bad += 1
					break
				var p := xf.affine_inverse() * r.track.world(r.s, r.x, r.y + 0.9)
				var sy := 0.5 - p.y / -p.z / (2.0 * tan(deg_to_rad(c.fov * 0.5)))
				var sx := p.x / -p.z / (2.0 * tan(deg_to_rad(c.fov * 0.5)) * 2.2)
				if p.z >= 0.0:
					bad += 1
				if t > 1.0:
					wide = maxf(wide, absf(sx))
					xs += absf(sx)
					n += 1
					if r.state != Runner.State.FALLING and r.y > r.track.deck_h(r.s, r.x) - 1.0:
						tall = Vector2(minf(tall.x, sy), maxf(tall.y, sy))
				var yw := xf.basis.get_euler().y
				if last.distance_to(xf.origin) < 3.0:
					turn = maxf(turn, absf(wrapf(yw - was, -PI, PI)) * fps)
				was = yw
				last = xf.origin
			ends.append([last, c.fov])
			if fps == 60:
				check(bad == 0 and wide < 0.22 and xs / n < 0.07, "camera %d: racer near the middle (mean %.3f, worst %.3f of the width)" % [lay, xs / n, wide])
				check(tall.x > 0.22 and tall.y < 0.93, "camera %d: racer never leaves the screen (%.2f to %.2f)" % [lay, tall.x, tall.y])
				check(rad_to_deg(turn) < 75.0, "camera %d: no sudden swing (%.0f deg/s)" % [lay, rad_to_deg(turn)])
		check((ends[0][0] as Vector3).distance_to(ends[1][0]) < 0.12, "camera %d: same place at 60 and 30 fps (%.3f m)" % [lay, (ends[0][0] as Vector3).distance_to(ends[1][0])])
	TrackData.layout = 0


func test_haptics() -> void:
	var ok := true
	var src := FileAccess.get_file_as_string("res://scripts/autoload/Haptics.gd")
	var P: Dictionary = load("res://scripts/autoload/Haptics.gd").get_script_constant_map().P
	for k in P:
		var q: Array = P[k]
		ok = ok and q[0].size() == q[1].size() and q[0].size() % 2 == 0 and q[1].max() <= 255 and q[1][1] > 0
		for i in range(1, q[0].size(), 2):
			ok = ok and q[0][i] >= 25      # أقصر من ذلك لا يُحس على أغلب الهواتف
	var race := FileAccess.get_file_as_string("res://scripts/race/Race.gd")
	for k in ["tick", "soft", "firm", "hit", "heavy", "boost", "win"]:
		ok = ok and "\"%s\"" % k in race
	check(ok and "createForUsage(19)" in src, "haptics: %d patterns, all long enough to feel and all used" % P.size())
	check("permissions/vibrate=true" in FileAccess.get_file_as_string("res://export_presets.cfg"), "haptics: vibrate permission in the build")


## المفترقات: من اختار طريقًا يدخله ولو انزاح أو دُفع قليلًا، والانتقال متصل بلا قفزة للمتسابق ولا للكاميرا.
## في نسخة الإصدار، حركة بلا نهاية تبقى بعد حذف هدفها تجمّد اللعبة: يجب أن تُنشأ من الهدف نفسه.
func test_endless_tweens() -> void:
	var bad := []
	for f in DirAccess.get_files_at("res://scripts/ui"):
		if not f.ends_with(".gd"):
			continue
		for ln in FileAccess.get_file_as_string("res://scripts/ui/" + f).split("\n"):
			if "set_loops()" in ln and not ".create_tween()" in ln:
				bad.append(f + ": " + ln.strip_edges())
	check(bad.is_empty(), "endless animations belong to their own node %s" % [bad])


func test_legends() -> void:
	Legends.reset_for_tests()
	Legends.now_override = 1000000.0
	Settings_reset_coins(0)
	await get_tree().process_frame
	await get_tree().process_frame
	check(Legends.open("fox") and Legends.open("bibo") and not Legends.open("kung") and Legends.PRICES.size() == 4, "legends: basic characters are free, the four legends are locked")
	var ads := 0
	var days := []
	var id := "zain"
	for day in range(1, 8):
		var res := ""
		var n := 0
		while res in ["", "more"] and n < 200:
			res = Legends.watched(id)
			n += 1
		ads += n
		days.append(n)
		if day < 7:
			check(res == "day" and Legends.open(id) and absf(Legends.left(id) - 86400.0) < 1.0 and Legends.watched(id) == "", "legends: day %d opens after %d ads for 24 h" % [day, n])
			Legends.now_override += 86300.0
			var still := Legends.open(id)
			Legends.now_override += 200.0
			check(still and not Legends.open(id), "legends: day %d ends after 24 h" % day)
			if day == 3:      # غياب طويل لا يضيع التقدم
				Legends.now_override += 86400.0 * 30.0
		else:
			check(res == "forever" and Legends.owned(id), "legends: day 7 opens it forever")
	check(days == [1, 2, 3, 4, 6, 8, 10] and ads == 34, "legends: ads per day %s" % [days])
	Legends.now_override += 86400.0 * 400.0
	check(Legends.open(id), "legends: forever is forever")
	Legends.watched("sosu")
	var a := Legends.left("sosu")
	Legends.now_override -= 40000.0
	check(Legends.left("sosu") <= a, "legends: turning the clock back does not add time")
	Legends.now_override += 40000.0
	Settings_reset_coins(39999)
	check(Legends.buy("arthur") == 1 and not Legends.owned("arthur"), "legends: not enough coins")
	Settings_reset_coins(40010)
	check(Legends.buy("arthur") == 0 and Legends.owned("arthur") and root.get_node("Settings").total_coins == 10, "legends: coins open it forever")
	var st = root.get_node("Settings")
	var keep: String = st.selected_character
	st.selected_character = "kung"
	check(Legends.check_selected() == "kung" and st.selected_character == "fox", "legends: when the day ends the player returns to Foxy")
	st.selected_character = keep
	check(Legends.bonus_left() == 5, "store ad: five a day")
	for q in range(7):
		Legends.bonus_take(false)
	check(Legends.bonus_left() == 0 and st.total_coins == 10 + 5 * Legends.BONUS_COINS, "store ad: stops after five")
	Legends.now_override = -1.0
	Legends.reset_for_tests()
	var gpu = load("res://scripts/autoload/Settings.gd")
	check(gpu.weak_gpu("Mali-G31") and gpu.weak_gpu("Adreno (TM) 505") and not gpu.weak_gpu("Adreno (TM) 730") and not gpu.weak_gpu("Mali-G78"), "weak phones are recognised")


## سباق الإقصاء: بوابة لكل خروج، في كل حلبة وبكل عدد، والفائز آخر الباقين.
func test_elim() -> void:
	RaceLogic.elim = true
	for lay in [4, 9, 8, 7, 5, 6]:
		for n in [4, 6]:
			TrackData.layout = lay
			TrackData.gold = -1
			RaceLogic.RACERS = n
			TrackData.LAPS = RaceLogic.elim_laps(lay, n)
			var lg := RaceLogic.new(Runner.new(TrackData.new()), 1, 50 + lay)
			var ap := RacerAI.new(0.9, 0.5, 3)
			var log_ := []
			lg.eliminated.connect(func(i: int, k: int): log_.append([i, k, lg.t_sim, lg.runners.filter(func(r): return not r.out).size()]))
			lg.start()
			for q in range(45 * 260):
				if not lg.runners[1].out:
					ap.update(1.0 / 45.0, lg.runners[1], lg.runners)
				lg.step(1.0 / 45.0)
				if lg.gate >= lg.gates.size():
					break
			var ts := log_.map(func(e): return int(e[2]))
			var gap := 999
			for i in range(1, ts.size()):
				gap = mini(gap, ts[i] - ts[i - 1])
			var ok: bool = log_.size() == n - 1 and log_.map(func(e): return e[1]) == range(n - 1) and log_[-1][3] == 1
			var st := lg.standings()
			var rev := log_.map(func(e): return e[0])
			rev.reverse()
			check(ok and st.slice(1) == rev and lg.runners[st[0]].state == Runner.State.FINISHED and not lg.runners[st[0]].out, "knockout %d x%d: one out per gate at %s s, winner %d" % [lay, n, ts, st[0]])
			check(ts[0] >= 16 and gap >= 9, "knockout %d x%d: gates are spread out (first %d s, closest %d s)" % [lay, n, ts[0], gap])
			for g in lg.gates.slice(0, -1):
				var sp := RaceLogic.spot_of(g)
				if sp.y < 40.0 or sp.y > TrackData.FINISH_S or not lg.runners[1].track.solid_at(sp.y, 0.0):
					check(false, "knockout %d x%d: gate at %.0f does not stand on the road" % [lay, n, g])
	RaceLogic.elim = false
	RaceLogic.RACERS = RaceLogic.FULL
	TrackData.LAPS = 1
	TrackData.layout = 0


## ثلاثة هواتف: يخرج الأشخاص أنفسهم بالترتيب نفسه عند الجميع، ولو غادر المضيف في منتصف السباق.
func test_elim_net() -> void:
	RaceLogic.elim = true
	RaceLogic.RACERS = 6
	TrackData.gold = 0
	for host_leaves in [false, true]:
		TrackData.layout = 7
		TrackData.LAPS = 1
		var bots := [false, true, false, true, false, true]
		var ph := []
		for me in range(3):
			var lg := RaceLogic.new(Runner.new(TrackData.new()), me * 2, 77)
			ph.append([lg, [], RacerAI.new(0.9, 0.6, 5 + me), []])
		var clock := [0.0]
		for me in range(3):
			var lg: RaceLogic = ph[me][0]
			lg.go_online(bots, me == 0, func(i: int, ev: Array, to: int):
				for o in range(3):
					if o != me and (to < 0 or to == o * 2 or o == 0 and bots[to]):
						ph[o][1].append([clock[0] + 0.05 + 0.03 * o, 0, i, ev.duplicate(true)]))
			lg.eliminated.connect(func(i: int, k: int): ph[me][3].append([i, k]))
			lg.start()
		var gone := false
		var f := 0
		while clock[0] < 140.0 and ph.slice(1 if gone else 0).any(func(p): return p[0].gate < p[0].gates.size()):
			clock[0] += 1.0 / 45.0
			f += 1
			if host_leaves and not gone and ph[1][0].gate == 2:
				gone = true
				for me in [1, 2]:
					for i in range(6):
						ph[me][0].take_over(i)
					ph[me][0].judge = true
			for me in range(1 if gone else 0, 3):
				var lg: RaceLogic = ph[me][0]
				var keep := []
				for m in ph[me][1]:
					if m[0] > clock[0]:
						keep.append(m)
					elif gone:
						pass
					elif m[1] == 0:
						lg.net_event(m[2], m[3])
					else:
						lg.net_state(m[2], m[3])
				ph[me][1] = keep
				if not lg.runners[me * 2].out:
					ph[me][2].update(1.0 / 45.0, lg.runners[me * 2], lg.runners)
				lg.step(1.0 / 45.0)
				if f % 3 == 0 and not gone:
					for e in lg.pack_states():
						for o in range(3):
							if o != me:
								ph[o][1].append([clock[0] + 0.05 + 0.03 * o, 1, e[0], e[1]])
		if host_leaves:
			check(ph[1][3].slice(0, 2) == ph[2][3].slice(0, 2) and ph[1][3].size() == 5 and ph[2][3].size() == 5, "knockout net: the host left, each phone still finishes its race %s %s" % [ph[1][3], ph[2][3]])
		else:
			check(ph[0][3].size() == 5 and ph[0][3] == ph[1][3] and ph[0][3] == ph[2][3], "knockout net: same racers out in the same order on three phones %s" % [ph.map(func(p): return p[3])])
			check(ph[0][0].standings() == ph[1][0].standings() and ph[0][0].standings() == ph[2][0].standings(), "knockout net: same final order")
	RaceLogic.elim = false
	RaceLogic.RACERS = RaceLogic.FULL
	TrackData.LAPS = 1
	TrackData.layout = 0


## غرفة الإنترنت: تغليف الرسائل ودمجها، وفك ما يصل، والتقاط الرمز من رسالة منسوخة.
func test_web_room() -> void:
	var a := RoomPeer.new()
	a._host = true
	a._control("{\"t\":\"hi\",\"id\":1,\"peers\":[],\"code\":\"12345\"}")
	var seen := []
	a.peer_connected.connect(func(q: int): seen.append(q))
	a.peer_disconnected.connect(func(q: int): seen.append(-q))
	for q in [2, 3, 4]:
		a._control("{\"t\":\"in\",\"id\":%d}" % q)
	check(a._get_unique_id() == 1 and a._is_server() and seen == [2, 3, 4], "web room: host sees three friends")
	for q in [2, 3, 4]:
		a._set_target_peer(q)
		a._put_packet_script(PackedByteArray([9, 9]))
	a._set_target_peer(3)
	a._put_packet_script(PackedByteArray([1]))
	check(a._out.size() == 2 and a._out[0][0] == [2, 3, 4], "web room: the same message to everyone travels once")
	a._unpack(PackedByteArray([3, 2, 0, 7, 8, 1, 0, 5]))
	a._unpack(PackedByteArray([77, 1, 0, 5]))      # مرسل لا نعرفه
	a._unpack(PackedByteArray([2, 200, 0, 5]))      # رسالة مبتورة
	check(a._get_available_packet_count() == 2 and a._get_packet_peer() == 3 and a._get_packet_script() == PackedByteArray([7, 8]) and a._get_packet_script() == PackedByteArray([5]), "web room: packets unpack, junk is ignored")
	a._control("{\"t\":\"out\",\"id\":3}")
	a._control("not json")
	a._control("{\"t\":\"end\"}")
	check(seen == [2, 3, 4, -3, -2, -4] and a._get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED, "web room: friends leaving and the room closing %s" % [seen])
	check(RoomPeer.code_in("رمز غرفتي: 48213") == "48213" and RoomPeer.code_in("0550123456") == "" and RoomPeer.code_in("12345") == "12345" and RoomPeer.code_in("") == "", "web room: code read from a copied message")


## التخفيف التلقائي: كل هاتف يستقر بسرعة على إعداد يلحق به ولا يهتز بعدها.
class FakeSet extends RefCounted:
	var quality := 1
	var slow := false
	var fps_cap := 0
	var px := 640.0
	var qmax := 2
	var tries60 := 2
	var clean := 0
	var climb := 2


## هواتف وهمية: [اسم، أسطر الشاشة، مللي ثانية للنقاط عند 720 سطرًا بالمنخفضة، ثابت المعالج، ضعيف، قوي]
func test_step_down() -> void:
	for ph in [["old", 720.0, 60.0, 14.0, true, false], ["m12", 720.0, 30.0, 11.0, true, false], ["g57", 720.0, 13.0, 8.0, false, false], ["a710", 1224.0, 6.0, 7.0, false, true], ["cpu", 1080.0, 5.0, 22.0, false, false], ["top", 1440.0, 2.0, 5.0, false, true]]:
		var st := FakeSet.new()
		var b := AutoQ.start(ph[4], false, ph[5])
		st.quality = b[0]
		st.slow = b[1]
		st.px = b[2]
		var frame := func() -> float:
			var ms: float = ph[2] * pow(st.px / 720.0, 2.0) * [1.0, 1.7, 2.3][st.quality] * (0.85 if st.slow else 1.0)
			ms = maxf(ms + 2.0, ph[3] * [1.0, 1.2, 1.35][st.quality] * (0.85 if st.slow else 1.0))
			return maxf(ms, 33.3 if st.fps_cap == 30 else 16.7)
		var changes := 0
		var late := 0
		var n := 0
		for race in range(8):
			var a := AutoQ.new(st, ph[1])
			for w in range(45):
				var ms: float = frame.call()
				var step := a.window(ms, ms * 1.05)
				if race >= 6:
					n += 1
					late += int(ms > a.goal() * 1.13)
					changes += int(step != "")
			a.finish()
		var ms: float = frame.call()
		print("AUTOQ %s q%d slow=%s cap=%d lines=%d ms=%.1f late=%d/%d changes=%d" % [ph[0], st.quality, st.slow, st.fps_cap, st.px, ms, late, n, changes])
		check(ms <= (38.0 if st.fps_cap == 30 else 19.0) and late <= 8 and changes <= 12, "auto quality settles on %s" % ph[0])
		check(ph[0] != "m12" or st.px >= 400.0, "a weak phone still gets a clear picture")
		check(ph[0] != "a710" or st.quality == 2 and st.px >= 620.0, "a good phone gets high quality")
		check(ph[0] != "top" or st.quality == 2 and st.px >= 1040.0, "a strong phone gets full HD")
		check(ph[0] != "cpu" or st.px >= 600.0, "a slow processor does not cost sharpness")
	# هاتف قوي أصابه بطء عابر (تحميل في الخلفية) في سباق واحد، أو وصل من نسخة سابقة عالقًا على الأدنى: يعود إلى الأعلى
	for from in ["dip", "stuck"]:
		var st := FakeSet.new()
		st.quality = 2 if from == "dip" else 0
		st.qmax = st.quality
		st.px = 690.0 if from == "dip" else 800.0
		var frame := func() -> float:
			return maxf(6.0 * pow(st.px / 720.0, 2.0) * [1.0, 1.7, 2.3][st.quality] + 2.0, 16.7)
		var worst := 2
		for race in range(9):
			var a := AutoQ.new(st, 1224.0)
			for w in range(45):
				var ms: float = 40.0 if from == "dip" and race == 1 and w in range(10, 22) else frame.call()
				a.window(ms, ms * 1.05)
			a.finish()
			worst = mini(worst, st.quality)
		print("AUTOQ %s -> q%d lines=%d (lowest q%d)" % [from, st.quality, st.px, worst])
		check(st.quality == 2 and frame.call() < 18.0, "a good phone returns to high quality (%s)" % from)


func Settings_reset_coins(n: int) -> void:
	if root.get_node_or_null("Settings") == null:
		var s = load("res://scripts/autoload/Settings.gd").new()
		s.name = "Settings"
		root.add_child(s)
	root.get_node("Settings").total_coins = n


## بعد خط المفترق: من يوجّه نحو الطريق الآخر ينتقل إليه بلا قفزة، في الاتجاهين، ما دام السطحان ملتصقين.
func test_late_switch() -> void:
	for lay in [4, 5, 6, 7, 9]:
		TrackData.layout = lay
		TrackData.gold = -1
		var ref := TrackData.new()
		var open := []
		var jump := 0.0
		var cam := 0.0
		var swing := 0.0
		var worst := 99.0
		var fell := 0
		for k in range(ref.branches.size()):
			var b: Dictionary = ref.branches[k]
			if b.warp or ref.is_ride(float(b.s0) - 2.0) or ref.is_ride(float(b.s0) + 8.0):
				continue
			var sg := signf(float(b.x0))
			for back in [false, true]:
				var last := -99.0
				for start in range(0, 34, 2):
					var r := Runner.new(TrackData.copy_of(ref))
					r.lanes = true
					r.rate = 0.9
					r.track.obstacles.clear()
					r.start_race()
					r.s = float(b.s0) - 6.0
					r.x = sg * 3.4 if back else 0.0
					r._aim(r.x)
					r.y = r.track.deck_h(r.s, r.x)
					r.speed = 13.0
					var c := RaceCam.new()
					c.d = r.track
					c.calm = true
					var pw := Vector3.ZERO
					var cw := Vector3.ZERO
					var yw := 0.0
					var yv := 0.0
					var at := -99.0
					for f in range(260):
						var m := r.s - float(b.s0) if r.s < TrackData.BR else fposmod(r.s, TrackData.BR)
						if m > 36.0:
							break
						r.input.hold = (-sg if back else sg) if m >= start else 0.0
						var was := r.s
						r.step(r.rate / 60.0)
						if r.state == Runner.State.FALLING:
							fell += 1
							break
						var xf := c.update(r, 1.0 / 60.0)
						var p := r.track.world(r.s, r.x, r.y) + r.join_off
						var y := xf.basis.get_euler().y
						if f > 5 and (was >= TrackData.BR) != (r.s >= TrackData.BR):
							at = m
							jump = maxf(jump, p.distance_to(pw) - r.speed / 60.0)
							cam = maxf(cam, xf.origin.distance_to(cw) - r.speed / 60.0)
							swing = maxf(swing, absf(wrapf(y - yw, -PI, PI) - yv) * 60.0)
						yv = wrapf(y - yw, -PI, PI)
						yw = y
						pw = p
						cw = xf.origin
					if (r.s >= TrackData.BR) != back:
						last = maxf(last, start)
				open.append("%s%s %.0f" % [b.id, "<" if back else ">", last])
				worst = minf(worst, last)
		check(worst >= 4.0 and fell == 0, "late switch %d: still open after the fork line, last press at (m) %s falls %d" % [lay, open, fell])
		check(jump < 0.25 and cam < 0.30 and rad_to_deg(swing) < 20.0, "late switch %d: no jump (racer %.2f m, camera %.2f m, turn %.0f deg/s)" % [lay, jump, cam, rad_to_deg(swing)])
	# حفرة على جهة الطريق قبل المفترق: من اختاره ثم مرّ من الوسط لا يخسر اختياره ولا يُسحب إليها
	TrackData.layout = 4
	var pr := Runner.new(TrackData.new())
	pr.lanes = true
	pr.track.obstacles.clear()
	pr.start_race()
	pr.s = 334.0 - 40.0
	pr.x = 3.4
	pr._aim(3.4)
	pr.y = pr.track.deck_h(pr.s, pr.x)
	pr.speed = 13.0
	var drop := false
	for f in range(420):
		pr.input.hold = -1.0 if pr.s > 334.0 - 27.0 and pr.s < 334.0 - 14.0 and pr.x > 0.1 else 0.0
		pr.step(1.0 / 60.0)
		drop = drop or pr.state == Runner.State.FALLING
		if pr.s >= TrackData.BR or pr.s > 345.0:
			break
	check(pr.s >= TrackData.BR and not drop, "late switch 4: stepping round a hole does not lose the chosen road (s %.0f)" % pr.s)
	TrackData.layout = 0


func test_smooth_forks() -> void:
	for lay in [4, 5, 6, 7, 9]:
		TrackData.layout = lay
		TrackData.gold = -1
		var ref := TrackData.new()
		var missed := []
		var jump := 0.0
		var swing := 0.0
		var side := 0.0
		var n := 0
		for k in range(ref.branches.size()):
			var b: Dictionary = ref.branches[k]
			if b.warp or ref.is_ride(float(b.s0) - 2.0):
				continue
			for mode in range(2):      # 0: يختار ثم يُدفع، 1: يختار ثم يعبر إلى الجهة الأخرى
				var sg := signf(float(b.x0))
				var r := Runner.new(TrackData.copy_of(ref))
				r.lanes = true
				r.rate = 0.8
				r.track.obstacles.clear()
				r.start_race()
				r.s = float(b.s0) - 40.0
				r.x = 0.0
				r._aim(0.0)
				r.y = r.track.deck_h(r.s, 0.0)
				r.speed = 14.0
				var c := RaceCam.new()
				c.d = r.track
				c.calm = true
				var pw := Vector3.ZERO
				var cw := Vector3.ZERO
				var yw := 0.0
				var yv := 0.0
				var hit := false
				var took := false
				for f in range(330):
					r.input.hold = sg if r.x * sg < 2.4 and not hit else 0.0
					if r.x * sg >= 2.4 and not hit and r.s < TrackData.BR:
						hit = true
						if mode == 0:
							r.shove_v = -sg * 4.0
					if hit and mode == 1 and r.s < TrackData.BR and r.x * sg > -2.5:
						r.input.hold = -sg
					var was := r.s
					r.step(r.rate / 60.0)
					r.y = maxf(r.y, r.track.deck_h(r.s, r.x)) if r.track.solid_at(r.s, r.x) else r.y
					took = took or r.s >= TrackData.BR
					var xf := c.update(r, 1.0 / 60.0)
					var p := r.track.center(r.s) + r.track.lateral(r.s, r.x) + Vector3(0, r.y, 0) + r.join_off
					var y := xf.basis.get_euler().y
					if f > 20 and (was >= TrackData.BR) != (r.s >= TrackData.BR):
						jump = maxf(jump, p.distance_to(pw) - r.speed / 60.0)
						side = maxf(side, xf.origin.distance_to(cw) - r.speed / 60.0)
						swing = maxf(swing, absf(wrapf(y - yw, -PI, PI) - yv) * 60.0)
					yv = wrapf(y - yw, -PI, PI)
					yw = y
					pw = p
					cw = xf.origin
				n += 1
				if took != (mode == 0):
					missed.append([b.id, mode])
		check(n > 0 and missed.is_empty(), "forks %d: the chosen road is kept, and can be given up (%d tries) %s" % [lay, n, missed])
		check(jump < 0.25 and side < 0.30 and rad_to_deg(swing) < 14.0, "forks %d: no jump at the join (racer %.2f m, camera %.2f m, turn %.0f deg/s)" % [lay, jump, side, rad_to_deg(swing)])
	TrackData.layout = 0


func test_upgrades() -> void:
	Upgrades.reset_for_tests()
	check(Upgrades.mul("fox") == 1.0 and Upgrades.cost("fox") == 400 and Upgrades.cost("bees") == 300, "upgrades: level 1 changes nothing")
	Upgrades._d = {"fox": 5, "coconut": 5, "bubble": 3}
	check(is_equal_approx(Upgrades.mul("fox"), 1.2) and Upgrades.cost("fox") == 0 and is_equal_approx(Upgrades.mul("bubble"), 1.1), "upgrades: +20%% at the top level")
	TrackData.layout = 4
	var times := []
	for lv in [1, 5]:
		Upgrades._d = {"fox": lv, "coconut": lv, "bubble": lv}
		var r := Runner.new(TrackData.new())
		r.set_character("fox")
		r.up = Upgrades.mul("fox")
		var lg := RaceLogic.new(r, 1, 5)
		var j := 2
		var v := lg.runners[j]
		lg.start()
		v.time = 50.0
		r.time = 50.0
		lg.items._strike(j, lg.player, "coconut")
		lg.items._launch(lg.player, r, "bubble")
		lg.items._launch(0, lg.runners[0], "bubble")
		times.append([r.ability_cd(), v.t_stumble, r.t_bubble, lg.runners[0].t_bubble, r.k_speed])
	check(is_equal_approx(times[0][0] / times[1][0], 1.2) and is_equal_approx(times[1][1] / times[0][1], 1.2) and is_equal_approx(times[1][2], 8.4), "upgrades: faster recharge, longer effects %s" % [times])
	check(times[0][3] == times[1][3] and times[0][4] == times[1][4], "upgrades: rivals and running speed stay the same")
	Upgrades.on = false
	check(Upgrades.mul("fox") == 1.0 and Upgrades.level("fox") == 5, "upgrades: switched off for friends and the leaderboard")
	Upgrades.reset_for_tests()


func test_adventure() -> void:
	Adventure.reset_for_tests()
	check(Adventure.total() == 42 and Adventure.open(0) and not Adventure.open(1) and not Adventure.world_open(1), "adventure: only the first stage is open at the start")
	var r := Adventure.finish(0, 2)
	check(r.fresh == 2 and Adventure.open(1) and r.coins == Adventure.star_coins(0, 0) + Adventure.star_coins(0, 1) and Adventure.star_coins(0, 2) == 150 and Adventure.star_coins(5, 0) < Adventure.star_coins(5, 1), "adventure: two stars pay twice and open the next stage")
	check(Adventure.finish(0, 1).fresh == 0 and Adventure.stars(0) == 2 and Adventure.finish(0, 3).fresh == 1, "adventure: a worse run loses nothing, a better one pays the difference")
	for i in range(1, 6):
		Adventure.finish(i, 1)
	check(not Adventure.world_open(1), "adventure: the next world waits for the boss")
	var b := Adventure.finish(6, 1)
	check(b.world == 1 and b.gems == 5 and Adventure.world_open(1) and Adventure.current() == 7, "adventure: beating the boss with 9 stars opens world two %s" % [b])
	var bad := []
	for n in range(42):
		var st := Adventure.stage(n)
		var best := {"rank": 1, "time": 5.0, "coins": 999, "hits": 99, "margin": 9.0}
		var worst := {"rank": 6, "time": 999.0, "coins": 0, "hits": 0, "margin": -9.0}
		if Adventure.score(st, best) != 3 or Adventure.score(st, worst) != 0 or st.to - st.from < 300 or range(3).any(func(i): return Adventure.goal_text(st, i) == ""):
			bad.append(n)
	check(bad.is_empty(), "adventure: every stage can give 0 to 3 stars %s" % [bad])
	bad = []
	for w in range(6):
		TrackData.layout = {"waterfalls": 4, "forest": 9, "desert": 8, "city": 7, "snow": 5, "volcano": 6}[Adventure.WORLDS[w]]
		for sg in Adventure.SEGS[Adventure.WORLDS[w]]:
			TrackData.start_s = sg[0]
			TrackData.short_end = sg[1]
			var d := TrackData.new()
			for s in range(int(sg[0]), int(sg[0]) + 18, 2):
				for x in [-4.7, 0.0, 4.7]:
					if not d.solid_at(s, x) or not d.obs_near(s).filter(func(o): return float(o.get("s0", o.get("s", 0.0))) < s + 2.0 and float(o.get("s1", o.get("s", 0.0))) > s - 2.0 and sg[0] > 0).is_empty():
						bad.append([w, sg, s, x])
	TrackData.start_s = 0.0
	TrackData.short_end = -1.0
	TrackData.layout = 0
	check(bad.is_empty(), "adventure: the starting line of every stage is clear %s" % [bad.slice(0, 4)])
	Adventure.reset_for_tests()
	var g := GhostRun.new()
	g.id = "robo"
	for k in range(900):
		g.record(k * 0.1001, k * 1.6, Transform3D(Basis(Vector3.UP, k * 0.01), Vector3(k * 0.5, 3.0, -k * 1.2)), 1, 0.5)
	var h := GhostRun.from_text(g.to_text(), "robo", 2, 90000)
	check(h != null and h.count() == 450 and h.at(45.0).origin.distance_to(g.at(45.0).origin) < 0.3, "daily: a ghost survives the trip through the server (%d chars)" % g.to_text().length())
	check(GhostRun.from_text("AAAA", "robo", 0, 1) == null and GhostRun.from_text(g.to_text(), "nobody", 0, 1) == null, "daily: broken ghosts are ignored")
