class_name Race
extends Node3D
## مشهد السباق: يجمع المسار والعدّاء وفوكسي والكاميرا والتأثيرات والواجهة.

signal exit_to_menu
signal restart_requested
signal next_requested
signal tutorial_skipped
signal room_requested             # مع الأصدقاء: العودة إلى الغرفة

enum Phase { LOADING, COUNTDOWN, RACING, FINISHED, INTRO }


var data: TrackData
var runner: Runner
var logic: RaceLogic
var rivals: Array = []          # {foxy, idx, label}
var _final_standings: Array = []
var _final_rank := 1
var foxy: Foxy
var view: TrackView
var hud: Hud
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var phase: int = Phase.LOADING
var paused := false

var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _shake := 0.0
var _countdown_t := 0.0
var _count_stage := 4
var _finish_t := 0.0
var _frame_times: Array[float] = []
var _perf_window := 0.0
var _perf_sum := 0.0
var _perf_n := 0
var _perf_bad := 0
var _race_t := 0.0
var _q0 := ""                     # الجودة عند بداية السباق، للتقرير
var _logic_ms := 0.0
var sharp: Sharp                  # نافذة المشهد ومرشّح الحدّة
var _cpu_sum := [0.0, 0.0, 0.0]
var _auto_cooldown := 3.0
var _dust: CPUParticles3D
var _debris: Array = []
var _sparks: Array[CPUParticles3D] = []
var _spark_i := 0
var _ghost_timer := 0.0
static var forced_time := -1                 # للاختبار: وقت الحلبة
var my_run: GhostRun                  # تسجيل هذا السباق
var best_run: GhostRun                # طيف أفضل زمن
var _best_f: Foxy
var _best_m: StandardMaterial3D
var _head_rig: Node3D
var _total_coins := 0
var _sky_node: WorldEnvironment
var autopilot: RacerAI          # للاختبار/اللقطات فقط
var _speed_rect: MeshInstance2D
var _speed_mat: ShaderMaterial
var _speed_i := 0.0
var _blob: MeshInstance3D
var _rival_blobs: Array = []


var player_id := "fox"           # شخصية اللاعب في هذا السباق
static var forced_costumes := {}      # للتصوير فقط
static var forced_trail := -1         # للتصوير فقط
var trail_fx: TrailFx                 # أثر اللاعب المختار من المتجر
var rival_trails: Array = []          # [أثر، رقم المنافس]: واحد على الأكثر في السباق العادي، ومع الأصدقاء أثر كل صديق
static var forced_rivals: Array = []   # للتطوير فقط: منافسون محددون
var fx: RaceFx
var _last_leg := false
var ab_fx: AbilityFx
var item_fx: ItemFx
var track_id := "waterfalls"
var tutorial := false            # السباق التدريبي القصير
var stage := {}                          # مرحلة من المغامرة (Adventure.stage)
var _hits := 0                           # من أصبتهم بلكمة أو أداة
var board := false                    # سباق الصدارة: شروط واحدة وزمن يُرسل إلى الخادم
var coach: Coach
var snow_fx: SnowFx
var volc_fx: VolcFx
var city_fx: CityFx
var desert_fx: DesertFx
var forest_fx: ForestFx
var _warp_rect: ColorRect
var _ride_was := false
var _last_rank := 0
var _rank_cd := 0.0
var _tap_t := -9.0              # آخر لمسة أثناء العد (لانطلاقة صاروخية)
var _taps := 0
var _rocket_wait := 0.0
var crowd: Array = []           # متفرجون عند النهاية (شخصيات لا تشارك في هذا السباق)
var _splash: Array = []
var _confetti: Array = []
var _wet := false
var loading: LoadingScreen
var intro: IntroCinema
var short_intro := false         # عند إعادة السباق: الالتفاف الأخير فقط
var skip_intro := false          # لأدوات التطوير
var replay: Replay
var _slow_t := 0.0               # لقطة بطيئة قصيرة عند اللكمة (بالزمن الحقيقي)
var rival_ids: Array = []         # شخصيات المنافسين بترتيب خاناتهم
var costumes := {}                # زي كل متسابق في هذا السباق (id -> رقم الزي)
# ---- مع الأصدقاء (Net): السباق نفسه على كل الهواتف
var net := {}                     # Net.cfg، فارغ في السباق العادي
var _go_at := -1.0                # لحظة «انطلق!» بالساعة المشتركة
var _send_t := 0.0
var _settled := false
const NET_WAIT := 14.0            # أقصى انتظار لبقية الأصدقاء بعد وصولي


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_q0 = "q%d%s r%.2f" % [Settings.quality, "s" if Settings.slow else "", Settings.profile().scale]
	Engine.max_fps = Settings.fps()      # يبقى من سباق إلى سباق
	_setup_environment()
	hud = Hud.new()
	add_child(hud)
	hud.pause_pressed.connect(_on_pause)
	hud.resume_pressed.connect(_on_resume)
	hud.restart_pressed.connect(func(): _again(restart_requested))
	hud.home_pressed.connect(func(): exit_to_menu.emit())
	hud.next_pressed.connect(func(): _again(next_requested))
	hud.replay_pressed.connect(func(): replay.play())
	hud.visible = false
	_load()


const WARM := ["أرض زلقة!", "أنت في الصدارة!", "أوه! اصطدام", "أُبطئت!", "إفلات خطير!", "إلى الأعلى!", "إلى العربة! بدّل السكة يمينًا أو يسارًا", "إلى القوارب! اتبع التيار", "اركب النعامة! اسحب لأعلى مرتين", "اسحب لأعلى للشقلبة!", "الطريق الذهبي!", "المقطع الأخير!", "انزلاق على السكة!", "انطلاقة صاروخية!", "انهيار ثلجي خلفك!", "تأرجح! اسحب لأعلى قرب النهاية", "توقيت رائع!", "جريًا!", "دوامة!", "رفرفة!", "ساخن! ساخن!", "سحابة رعد فوقك!", "سحب هوائي!", "سرعة اليراعات!", "سقطت!", "طيران! اسحب لأعلى ولأسفل", "قفزة رائعة!", "قفزة مثالية!", "مبكر قليلًا", "هبوط مهتز!", "أصابك!", "أصبت", "صددتها!", "صدّ ضربتك!", "خلفك! اضغط الدرع لتصد الضربة", "سرب نحل يطاردك!", "حلقات", "بوابات"]


func _load() -> void:
	if not net.is_empty():
		_net_connect()
		if TrackData.is_kit():
			TrackData.gold = int(net.gold) % TrackData.br_names().size()
	elif TrackData.is_kit() and not forced_gold:
		TrackData.gold = randi() % TrackData.br_names().size()
	TrackData.short_end = TUTORIAL_END if tutorial else float(stage.to) if not stage.is_empty() else -1.0
	TrackData.start_s = float(stage.get("from", 0))
	if tutorial:
		TrackData.gold = -1
	data = TrackData.new()
	_total_coins = data.coins.size()
	runner = Runner.new(data)
	logic = RaceLogic.new(runner, randi() % RaceLogic.RACERS, randi()) if net.is_empty() else RaceLogic.new(runner, int(net.me), int(net.seed))
	player_id = Settings.selected_character if Characters.is_playable(Settings.selected_character) else Characters.DEFAULT
	if not net.is_empty():
		player_id = net.slots[logic.player].char
	runner.set_character(player_id)
	replay = Replay.new(self)
	add_child(replay)
	runner.up = Upgrades.mul(player_id)
	costumes.merge(forced_costumes)
	if not costumes.has(player_id):
		costumes[player_id] = Rewards.worn(player_id)
	hud.costumes = costumes
	hud.set_player(player_id)
	rival_ids = Characters.rivals_for(player_id, RaceLogic.RACERS - 1, randi() & 0x7fffffff) if forced_rivals.is_empty() else forced_rivals
	if cup >= 0:
		rival_ids = Ranking.cup_rivals(cup, player_id)
	if stage.get("boss", "") != "":
		logic.parry_more = 0.12
		rival_ids = [stage.boss if stage.boss != player_id else "kung" if player_id != "kung" else "zain"]
		costumes[rival_ids[0]] = 5
	if not net.is_empty():
		rival_ids = []
		for i in range(RaceLogic.RACERS):
			costumes[net.slots[i].char] = int(net.slots[i].costume)
			if i != logic.player:
				rival_ids.append(net.slots[i].char)
		logic.go_online(net.slots.map(func(q): return bool(q.bot)), Net.hosting, Net.send_ev)
	var ri := 0
	for i in range(RaceLogic.RACERS):
		if i != logic.player:
			logic.runners[i].set_character(rival_ids[ri])
			ri += 1
	loading = LoadingScreen.new()
	add_child(loading)
	for rid in rival_ids:      # بعض المنافسين يأتون بأزياء من المتجر
		if not costumes.has(rid):
			costumes[rid] = randi_range(1, Rewards.COSTUMES_N) if randf() < 0.35 and not tutorial else 0
	var card_names := {}
	for q in net.get("slots", []):
		if not q.bot:
			card_names[q.char] = q.name
	loading.setup([player_id] + rival_ids, player_id, costumes, card_names)
	Snd.preload_sfx()
	Snd.preload_voices([player_id] + rival_ids)
	var nm := []
	for k in range(TrackData.br_names().size()):
		nm.append(Loc.t(TrackData.br_name(k)))
	loading.warm(WARM.map(func(x): return Loc.t(x)) + ([player_id] + rival_ids).map(func(x): return Characters.short_name(x)), nm)
	curve = Pace.new(2 if tutorial or board or not stage.is_empty() else Settings.pace if net.is_empty() else int(net.pace))      # التدريب سريع دائمًا
	pace = curve.a
	runner.peace = 10.0 if tutorial else 2.5
	_connect_runner()
	logic.racer_hit.connect(_on_racer_hit)
	if RaceLogic.elim:
		_setup_elim()
	logic.ability_used.connect(_on_ability_used)
	logic.racer_slowed.connect(func(v: int, _by: int):
		if v == logic.player:
			hud.show_banner(Loc.t("أُبطئت!"), RaceFx.SLOW_COLOR))
	logic.trap_sprung.connect(func(v: int):
		if v == logic.player:
			hud.show_banner(Loc.t("أرض زلقة!"), Color("e8b0ff")))
	view = TrackView.new()
	add_child(view)
	var prof := Settings.profile()
	await view.build(data, float(prof.density), func(p: float):
		loading.set_progress(p * 0.9)
		await get_tree().process_frame)
	view.fade.env = env
	view.fade.sun = sun
	view.apply_quality()
	Settings.quality_changed.connect(view.apply_quality)
	_build_player()
	_build_rivals()
	_build_fx()
	if RaceLogic.elim:
		_build_gates()
	hud.controls.input = runner.input
	_apply_controls()
	hud.settings_closed.connect(_apply_controls)
	hud.set_coins(0)
	var ics := []
	var cls := []
	for i in range(RaceLogic.RACERS):
		var cid := char_of(i)
		ics.append(load("res://assets/ui/hud/face_fox.png") if cid == "fox" and int(costumes.get(cid, 0)) == 0 else Characters.face(cid, int(costumes.get(cid, 0))))
		cls.append(Color("ffd23a") if i == logic.player else Color("ff7a6a"))
	hud.set_map(data, logic, ics, cls)
	hud.prepare_routes([] if TrackData.has_warps() else data.choices.map(func(c): return [Loc.t(c.name), float(c.sg) > 0.0, int(c.k) >= 0 and TrackData.gold == int(c.k)]))
	if tutorial:
		coach = Coach.new()
		hud.root.add_child(coach)
		coach.setup(runner, logic, data, hud.controls)
		coach.skipped.connect(func():
			Settings.tutorial_done = true
			Settings.save_settings()
			tutorial_skipped.emit())
	_reset_camera()
	view.update_visibility(runner.s, float(prof.view))
	_countdown_t = 0.0
	_count_stage = 4
	if skip_intro:
		loading.queue_free()
		_begin_countdown()
		return
	# إطارات إحماء خلف شاشة التحميل: تُجمَّع الشيدرات ولا يتقطع أول مشهد
	intro = IntroCinema.new()
	add_child(intro)
	intro.visible = false
	intro.setup(self, short_intro)
	_sync_foxy(0.0)
	var pre := Prewarm.build(self, cam)
	for i in range(8):
		await get_tree().process_frame
	pre.queue_free()
	if not net.is_empty():
		loading.set_progress(1.0)
		loading.say(Loc.t("بانتظار بقية الأصدقاء..."))
		if Net.on():
			Net.loaded()
		else:      # غادر المضيف أثناء التحميل
			_go_at = -1.0
			_on_host_lost()
		while _go_at < 0.0:
			await get_tree().process_frame
			if not is_inside_tree():
				return
	loading.finish()
	intro.visible = true
	intro.play_music()
	phase = Phase.INTRO


## إعدادات القيادة: عند البداية وبعد إغلاق الإعدادات أثناء السباق.
func _apply_controls() -> void:
	hud.controls.sensitivity = Settings.steer_sensitivity
	hud.controls.lanes = Settings.lane_mode
	runner.lanes = Settings.lane_mode
	runner.glide_k = Runner.sense(Settings.steer_sensitivity)
	runner.assist = 0 if tutorial or not Settings.assist or not Settings.lane_mode else (2 if RaceLogic.level == 0 else 1)
	runner._aim(runner.x)
	hud.controls.scheme = Settings.control
	hud.controls.reset_fingers()


func _begin_countdown() -> void:
	foxy.visible = true
	for i in range(RaceLogic.RACERS):
		_foxy_of(i).stop_emote()
	phase = Phase.COUNTDOWN
	hud.visible = true
	Perf_reset()


## شخصية المتسابق في الخانة i.
func char_of(i: int) -> String:
	return logic.runners[i].ability


func Perf_reset() -> void:
	_frame_times.clear()
	_perf_window = 0.0


# ------------------------------------------------------------------ بيئة
func _setup_environment() -> void:
	var prof := Settings.profile()
	Lite.refresh(Settings.quality == Settings.Quality.LOW)
	Toon.detail_enabled = float(prof.density) >= 0.5
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color("2f78e0")
	pm.sky_horizon_color = Color("cfe8ff")
	pm.sky_curve = 0.22
	pm.sky_energy_multiplier = 1.05
	pm.ground_horizon_color = Color("bfe0ff")
	pm.ground_bottom_color = Color("8fc6e8")
	pm.sun_angle_max = 25.0
	pm.sun_curve = 0.15
	sky.sky_material = pm
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4b4f0")
	env.ambient_light_energy = 0.38
	env.fog_enabled = bool(prof.fog)
	env.fog_light_color = Color("c4e0ff")
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.35
	if Toon.premium_enabled:
		_apply_jungle_look(pm)
	if TrackData.layout == 3:
		_apply_waterfall_look(pm, prof)
	elif TrackData.is_kit():
		_apply_waterfall_look(pm, prof)
		if TrackData.is_forest():
			_apply_forest_look(pm)
		elif TrackData.is_desert():
			_apply_desert_look(pm)
		elif TrackData.is_city():
			_apply_city_look(pm)
		elif TrackData.is_volcano():
			_apply_volcano_look(pm)
		elif TrackData.is_snow():
			_apply_snow_look(pm)
		else:
			_apply_valley_look(pm)
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load("res://assets/forest/sky.webp" if TrackData.is_forest() else "res://assets/desert/sky.webp" if TrackData.is_desert() else "res://assets/city/sky.webp" if TrackData.is_city() else "res://assets/volcano/sky.webp" if TrackData.is_volcano() else "res://assets/snow/sky.webp" if TrackData.is_snow() else "res://assets/valley/sky.webp")
		sky.sky_material = pano
		sky.process_mode = Sky.PROCESS_MODE_QUALITY
		sky.radiance_size = Sky.RADIANCE_SIZE_32
	_sky_node = WorldEnvironment.new()
	_sky_node.environment = env
	add_child(_sky_node)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 32, 0)
	sun.light_energy = 0.82
	sun.light_color = Color("fff0d6")
	sun.shadow_enabled = bool(prof.shadows)
	if Toon.premium_enabled or NatureKit.enabled:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL   # مرور واحد بدل اثنين
		sun.directional_shadow_max_distance = 42.0
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 55.0
	sun.shadow_bias = 0.06
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.6
	sun.shadow_normal_bias = 1.2
	if TrackData.layout == 4:
		sun.rotation_degrees = Vector3(-50, 38, 0)
		sun.light_color = Color("ffe9c0")
		sun.light_energy = 1.02
	if TrackData.is_forest():      # ضوء قمر فيروزي قوي
		sun.rotation_degrees = Vector3(-52, 28, 0)
		sun.light_color = Color("bfe8ff")
		sun.light_energy = 0.95
	if TrackData.is_desert():      # شمس عالية ساطعة
		sun.rotation_degrees = Vector3(-48, 40, 0)
		sun.light_color = Color("fff0cc")
		sun.light_energy = 1.12
	if TrackData.is_city():      # ضوء قمر بنفسجي
		sun.rotation_degrees = Vector3(-52, 28, 0)
		sun.light_color = Color("c8c4ff")
		sun.light_energy = 0.95
	if TrackData.is_volcano():      # شمس غروب منخفضة دافئة
		sun.rotation_degrees = Vector3(-40, 34, 0)
		sun.light_color = Color("ffd0a0")
		sun.light_energy = 1.0
	if TrackData.is_snow():      # ضوء قمر ساطع بارد
		sun.rotation_degrees = Vector3(-46, -34, 0)
		sun.light_color = Color("dfe9ff")
		sun.light_energy = 1.0
	if Toon.premium_enabled:
		sun.rotation_degrees = Vector3(-38, 28, 0)
		sun.light_color = Color("ffe6c4")
		sun.light_energy = 0.70
	if not tutorial and net.is_empty() and TrackData.is_kit():      # مع الأصدقاء يرى الجميع الحلبة نفسها
		DayTime.apply(track_id, forced_time if forced_time >= 0 else int(Settings.times.get(track_id, 0)), env, sun)
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 56.0
	cam.near = 0.2
	cam.far = float(prof.view) + 380.0
	add_child(cam)
	cam.make_current()
	Settings.apply_to_viewport(get_viewport(), sun)


## مظهر حلبة الشلالات: سماء زرقاء صافية، ألوان أكثر حيوية، توهج خفيف وضباب هوائي
func _apply_waterfall_look(pm: ProceduralSkyMaterial, prof: Dictionary) -> void:
	pm.sky_top_color = Color("1f7bff")
	pm.sky_horizon_color = Color("b8e4ff")
	pm.ground_horizon_color = Color("b8e4ff")
	env.fog_light_color = Color("cde8ff")
	env.fog_density = 0.0026
	env.fog_sky_affect = 0.15
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.08
	if Settings.quality != Settings.Quality.LOW:
		env.glow_enabled = true
		env.glow_intensity = 0.4
		env.glow_bloom = 0.14
		env.glow_hdr_threshold = 0.92
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT


## التوهج يفتّح الصورة؛ في الجودة المنخفضة يُطفأ فنعوضه بالسطوع كي لا تعتم الحلبة (يعمل أيضًا عند التخفيض أثناء السباق).
var _fog := []


func _quality_look() -> void:
	if env == null or not TrackData.is_kit():
		return
	var low := Settings.quality == Settings.Quality.LOW
	env.glow_enabled = not low
	env.adjustment_brightness = 1.30 if low else 1.0
	env.adjustment_contrast = 1.0 if low else 1.05
	if env.fog_mode == Environment.FOG_MODE_DEPTH:      # الجودة المنخفضة ترسم مسافة أقصر: الضباب يخفي آخرها
		if _fog.is_empty():
			_fog = [env.fog_depth_begin, env.fog_depth_end, env.fog_density]
		env.fog_depth_begin = minf(_fog[0], 22.0) if low else _fog[0]
		env.fog_depth_end = minf(_fog[1], 98.0 if Settings.slow else 118.0) if low else _fog[1]
		env.fog_density = maxf(_fog[2], 0.94) if low else _fog[2]


## وادي الشلالات: شمس دافئة، ظلال زرقاء ناعمة، وضباب سماوي يفصل العمق.
func _apply_valley_look(pm: ProceduralSkyMaterial) -> void:
	pm.sky_top_color = Color("2f8cf0")
	pm.sky_horizon_color = Color("bfe6ff")
	pm.ground_horizon_color = Color("bfe6ff")
	pm.sky_curve = 0.16
	env.ambient_light_color = Color("a9c2f2")
	env.ambient_light_energy = 0.50
	env.fog_light_color = Color("a9d8f2")
	env.fog_mode = Environment.FOG_MODE_DEPTH      # القريب صافٍ والبعيد يذوب في زرقة، كما في المرجع
	env.fog_depth_begin = 26.0
	env.fog_depth_end = 240.0
	env.fog_depth_curve = 0.85
	env.fog_density = 0.86
	env.fog_sky_affect = 0.0
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.07
	_quality_look()
	if not Settings.quality_changed.is_connected(_quality_look):
		Settings.quality_changed.connect(_quality_look)


## الغابة: غسق فيروزي مضيء بضباب ساحر.
func _apply_forest_look(pm: ProceduralSkyMaterial) -> void:
	pm.sky_top_color = Color("12265f")
	pm.sky_horizon_color = Color("7eece2")
	env.ambient_light_color = Color("86c8e8")
	env.ambient_light_energy = 0.62
	env.fog_light_color = Color("3fb4b4")
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 24.0
	env.fog_depth_end = 190.0
	env.fog_depth_curve = 0.85
	env.fog_density = 0.88
	env.fog_sky_affect = 0.0
	env.adjustment_saturation = 1.10
	_quality_look()
	if not Settings.quality_changed.is_connected(_quality_look):
		Settings.quality_changed.connect(_quality_look)


## الصحراء: نهار ساطع وضباب رملي خفيف.
func _apply_desert_look(pm: ProceduralSkyMaterial) -> void:
	pm.sky_top_color = Color("1c6cd6")
	pm.sky_horizon_color = Color("ffe2b0")
	env.ambient_light_color = Color("b8b4e0")
	env.ambient_light_energy = 0.52
	env.fog_light_color = Color("f2d2a0")
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 330.0
	env.fog_depth_curve = 0.9
	env.fog_density = 0.66
	env.fog_sky_affect = 0.0
	env.adjustment_saturation = 1.02
	_quality_look()
	if not Settings.quality_changed.is_connected(_quality_look):
		Settings.quality_changed.connect(_quality_look)


## المدينة: ليل نيون بضباب بنفسجي.
func _apply_city_look(pm: ProceduralSkyMaterial) -> void:
	pm.sky_top_color = Color("14104a")
	pm.sky_horizon_color = Color("b050c0")
	env.ambient_light_color = Color("9a8cf0")
	env.ambient_light_energy = 0.85
	env.fog_light_color = Color("5a3a9a")
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 300.0
	env.fog_depth_curve = 0.9
	env.fog_density = 0.72
	env.fog_sky_affect = 0.0
	env.adjustment_saturation = 1.08
	_quality_look()
	if not Settings.quality_changed.is_connected(_quality_look):
		Settings.quality_changed.connect(_quality_look)


## البركان: غروب بنفسجي برتقالي وضباب رماد دافئ.
func _apply_volcano_look(pm: ProceduralSkyMaterial) -> void:
	pm.sky_top_color = Color("4a2880")
	pm.sky_horizon_color = Color("ff8a54")
	env.ambient_light_color = Color("b896d8")
	env.ambient_light_energy = 0.78
	env.fog_light_color = Color("b8607a")
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 38.0
	env.fog_depth_end = 340.0
	env.fog_depth_curve = 0.9
	env.fog_density = 0.72
	env.fog_sky_affect = 0.0
	env.adjustment_saturation = 1.12
	_quality_look()
	if not Settings.quality_changed.is_connected(_quality_look):
		Settings.quality_changed.connect(_quality_look)


## قمة الثلج: ليل أزرق، ظلال نيلية، وضباب بارد يذيب البعيد في الأفق.
func _apply_snow_look(pm: ProceduralSkyMaterial) -> void:
	pm.sky_top_color = Color("12266e")
	pm.sky_horizon_color = Color("78a8ee")
	env.ambient_light_color = Color("7f9bf0")
	env.ambient_light_energy = 0.46
	env.fog_light_color = Color("7fa9ea")
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 34.0
	env.fog_depth_end = 300.0
	env.fog_depth_curve = 0.9
	env.fog_density = 0.80
	env.fog_sky_affect = 0.0
	env.adjustment_saturation = 1.10
	_quality_look()
	if not Settings.quality_changed.is_connected(_quality_look):
		Settings.quality_changed.connect(_quality_look)


## مظهر الغابة الواقعي (وضع premium): سماء أقل تشبعًا، ضباب أخضر مزرق للعمق، إضاءة دافئة، تحويل ألوان سينمائي.
func _apply_jungle_look(pm: ProceduralSkyMaterial) -> void:
	pm.sky_top_color = Color("3d6fb0")
	pm.sky_horizon_color = Color("b9cfc2")
	pm.ground_horizon_color = Color("9db8a6")
	pm.ground_bottom_color = Color("52705c")
	pm.sky_energy_multiplier = 0.95
	env.ambient_light_color = Color("8fb08f")
	env.ambient_light_energy = 0.40
	env.fog_light_color = Color("a9c3b0")
	env.fog_density = 0.0026
	env.fog_sky_affect = 0.40
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.08


func _build_player() -> void:
	foxy = Foxy.create(true, player_id, int(costumes.get(player_id, 0)))
	add_child(foxy)
	if player_id in ["fox", "zain"]:
		_build_ghosts()
	foxy.emote_id = Rewards.equipped("emote")
	var low := int(Settings.quality) == 0
	trail_fx = TrailFx.make(forced_trail if forced_trail >= 0 else Rewards.equipped("trail"), low)
	if trail_fx:
		add_child(trail_fx)
	_build_best()
	_sync_foxy(0.0)


## «سابق طيفك»: نموذج واحد شفاف يعيد أفضل سباق سابق على هذه الحلبة بعدد اللفات نفسه.
func _build_best() -> void:
	if tutorial or RaceLogic.elim or not net.is_empty() or not TrackData.is_kit() or not stage.is_empty():
		return
	my_run = GhostRun.new()
	my_run.id = player_id
	my_run.costume = int(costumes.get(player_id, 0))
	if board and Leader.daily:
		best_run = Leader.day_ghost
	elif Settings.ghost:
		best_run = GhostRun.open(Settings.rec_id(track_id, TrackData.LAPS))
	if best_run == null:
		return
	_best_f = Foxy.create(false, best_run.id, best_run.costume)
	add_child(_best_f)
	_best_m = Toon.ghost(Color(0.55, 0.92, 1.0))
	for c in _best_f.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_override = _best_m
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_best_f.visible = false


func _tick_best(delta: float) -> void:
	if my_run == null or phase != Phase.RACING:
		if _best_f and phase != Phase.RACING:
			_best_f.visible = false
		return
	var t := real_t(runner.time)
	my_run.record(t, runner.prog(), foxy.global_transform, foxy.anim, foxy.vy)
	if _best_f == null:
		return
	_best_f.global_transform = best_run.at(t)
	_best_f.run_speed = lerpf(_best_f.run_speed, best_run.speed, 1.0 - exp(-delta * 8.0))
	if best_run.anim == Foxy.Anim.JUMP and _best_f.anim != Foxy.Anim.JUMP:
		_best_f.notify_jump()
	_best_f.anim = best_run.anim as Foxy.Anim
	_best_f.vy = best_run.vy
	var c := _best_f.global_position.distance_to(cam.global_position)
	var near := _best_f.global_position.distance_to(foxy.global_position)
	_best_f.visible = not best_run.over(t) and c > 3.2 and c < 90.0
	_best_f.set_process(_best_f.visible)
	_best_m.albedo_color.a = 0.42 * smoothstep(0.5, 2.2, near)      # يتلاشى فوق اللاعب كي لا يغطيه


func _build_rivals() -> void:
	var prof := Settings.profile()
	var k := 0
	var font := UiKit.font()
	for i in range(RaceLogic.RACERS):
		if i == logic.player:
			continue
		var cid: String = rival_ids[k]
		var f := Foxy.create(bool(prof.outline), cid, int(costumes.get(cid, 0)))
		add_child(f)
		if stage.get("boss", "") != "":      # الزعيم أضخم من الجميع
			f.scale = Vector3.ONE * 1.25
		if f is FoxyGLB and (f as FoxyGLB).face != null:
			(f as FoxyGLB).face.can_glance = true
		var lb := Label3D.new()
		lb.text = _name_of(i)
		lb.font = font
		lb.font_size = 56
		lb.pixel_size = 0.0042
		lb.outline_size = 14
		lb.outline_modulate = Color("1a1040")
		lb.modulate = Color.from_hsv(fposmod(0.08 + float(RaceLogic.HUES[k]) / TAU, 1.0), 0.55, 1.0)
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.fixed_size = false
		lb.position = Vector3(0, 2.45, 0)
		f.add_child(lb)
		var rr := logic.runners[i]
		rr.punch_started.connect(func():
			var ps := [i, logic.punch_side(i), logic.punch_target(i), rr.super_punch]
			replay.ev("punch", ps)
			f.start_punch(ps[1], ps[2], ps[3])
			if randf() < 0.6:
				_voice(i, "punch", -5.0))
		rr.winding.connect(func(t: float):
			replay.ev("wind", [i, t])
			f.start_wind(t))
		rr.jumped.connect(func():
			replay.ev("jump", [i])
			f.notify_jump())
		rr.trick.connect(func(k: String):
			if k == "hop2":
				f.start_hop()
				ab_fx.burst(i, "bibo"))
		rr.fell.connect(func(): _voice(i, "fall", -2.0))
		rr.landed.connect(func(hard: bool):
			replay.ev("land", [i, hard])
			f.notify_land(hard))
		rr.stumbled.connect(func(kind: String):
			replay.ev("stumble", [i, _hit_power(kind)])
			f.notify_hit(_hit_power(kind)))
		rr.punch_cancelled.connect(func(): f.punch_t = -1.0)
		rivals.append({"foxy": f, "idx": i, "label": lb, "color": lb.modulate})
		if not net.is_empty():
			f.emote_id = int(net.slots[i].emote)
			if not net.slots[i].bot:      # الصديق: اسمه أوضح، وأثره المختار
				lb.font_size = 72
				lb.modulate = Color("8dffb0")
				rivals[-1].color = lb.modulate
				if int(net.slots[i].trail) > 0:
					_add_rival_trail(rivals.size() - 1, int(net.slots[i].trail))
		elif randf() < 0.3:
			f.emote_id = randi_range(1, Extras.EMOTES.size() - 1)
		k += 1
	if net.is_empty() and int(Settings.quality) > 0 and not tutorial and randf() < 0.5 and not rivals.is_empty():
		_add_rival_trail(randi_range(0, rivals.size() - 1), randi_range(1, Extras.TRAILS.size() - 1))


func _add_rival_trail(i: int, kind: int) -> void:
	var t := TrailFx.make(kind, true)
	if t:
		add_child(t)
		rival_trails.append([t, i])


func _build_fx() -> void:
	fx = RaceFx.new()
	add_child(fx)
	_build_pro_fx()
	if logic.items:
		item_fx = ItemFx.new()
		add_child(item_fx)
		item_fx.setup(logic)
		logic.items.picked.connect(_on_item_picked)
		logic.items.used.connect(_on_item_used)
		logic.items.hit.connect(_on_item_hit)
		logic.items.blocked.connect(_on_item_blocked)
		logic.items.splashed.connect(_on_item_splash)
		logic.items.burst.connect(_on_item_burst)
		hud.controls.items_on = true
	if TrackData.is_forest():
		forest_fx = ForestFx.new()
		add_child(forest_fx)
		forest_fx.setup(logic)
	if TrackData.is_desert() or TrackData.LAPS > 1:
		_warp_rect = ColorRect.new()
		_warp_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_warp_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_warp_rect.color = Color(0.6, 1.0, 0.7, 0.0)
		var wl := CanvasLayer.new()
		wl.layer = 0
		add_child(wl)
		wl.add_child(_warp_rect)
	_lap_text(0)
	_calm = [env.fog_light_color, env.ambient_light_color, sun.light_color]
	if TrackData.LAPS > 1 and TrackData.loops() == 1:
		_lap_gate = _build_lap_gate()
	if TrackData.is_desert():
		desert_fx = DesertFx.new()
		add_child(desert_fx)
		desert_fx.setup(logic)
	if TrackData.is_city():
		city_fx = CityFx.new()
		add_child(city_fx)
		city_fx.setup(logic, view, self)
	if TrackData.is_volcano():
		volc_fx = VolcFx.new()
		add_child(volc_fx)
		volc_fx.setup(logic, view)
	if TrackData.is_snow():
		snow_fx = SnowFx.new()
		add_child(snow_fx)
		snow_fx.setup(logic)
	ab_fx = AbilityFx.new()
	add_child(ab_fx)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_speed_rect = MeshInstance2D.new()
	_speed_rect.mesh = _speed_mesh()
	_speed_mat = ShaderMaterial.new()
	_speed_mat.shader = load("res://shaders/speed_lines.gdshader")
	_speed_rect.material = _speed_mat
	_speed_rect.visible = false
	layer.add_child(_speed_rect)
	sharp = Sharp.add(self)
	# ظل دائري تحت القدمين: يوضّح الارتفاع عند القفز حين تُغلق الظلال الحقيقية (جودة منخفضة)
	var blob_mb := MeshBuilder.new()
	blob_mb.add_cylinder(0.55, 0.55, 0.01, Color(0, 0, 0, 1), Transform3D.IDENTITY, 14)
	var blob_mesh := blob_mb.build()
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0, 0, 0, 0.30)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.vertex_color_use_as_albedo = false
	_blob = MeshInstance3D.new()
	_blob.mesh = blob_mesh
	_blob.material_override = bm
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blob)
	for rv in rivals:
		var b := MeshInstance3D.new()
		b.mesh = blob_mesh
		b.material_override = bm
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		_rival_blobs.append(b)
	_dust = CPUParticles3D.new()
	_dust.amount = 18
	_dust.lifetime = 0.55
	_dust.local_coords = false
	_dust.emitting = false
	_dust.direction = Vector3(0, 1, 1)
	_dust.spread = 38.0
	_dust.initial_velocity_min = 0.8
	_dust.initial_velocity_max = 2.2
	_dust.gravity = Vector3(0, 1.0, 0)
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.2
	var sm := AbilityFx.quad("soft", false)
	sm.size = Vector2(0.62, 0.62)
	_dust.mesh = sm
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.95, 0.85, 0.7))
	g.set_color(1, Color(1, 0.95, 0.85, 0.0))
	_dust.color_ramp = g
	add_child(_dust)
	for i in range(6):
		var p := CPUParticles3D.new()
		p.amount = 10
		p.lifetime = 0.5
		p.one_shot = true
		p.explosiveness = 1.0
		p.emitting = false
		p.local_coords = false
		p.direction = Vector3(0, 1, 0)
		p.spread = 180.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 4.5
		p.gravity = Vector3(0, -6, 0)
		var q := AbilityFx.quad("star", true)
		q.size = Vector2(0.42, 0.42)
		p.color = Color(1.0, 0.84, 0.35)
		p.mesh = q
		add_child(p)
		_sparks.append(p)
	# حطام الصناديق
	var chunk_mb := MeshBuilder.new()
	chunk_mb.add_rbox(Vector3(0.3, 0.12, 0.3), 0.04, Color("c98a4a") if TrackData.is_desert() or TrackData.is_forest() else Color("7a8cff") if TrackData.is_city() else Color("8a5a40") if TrackData.is_volcano() else Color("9fe0ff") if TrackData.is_snow() else Color("d49a5a"), Transform3D.IDENTITY, 2)
	var chunk_mesh := chunk_mb.build()
	for i in range(28):
		var mi := MeshInstance3D.new()
		mi.mesh = chunk_mesh
		mi.material_override = Toon.solid(false)
		mi.visible = false
		add_child(mi)
		_debris.append({"node": mi, "v": Vector3.ZERO, "w": Vector3.ZERO, "t": 0.0})


func _connect_runner() -> void:
	runner.jumped.connect(func():
		replay.ev("jump", [logic.player])
		Snd.sfx("jump", -8.0)
		if randf() < 0.35:
			_voice(logic.player, "jump", -8.0)
		_buzz(18)
		if foxy:
			foxy.notify_jump())
	runner.landed.connect(func(hard: bool):
		replay.ev("land", [logic.player, hard])
		Snd.sfx("land", -6.0 if hard else -13.0)
		if hard:
			_shake = maxf(_shake, 0.12)
			_buzz(30)
		if foxy:
			foxy.notify_land(hard)
		_puff())
	runner.stumbled.connect(func(kind: String):
		replay.ev("stumble", [logic.player, _hit_power(kind)])
		if kind != "hit":
			Snd.sfx("hurt", -8.0)
			_voice(logic.player, "hurt", -3.0)
		if kind != "hit":
			Missions.add("hits")
		_shake = 0.35
		_buzz(60)
		if foxy:
			foxy.notify_hit(_hit_power(kind))
		if kind != "hit":      # للضربة كلمتها الكرتونية فوق المتسابق، ونص ثانٍ كان يتراكب معها
			hud.show_banner(Loc.t("أوه! اصطدام"), Color("ff9a8a")))
	runner.punch_started.connect(func():
		Snd.sfx("swing", -7.0)
		if randf() < 0.6:
			_voice(logic.player, "punch", -4.0)
		if foxy:
			var ps := [logic.player, logic.punch_side(logic.player), logic.punch_target(logic.player), runner.super_punch]
			replay.ev("punch", ps)
			foxy.start_punch(ps[1], ps[2], ps[3]))
	runner.punch_cancelled.connect(func():
		if foxy:
			foxy.punch_t = -1.0)
	runner.parry_started.connect(func():
		Snd.sfx("swing", -9.0, 1.5)
		_buzz(12))
	logic.parried.connect(_on_parried)
	logic.punch_won.connect(func(w: int, l: int):
		if w == logic.player:
			hud.show_trick(Loc.t("سبقته!"), Color("9dff7a"))
		elif l == logic.player:
			hud.show_trick(Loc.t("سبقك باللكمة!"), Color("ff9a8a")))
	runner.punch_hit.connect(_on_punch_hit)
	runner.trick.connect(_on_trick)
	runner.gate_passed.connect(_on_gate)
	logic.avalanche_started.connect(_on_avalanche)
	runner.rerouted.connect(_on_reroute)
	runner.lap_started.connect(_on_new_lap)
	runner.route_picked.connect(_on_route_picked)
	runner.coin_collected.connect(func(i: int):
		Snd.sfx("coin", -11.0, 1.0 + 0.04 * float(runner.coins_got % 6), 0.0)
		Missions.add("coins")
		view.hide_coin(i)
		hud.set_coins(runner.coins_got)
		_spark(data.world(data.coins[i].x, data.coins[i].y, data.coins[i].z)))
	runner.boosted.connect(func():
		Snd.sfx("boost", -5.0)
		Haptics.play("boost"))
	runner.fell.connect(func():
		Snd.sfx("fall", -12.0)
		_voice(logic.player, "fall", -1.0)
		Haptics.play("heavy")
		hud.show_banner(Loc.t("سقطت!"), Color("ff9a8a")))
	runner.finished.connect(_on_finished)
	runner.dashed.connect(func():
		Missions.add("ability")
		Haptics.play("boost")
		_ghost_timer = 0.0)


static func _hit_power(kind: String) -> float:
	match kind:
		"hammer":
			return 1.35
		"hit":
			return 1.0
		"crate":
			return 0.7
		"vine":
			return 0.8
		"roller":
			return 1.1
	return 0.95


func _buzz(ms: int) -> void:
	Haptics.play("tick" if ms <= 20 else "soft" if ms <= 35 else "firm" if ms <= 50 else "hit" if ms <= 80 else "heavy")


func _puff() -> void:
	if _dust:
		_dust.restart()


func _spark(pos: Vector3) -> void:
	var p := _sparks[_spark_i % _sparks.size()]
	_spark_i += 1
	p.global_position = pos
	p.restart()
	p.emitting = true


func _on_punch_hit(o: Dictionary) -> void:
	var positions := view.break_crate(o)
	for pos in positions:
		_spawn_debris(pos)
		_spark(pos)
	Snd.sfx("crate", -4.0)
	_shake = maxf(_shake, 0.2)
	_buzz(35)


func _spawn_debris(pos: Vector3) -> void:
	var made := 0
	for d in _debris:
		if d.t > 0.0:
			continue
		var n: MeshInstance3D = d.node
		n.visible = true
		n.global_position = pos + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.3), randf_range(-0.3, 0.3))
		n.scale = Vector3.ONE
		d.v = Vector3(randf_range(-3.0, 3.0), randf_range(2.5, 5.5), randf_range(-4.0, 1.0))
		d.w = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		d.t = 1.1
		made += 1
		if made >= 9:
			break


func track_music() -> String:
	return "forest" if TrackData.is_forest() else "desert" if TrackData.is_desert() else "city" if TrackData.is_city() else "volcano" if TrackData.is_volcano() else "snow" if TrackData.is_snow() else "race"


## صوت متسابق: يخفت مع البعد، ولا يُسمع البعيد.
func _voice(i: int, kind: String, db := 0.0) -> void:
	var far := absf(logic.runners[i].s - eye().s)
	if i == logic.player:
		Snd.voice(char_of(i), kind, db)
	elif far < 24.0:
		Snd.voice(char_of(i), kind, db - 4.0 - far * 0.55)


## لا يضحك في السباق إلا من أصابك أنت، بعد صرختك بلحظة.
var _laugh_cd := 0.0

func _mock(by: int, victim: int) -> void:
	if victim != logic.player or by == logic.player or by < 0 or by >= RaceLogic.RACERS or logic.t_sim < _laugh_cd or phase != Phase.RACING:
		return
	_laugh_cd = logic.t_sim + 2.0
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree() and phase == Phase.RACING and Snd.voice(char_of(by), "laugh", -3.0):
			var f := _foxy_of(by)
			if f is FoxyGLB and (f as FoxyGLB).face != null:
				(f as FoxyGLB).face.talk(1.6))


## صرخة المضروب بعد الضربة بلحظة: معها تمامًا كانت تختفي تحت صوت اللكمة.
func _ouch(i: int) -> void:
	get_tree().create_timer(0.09).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree() and not logic.runners[i].out:
			_voice(i, "hurt", 0.0 if i == logic.player else -3.0))


## صدّ ضربة من خلفه: التفاتة، ودرع من ضوء حوله، والمهاجم هو من يتعثر.
func _on_parried(who: int, by: int) -> void:
	var a := logic.runners[who]
	var f := _foxy_of(who)
	replay.ev("parry", [who])
	if who == logic.player:
		replay.top(95.0, "parry", by)
	f.start_block()
	var xf := Transform3D(data.frame(a.s).basis, data.world(a.s, a.x, data.deck_h(a.s, a.x)))
	fx.ring(xf, Color("3ae0ff"), 2.4)
	_spark(data.world(a.s, a.x, a.y + 1.1))
	if who != logic.player and by != logic.player:
		return
	Snd.sfx("shield", 0.0, 1.15)
	_buzz(50)
	if who == logic.player:
		hud.show_trick(Loc.t("صددتها!"), Color("7fe6ff"))
	else:
		hud.show_trick(Loc.t("صدّ ضربتك!"), Color("ff9a8a"))


func _on_racer_hit(victim: int, attacker: int) -> void:
	_ouch(victim)
	_mock(attacker, victim)
	var vr := logic.runners[victim]
	var pos := data.world(vr.s, vr.x, vr.y + 1.0)
	_spark(pos)
	var ar := logic.runners[attacker]
	var dir := signf(vr.shove_v) if vr.shove_v != 0.0 else 1.0
	var big := absf(vr.shove_v) > RaceLogic.PUNCH_SHOVE + 0.5
	_foxy_of(victim).notify_hit(1.4 if big else 1.0, dir)
	replay.ev("hit", [victim, attacker, 1.4 if big else 1.0, dir])
	if attacker == logic.player:
		replay.top(72.0 + (6.0 if big else 0.0), "hit", victim)
	var vf := _foxy_of(victim)
	fx.impact(vf, (_foxy_of(attacker).global_position - vf.global_position) * 0.35 + Vector3(0, 1.15, 0), big, attacker == logic.player or victim == logic.player)
	var mine := attacker == logic.player or victim == logic.player
	var far := absf(vr.s - eye().s)
	if mine or far < 25.0:
		Snd.sfx("punch", (0.0 if big else -2.0) if mine else -9.0 - far * 0.4)
	if mine:
		if attacker == logic.player:      # الإبطاء مكافأة لضربته هو؛ من يُضرب لا يُسلب منه الإيقاع (طلب علي)
			_slow_t = 0.30 if big else 0.24
	if attacker == logic.player:
		_hits += 1
		_shake = maxf(_shake, 0.18)
		_buzz(30)
	elif victim == logic.player:
		_buzz(60)


func _foxy_of(i: int) -> Foxy:
	if i == logic.player:
		return foxy
	for rv in rivals:
		if rv.idx == i:
			return rv.foxy
	return foxy


const ABILITY_SFX := {"fox": "boost", "bombo": "swing", "ziko": "boost", "robo": "rocket", "lulu": "magic", "dino": "stomp", "bibo": "jump", "batboot": "boost", "kung": "shield", "sosu": "fire", "zain": "zap", "arthur": "ice"}


func _on_ability_used(i: int) -> void:
	var a := logic.runners[i]
	var dist := absf(a.s - eye().s)
	if dist < 30.0:
		Snd.sfx(ABILITY_SFX.get(a.ability, "boost"), -4.0 if i == logic.player else -11.0 - dist * 0.3)
	var rad: float = {"dino": RaceLogic.STOMP_R, "arthur": RaceLogic.STORM_R}.get(a.ability, 2.6)
	var xf := Transform3D(data.frame(a.s).basis, data.world(a.s, a.x, data.deck_h(a.s, a.x)))
	fx.ring(xf, RaceFx.COLORS.get(a.ability, Color.WHITE), minf(rad, TrackData.HALF_W * 1.1))
	ab_fx.burst(i, a.ability)
	replay.ev("ability", [i, a.ability])
	if a.ability == "dino":
		if i == logic.player or absf(a.s - eye().s) < RaceLogic.STOMP_R:
			_shake = maxf(_shake, 0.35)
		_foxy_of(i).notify_land(true)


func _on_finished(t: float) -> void:
	t = real_t(t)
	phase = Phase.FINISHED
	_finish_t = 0.0
	_final_standings = logic.standings()
	_final_rank = _final_standings.find(logic.player) + 1
	hud.show_banner("خط النهاية!", Color("ffe45a"))
	replay.ev("win", [logic.player])
	replay.finished(_final_rank, runner.prog() - logic.runners[_final_standings[1]].prog() if _final_standings.size() > 1 else 99.0)
	_slow_t = 0.55       # لقطة بطيئة لحظة العبور
	Haptics.play("win" if _final_rank == 1 else "hit")
	for c in _confetti:
		c.restart()
		c.emitting = true
	Snd.sfx("cheer", -5.0, 1.0, 0.0)
	if _final_rank <= 3:
		_voice(logic.player, "win", -2.0)
	Snd.stop_music(0.4)
	get_tree().create_timer(3.5).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree() and phase == Phase.FINISHED:
			Snd.music("menu", 1.5))
	hud.controls.enabled = false
	runner.input.steer = 0.0
	hud.controls.reset_fingers()
	if net.is_empty():
		_settle()


## الجوائز والأرقام والمهام: عند الوصول، ومع الأصدقاء حين يُعرف ترتيب الجميع.
func _settle() -> void:
	if _settled:
		return
	_settled = true
	var t := real_t(runner.finish_time)
	_final_standings = logic.standings()
	_final_rank = _final_standings.find(logic.player) + 1
	Settings.races_played += 1
	if _final_rank == 1:
		Settings.wins += 1
	if tutorial:
		Settings.tutorial_done = true
		coach.queue_free()
		coach = null
	var rec := Settings.rec_id(track_id, TrackData.LAPS)      # لكل عدد لفات رقمه القياسي
	var old := Settings.best_of(rec)
	var new_best := not tutorial and not RaceLogic.elim and stage.is_empty() and (old <= 0.0 or t < old)
	if board and Leader.daily and Leader.day_ghost and t < Leader.day_ghost.time:
		hud.show_banner(Loc.t("أنت أسرع من طيف الأول!"), Color("ffe45a"))
	if new_best:
		Settings.set_best(rec, t)
	if my_run != null and not tutorial and not RaceLogic.elim and (new_best or not GhostRun.has(rec)):
		my_run.time = t
		my_run.save(rec)
	if board and my_run != null:
		Leader.send_run(track_id, t, my_run, TrackData.FINISH_S)
	_log_perf()
	Settings.save_settings()
	set_meta("prize", Rewards.race(_final_rank, runner.coins_got, RaceLogic.level, new_best and old > 0.0, TrackData.LAPS))
	if not stage.is_empty():
		set_meta("stage", Adventure.finish(int(stage.n), Adventure.score(stage, _stage_result())))
	Missions.report_race(_final_rank, t / TrackData.LAPS if not RaceLogic.elim and stage.is_empty() else INF)
	Ranking.report_race(_final_rank, runner.coins_got)
	if cup >= 0:
		Ranking.report_cup(_standings_rows().map(func(e): return "me" if e.player else e.character))
	if not tutorial and stage.is_empty():
		if track_id == "waterfalls":
			_challenge(runner.coins_got)
		elif track_id == "volcano" and _final_rank == 1:
			_challenge(RaceLogic.level + 1)
	set_meta("new_best", new_best)


# ------------------------------------------------------------------ دورة اللعب
func _physics_process(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_step(delta)
	_logic_ms = lerpf(_logic_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.1)
	if _droid != null and phase == Phase.RACING:      # أندرويد يرفع أداء المعالج حين يعلم أن الإطار يتأخر
		var us := t0 - _last_us
		_droid.frameWork(clampi(us, 1000, 100000) if us > 17600 else 14500)
	_last_us = t0


var _last_us := 0
var _droid: Object = Engine.get_singleton("CrazyPlay") if Engine.has_singleton("CrazyPlay") else null


func _step(delta: float) -> void:
	if phase == Phase.LOADING or runner == null or foxy == null:
		return
	if not net.is_empty():
		_slow_t = 0.0      # الساعة مشتركة: لا إبطاء للزمن عند أحدهم
	if _slow_t > 0.0:
		_slow_t -= delta / Engine.time_scale
		Engine.time_scale = 1.0 if _slow_t <= 0.0 else (0.12 if _slow_t > 0.16 else 0.45)
	if replay != null and replay.playing:      # أجمل لقطة تُعرض: السباق انتهى ولا محاكاة تحتها
		replay.step(minf(delta, 0.05))
		return
	_track_perf(delta)
	delta = minf(delta, 0.05)
	if phase == Phase.INTRO:
		_sync_foxy(delta)
		intro.step(delta)
		if not net.is_empty() and Net.clock() > _go_at - 2.7:      # العد يبدأ عند الجميع معًا
			intro.done = true
		_update_fx(delta)
		view.update_visibility(runner.s, float(Settings.profile().view))
		sun.global_position = foxy.global_position + Vector3(0, 30, 0)
		if intro.done:
			intro.queue_free()
			intro = null
			_begin_countdown()
			_sync_foxy(0.0)
		return
	match phase:
		Phase.COUNTDOWN:
			_update_countdown(delta)
		Phase.RACING:
			_run_sim(delta)
		Phase.FINISHED:
			_run_sim(delta)
			_finish_t += delta
			if _finish_t > 3.6 and hud.overlay == null:
				if net.is_empty() or logic.humans_done() or _finish_t > NET_WAIT and not RaceLogic.elim:
					_settle()
					_show_result()
				elif _finish_t - delta <= 3.6 and not _spec:
					hud.show_banner(Loc.t("بانتظار بقية الأصدقاء..."), Color("9df0ff"))
	_sync_foxy(delta)
	_update_camera(delta)
	_update_fx(delta)
	_vis_n -= 1
	if _vis_n <= 0 or absf(eye().s - _vis_s) > 6.0:      # لا حاجة لحساب الرؤية كل إطار
		_vis_n = 8
		_vis_s = eye().s
		view.update_visibility(eye().s, float(Settings.profile().view))
	view.update_hammers(runner.time if phase != Phase.COUNTDOWN else 0.0)
	_update_hud()
	_guide(delta)
	if hud.controls.tilt_missing():
		Settings.control = 0
		Settings.save_settings()
		_apply_controls()
		hud.show_banner(Loc.t("هاتفك بلا حسّاس ميل: عدنا إلى لمس الجانبين"), Color("ffd23a"))


## سرعة السباق كله (إعداد اللاعب): المحاكاة تتباطأ بالتساوي للجميع، فتبقى القفزات والمسافات والتوازن كما هي ويزيد وقت رد الفعل.
var pace := 1.0                       # سرعة مرور الزمن الآن
var curve := Pace.new()               # يتصاعد خلال السباق


## زمن المحاكاة -> زمن حقيقي يراه اللاعب
func real_t(t: float) -> float:
	return curve.real(t)


func _run_sim(delta: float) -> void:
	if not net.is_empty():
		delta = _net_delta(delta)
	pace = curve.at(curve.real(logic.t_sim))
	runner.rate = pace
	delta *= pace
	if coach != null and phase == Phase.RACING:
		coach.step(delta)
		delta *= coach.slow
	# خطوات تقسم زمن الإطار بالضبط: لا بقايا زمن تتراكم فتهتز الحركة بين إطار وآخر، وخطوة واحدة تكفي عند 60 إطارًا
	var n := clampi(ceili(delta * 45.0), 1, 4)
	var dt := delta / n
	for q in range(n):
		if autopilot:
			autopilot.update(dt, runner, logic.runners)
		logic.step(dt)
	if not net.is_empty():
		_net_send(delta)
	if replay != null and (phase == Phase.RACING or _finish_t < 2.0):
		replay.rec(delta)
	var cd_total := Runner.RIVAL_COOLDOWN if runner.t_punch_cd > Runner.PUNCH_COOLDOWN + 0.01 else Runner.PUNCH_COOLDOWN
	hud.controls.punch_cd = clampf(runner.t_punch_cd / cd_total, 0.0, 1.0)
	hud.controls.punch_total = cd_total
	hud.controls.shield = runner.threat if runner.t_parry <= 0.0 else 0
	hud.controls.shield_cd = runner.t_parry_cd / Runner.PARRY_CD
	if runner.threat == 2 and not Settings.parry_tip and phase == Phase.RACING and runner.t_parry_cd <= 0.0:      # أول مطارد في حياته: يُشرح الدرع مرة واحدة
		Settings.parry_tip = true
		Settings.save_settings()
		hud.show_banner(Loc.t("خلفك! اضغط الدرع لتصد الضربة"), Color("7fe6ff"))
	var ab_cd := runner.ability_cd()
	hud.controls.special_total = ab_cd
	hud.controls.special_cd = runner.t_dash_cd / ab_cd
	if phase == Phase.RACING and not _last_leg and runner.lap >= TrackData.LAPS - 1 and runner.lap_prog() > TrackData.FINISH_S * 0.86:
		_last_leg = true
		hud.show_banner(Loc.t("المقطع الأخير!"), Color("ff9a3a"))
		Snd.music_pitch(1.06)


func _update_countdown(delta: float) -> void:
	_countdown_t += delta
	if not net.is_empty():
		_countdown_t = 2.7 - (_go_at - Net.clock())
		if _countdown_t < 0.0:
			return
	var stage := 3 - int(_countdown_t / 0.9)
	if stage != _count_stage:
		_count_stage = stage
		if stage >= 1:
			hud.show_countdown(str(stage))
			if stage == 2 and Settings.races_played < 6:
				hud.show_trick(Loc.t("المس لحظة «انطلق!»"), Color("fff2b0"))
			Snd.sfx("count", -4.0)
			Haptics.play("soft")
		elif stage == 0:
			hud.show_countdown("انطلق!", Color("7dffb0"))      # الصورة تُختار بلغة اللعبة داخل Hud
			phase = Phase.RACING
			logic.start()
			_rocket_wait = 0.28
			_try_rocket()
			Snd.sfx("go", -3.0, 1.0, 0.0)
			Haptics.play("firm")
			Snd.music(track_music(), 0.15)
			hud.controls.enabled = true


func _input(ev: InputEvent) -> void:
	var press: bool = (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventKey and ev.pressed and not ev.echo)
	if not press or paused:
		return
	if phase == Phase.COUNTDOWN and _countdown_t > 1.4:
		_tap_t = _countdown_t
		_taps += 1
	elif phase == Phase.RACING and _rocket_wait > 0.0:
		_tap_t = _countdown_t
		_try_rocket()


## لمسة واحدة قريبة من لحظة «انطلق!» (±0.28 ث) تعطي انطلاقة صاروخية؛ الضغط المتكرر لا ينفع.
func _try_rocket() -> void:
	if _rocket_wait <= 0.0 or _taps > 3 or absf(_countdown_t - _tap_t) > 0.28:
		return
	_rocket_wait = 0.0
	runner.rocket_start()


const ITEM_COLORS := {"coconut": Color("c98a50"), "bees": Color("ffd23a"), "balloon": Color("5ab8ff"), "mush": Color("ff6a90"), "twister": Color("f0c878"), "melon": Color("ff5a5a"), "tyre": Color("ffc83a"), "gum": Color("ff7ac0"), "snowball": Color("e8f6ff"), "ice": Color("8fe0ff"), "lava": Color("ff8a2a"), "ash": Color("c8b8b4"), "chili": Color("ff6a3a"), "bubble": Color("a8f0ff"), "cloud": Color("b0c0ff")}
const ITEM_SFX := {"coconut": "throw", "bees": "bees", "balloon": "throw", "chili": "fire", "bubble": "shield", "cloud": "thunder"}
var _bee_warn := false


func _racer_name(i: int) -> String:
	if i == logic.player:
		return Loc.t("أنت")
	for q in range(rivals.size()):
		if rivals[q].idx == i:
			return _name_of(i)
	return ""


## اسم المتسابق: اسم الصديق، أو اسم الشخصية لمنافسي الحاسوب.
func _name_of(i: int) -> String:
	if not net.is_empty() and str(net.slots[i].name) != "":
		return str(net.slots[i].name)
	return Characters.short_name(char_of(i))


func _near_db(i: int, base: float) -> float:
	return base if i == logic.player else base - 6.0 - minf(absf(logic.runners[i].prog() - runner.prog()) * 0.35, 40.0)


func _on_item_picked(i: int, k: String) -> void:
	if k == "full":      # يده ممتلئة: +3 عملات
		Snd.sfx("coin", -4.0, 1.25)
		hud.set_coins(runner.coins_got)
		hud.show_trick("+3", Color("ffd23a"))
		item_fx.pop(data.world(runner.s, runner.x, runner.y + 1.2), Color("ffd23a"))
		_buzz(15)
		return
	if i == logic.player:
		Snd.sfx("gift" if k == "" else "click", -3.0)
		_buzz(15)
		if k != "":
			hud.show_item_msg(k, Loc.t(ItemLogic.NAMES[k]), ITEM_COLORS[k])
	if k == "":
		var r := logic.runners[i]
		if absf(r.s - eye().s) < 60.0:
			item_fx.pop(data.world(r.s, r.x, r.y + 1.2), Color("ffd23a"))


func _on_item_used(i: int, k: String) -> void:
	Snd.sfx(ITEM_SFX.get(k, "throw"), _near_db(i, -3.0))
	var f := _foxy_of(i)
	if k in ItemLogic.THROWN:
		f.start_punch(1.0)
	if k == "cloud" and i != logic.player and runner.prog() > logic.runners[i].prog():
		hud.show_banner(Loc.t("سحابة رعد فوقك!"), ITEM_COLORS[k])


func _on_item_hit(v: int, by: int, k: String) -> void:
	var r := logic.runners[v]
	if absf(r.s - eye().s) < 90.0:
		item_fx.pop(data.world(r.s, r.x, r.y + 1.1), ITEM_COLORS[k])
	if k == "cloud":
		item_fx.strike(v)
	elif k == "twister":
		_spin[v] = 1.0
	Snd.sfx("hurt", _near_db(v, -3.0) if by != logic.player else -6.0)
	replay.ev("item", [v])
	if by == logic.player:
		_hits += 1
		if absf(r.s - runner.s) < 16.0:      # البعيد لا يظهر معه في اللقطة
			replay.top(64.0, "item", v)
	if by == logic.player and absf(r.s - eye().s) < 45.0 or v == logic.player:      # للإصابة بالأداة وقع اللكمة نفسه: توقف خاطف وشرر
		var vf := _foxy_of(v)
		_spark(vf.global_position + Vector3.UP)
		fx.impact(vf, Vector3(0, 1.15, 0), k in ["melon", "lava", "twister", "cloud"], true)
		vf.notify_hit(1.2, 1.0 if v % 2 == 0 else -1.0)
		if v != logic.player:
			_slow_t = maxf(_slow_t, 0.20)
		_shake = maxf(_shake, 0.22)
	_ouch(v)
	_mock(by, v)
	if v == logic.player:
		hud.show_item_msg(k, "%s %s" % [_racer_name(by), Loc.t("أصابك!")], Color("ff8a7a"))
		hud.splat(k)
		_shake = maxf(_shake, 0.35)
		_buzz(70)
	elif by == logic.player:
		hud.show_item_msg(k, "%s %s" % [Loc.t("أصبت"), _racer_name(v)], Color("9dff7a"))
		_buzz(30)


func _on_item_blocked(v: int, k: String) -> void:
	var r := logic.runners[v]
	if absf(r.s - eye().s) < 90.0:
		item_fx.pop(data.world(r.s, r.x, r.y + 1.0), ITEM_COLORS["bubble"])
	if v == logic.player:
		hud.show_item_msg("bubble", Loc.t("صددتها!"), Color("a8f0ff"))
		Snd.sfx("shield", -2.0)


var _spin := {}                 # من لفّته الزوبعة: يدور حول نفسه لحظة (للعرض)


func _on_item_burst(k: String, s: float, x: float) -> void:
	if absf(s - eye().s) < 90.0:
		var p := data.world(s, x, data.deck_h(s, x) + 0.8)
		item_fx.pop(p, ITEM_COLORS[k])
		if k == "melon":
			item_fx.pop(p, Color("6ad04a"))
		elif k == "ash":
			item_fx.pop(p + Vector3.UP * 0.5, Color("6a5e62"))
		Snd.sfx("crate", -9.0)


func _on_item_splash(s: float, x: float) -> void:
	if absf(s - eye().s) < 90.0:
		_splash_at(data.world(s, x, data.deck_h(s, x) + 0.2))
		Snd.sfx("splash", -8.0)


## إنذار: سرب نحل يطاردك.
func _warn_bees() -> void:
	var on := false
	for q in logic.items.shots:
		if q.k == "bees" and int(q.target) == logic.player:
			on = true
	if on and not _bee_warn:
		hud.show_item_msg("bees", Loc.t("سرب نحل يطاردك!"), Color("ffd23a"))
		Snd.sfx("bees", -6.0)
	_bee_warn = on


static var forced_gold := false        # لأدوات التصوير والاختبار
var _hint_j := -1
var cup := -1                         # رقم البطولة إن كان السباق ضمنها
var _chal := 0                        # حصيلة تحدي الحلبة في هذا السباق
var _chal_done := false
var _hint_take := false


## قبل المفترق: لافتة على جهة الطريق البديل باسمه، وبعد الدخول تأكيد.
func _junction_hint() -> void:
	var j := data.choice_at(runner.s)
	hud.controls.choosing = j >= 0
	if runner.lanes and j >= 0 and int(data.choices[j].k) >= 0 and not TrackData.has_warps():
		if runner.s >= float(data.choices[j].s0) and _hint_j < 0 or not runner.door_open(j):
			j = -1
	elif j >= 0 and (runner.s >= TrackData.BR or runner.s > float(data.choices[j].s0) + (6.0 if int(data.choices[j].k) < 0 else 14.0)):
		j = -1      # السحبة المتأخرة تبقى متاحة، لكن اللافتة تختفي
	if runner.lanes and j >= 0 and not TrackData.has_warps() and j == _hint_j:
		var tk := runner.s >= TrackData.BR or runner.s < float(data.choices[j].s0) and runner.lane_takes(data.choices[j])
		if tk != _hint_take:
			_hint_take = tk
			if tk:
				hud.mark_route(true)
				Snd.sfx("click", 0.0, 1.3)
			else:
				hud.unmark_route()
	if j == _hint_j:
		return
	if TrackData.has_warps():      # أسماء البوابات مكتوبة فوقها
		if j >= 0 and _hint_j < 0:
			hud.show_trick(Loc.t("اختر بوابتك: يمينًا أو يسارًا أو في الوسط"), Color("8dffb0"))
		_hint_j = j
		return
	_hint_j = j
	_hint_take = false
	if j >= 0:
		var c: Dictionary = data.choices[j]
		hud.show_route(Loc.t(c.name), float(c.sg) > 0.0, int(c.k) >= 0 and TrackData.gold == int(c.k))
		if runner.pick != 0 and runner.pick_i == j:
			hud.mark_route(runner.pick > 0)
	else:
		hud.hide_route()


func _on_route_picked(_i: int, take: bool) -> void:
	if runner.lanes:      # اللافتة تتابع المسار بنفسها
		return
	hud.mark_route(take)
	Snd.sfx("click", 0.0, 1.3 if take else 0.8)
	_buzz(35 if take else 15)


func _on_reroute(k: int, dy: float) -> void:
	if k >= 0:
		if not runner.lanes:
			hud.hide_route()
		hud.show_trick(Loc.t("الطريق الذهبي!") if TrackData.gold == k else Loc.t(TrackData.br_name(k)), Color("ffd23a") if TrackData.gold == k else Color("9dff7a"))
		Snd.sfx("rankup" if TrackData.gold == k else "near", -4.0)


## حصيلة تحدي الحلبة؛ تُعلن لحظة اكتماله.
func _challenge(v: int) -> void:
	_chal = v
	if tutorial or _chal_done:
		return
	if Challenges.report(track_id, v):
		_chal_done = true
		hud.show_banner(Loc.t("اكتمل التحدي!"), Color("ffd23a"))
		Snd.sfx("rankup")
		_buzz(80)


func _on_trick(kind: String) -> void:
	if kind == "bounce_perfect" and track_id == "forest" or kind == "flutter" and track_id == "desert":
		_challenge(_chal + 1)
	match kind:
		"bubble":
			_on_item_blocked(logic.player, "bubble")
		"start":
			hud.show_trick(Loc.t("انطلاقة صاروخية!"), Color("ff9a3a"))
			Snd.sfx("rocket", -3.0)
			Haptics.play("boost")
			_shake = maxf(_shake, 0.2)
		"rescue":
			Snd.sfx("shield", -4.0, 1.25)
			_buzz(25)
		"bounce":
			ForestFx.squash(view, runner)
			Snd.sfx("boing", -4.0, 1.0)
			_buzz(20)
		"bounce_perfect":
			ForestFx.squash(view, runner)
			hud.show_trick(Loc.t("قفزة مثالية!"), Color("ffd23a"))
			Snd.sfx("boing", -1.0, 1.25)
			_buzz(45)
		"grab":
			hud.show_trick(Loc.t("تأرجح! اسحب لأعلى قرب النهاية"), Color("b8ff8a"))
			Snd.sfx("swing", -3.0, 0.9)
			_buzz(30)
		"swing_ok":
			hud.show_trick(Loc.t("توقيت رائع!"), Color("ffd23a"))
		"swing_early":
			hud.show_trick(Loc.t("مبكر قليلًا"), Color("ffb0a0"))
		"swing_perfect":
			Snd.sfx("rocket", -4.0, 1.25)
			_shake = maxf(_shake, 0.2)
			_buzz(50)
		"swing_off":
			Snd.sfx("jump", -5.0)
		"boat_on":
			hud.show_banner(Loc.t("إلى القوارب! اتبع التيار"), Color("8df0ff"))
			Snd.sfx("splash", -3.0)
			_buzz(40)
		"boat_off":
			Snd.sfx("splash", -8.0, 1.2)
		"whirl":
			hud.show_trick(Loc.t("دوامة!"), Color("8df0ff"))
			Snd.sfx("splash", -2.0, 0.8)
			_shake = maxf(_shake, 0.3)
			_buzz(60)
		"glow":
			hud.show_trick(Loc.t("سرعة اليراعات!"), Color("e8ff6a"))
			Snd.sfx("warp", -9.0, 1.5)
		"mount_on":
			hud.show_banner(Loc.t("اركب النعامة! اسحب لأعلى مرتين"), Color("ffd23a"))
			Snd.sfx("squawk", -2.0)
			_buzz(50)
		"mount_off":
			hud.show_trick(Loc.t("جريًا!"), Color("ffd23a"))
			Snd.sfx("jump", -5.0)
		"flutter":
			hud.show_trick(Loc.t("رفرفة!"), Color("fff2b0"))
			Snd.sfx("swing", -4.0, 1.2)
			_buzz(20)
		"devil":
			hud.show_trick(Loc.t("الزوبعة ترفعك!"), Color("ffd98a"))
			Snd.sfx("rocket", -3.0, 1.2)
			_shake = maxf(_shake, 0.3)
			_buzz(50)
		"warp":
			_reset_camera()
			_warp_rect.color.a = 0.95
			create_tween().tween_property(_warp_rect, "color:a", 0.0, 0.45)
			Snd.sfx("warp", -2.0)
			_buzz(70)
		"wing_on":
			hud.show_banner(Loc.t("طيران! اسحب لأعلى ولأسفل"), Color("5fe4ff"))
			Snd.sfx("rocket", -1.0, 0.9)
			_buzz(60)
			_shake = maxf(_shake, 0.25)
		"wing_off":
			hud.show_trick(Loc.t("جريًا!"), Color("ffd23a"))
			Snd.sfx("jump", -5.0)
		"wing_up", "wing_down":
			Snd.sfx("swing", -7.0, 1.35 if kind == "wing_up" else 0.95)
			_buzz(12)
		"cart_on":
			hud.show_trick(Loc.t("إلى العربة! بدّل السكة يمينًا أو يسارًا"), Color("ffd23a"))
			Snd.sfx("rail", -2.0)
			_buzz(40)
		"cart_off":
			hud.show_trick(Loc.t("جريًا!"), Color("ffd23a"))
			Snd.sfx("jump", -6.0)
		"rail":
			Snd.sfx("rail", -7.0, 1.2)
			_buzz(15)
		"burn":
			hud.show_banner(Loc.t("ساخن! ساخن!"), Color("ff6a3a"))
			Snd.sfx("hurt", -2.0, 1.25)
			Snd.sfx("fire", -5.0)
			_shake = maxf(_shake, 0.3)
			_buzz(80)
		"spin":
			Snd.sfx("swing", -4.0, 1.3)
		"kick":
			Snd.sfx("rocket", -5.0, 1.25)
			_buzz(35)
			if runner.time > 0.0 and Settings.races_played < 8:
				hud.show_trick(Loc.t("اسحب لأعلى للشقلبة!"), Color("fff2b0"))
		"flip":
			replay.top(50.0, "flip")
			hud.show_trick(Loc.t(["شقلبة رائعة!", "دوران 360!", "لفة برغي!"][runner.trick_k]), Color("ffd23a"))
			hud.set_coins(runner.coins_got)
			Snd.sfx("rankup", -4.0, 1.1)
			_buzz(30)
		"grind":
			hud.show_trick(Loc.t("انزلاق على السكة!"), Color("8ff0ff"))
			Snd.sfx("ice", -5.0, 1.2)
			_buzz(40)
		"grind_end":
			Snd.sfx("near", -5.0, 1.15)
		"wobble":
			hud.show_trick(Loc.t("هبوط مهتز!"), Color("ff9a8a"))
			Snd.sfx("hurt", -10.0)
		"surf":
			hud.show_banner(Loc.t("الانهيار يحملك!"), Color("a8f0ff"))
			Snd.sfx("rocket", -1.0, 0.8)
			_shake = maxf(_shake, 0.5)
			_buzz(120)
		"draft":
			hud.show_trick(Loc.t("سحب هوائي!"), Color("8fe4ff"))
			Snd.sfx("boost", -5.0)
		"launch":
			hud.show_trick(Loc.t("إلى الأعلى!"), Color("9df0ff"))
			Snd.sfx("rocket", -2.0, 1.1)
			Haptics.play("boost")
			_shake = maxf(_shake, 0.25)
		"near":
			hud.show_trick(Loc.t("إفلات خطير!"), Color("ffe45a"))
			Snd.sfx("near", -3.0)
			_buzz(20)
		"trait":
			hud.show_trick(Characters.trait_of(player_id)[0], Color("ffb0f0"))
			Snd.sfx("boost", -8.0, 1.2)
		"shield":
			hud.show_trick(Characters.trait_of(player_id)[0], Color("a8f0ff"))
			Snd.sfx("shield", -2.0)
			_buzz(30)
		"hop2":
			foxy.start_hop()
			ab_fx.burst(logic.player, "bibo")
			Snd.sfx("jump", -3.0, 1.35)
			_buzz(20)
		"jump":
			replay.top(42.0, "jump")
			hud.show_trick(Loc.t("قفزة رائعة!"), Color("9dff7a"))
			Snd.sfx("near", -8.0, 1.25)


func _on_gate(combo: int, _i: int) -> void:
	_challenge(_chal + 1)
	if TrackData.is_city():
		CityArt.ring_hit(view, _i)
	Snd.sfx("near", -8.0, 0.95 + 0.07 * mini(combo, 7), 0.0)
	_buzz(12)
	if combo >= 2:
		hud.show_trick("%s ×%d" % [Loc.t("حلقات" if TrackData.is_city() else "بوابات"), combo], Color("7dffb0") if combo < 5 else Color("ffd23a"))


func _on_avalanche() -> void:
	if runner.lap != logic.ava_lap or runner.lap_prog() > float(SnowTrack.AVA[1]):
		return
	hud.show_banner(Loc.t("انهيار ثلجي خلفك!"), Color("ff9a8a"))
	Snd.sfx("rumble", 0.0, 1.0, 0.0)
	_shake = maxf(_shake, 0.35)
	_buzz(160)


## رقم اللفة على الشاشة. البركان حلقة: كل دورة حول الجبل لفة.
func _lap_text(loop: int) -> void:
	if not stage.is_empty():
		hud.lap_label.text = "1/1"
		return
	hud.lap_label.text = "%d/%d" % [runner.lap * TrackData.loops() + loop + 1, TrackData.LAPS * TrackData.loops()]


const LAP_COL := {4: Color(0.25, 0.95, 0.45), 5: Color(0.35, 0.80, 1.0), 7: Color(1.0, 0.35, 0.90), 8: Color(1.0, 0.72, 0.20), 9: Color(0.70, 0.45, 1.0)}
var _calm: Array = []             # ألوان البركان وهو نائم
var _lap_gate: MeshInstance3D      # دوامة داخل قوس النهاية: تنقل إلى قوس البداية، وتختفي في اللفة الأخيرة


func _build_lap_gate() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(12.6, 8.4)
	m.mesh = q
	var sm: ShaderMaterial = DesertArt.portal_mat().duplicate()
	sm.set_shader_parameter("col", LAP_COL.get(TrackData.layout, Color(0.25, 0.95, 0.45)))
	m.material_override = sm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var f := data.frame(TrackData.FINISH_S)
	m.transform = Transform3D(f.basis, data.world(TrackData.FINISH_S + 0.35, 0.0, data.deck_h(TrackData.FINISH_S, 0.0) + 1.7))
	m.visibility_range_end = 150.0
	view.add_child(m)
	return m


## عبر القوس إلى لفة جديدة: ومضة قصيرة والكاميرا خلفه عند قوس البداية بالحركة نفسها.
func _on_new_lap(lp: int) -> void:
	_lap_text(0)
	view.reset_lap()
	_reset_camera()
	view.update_visibility(runner.s, float(Settings.profile().view))
	_vis_n = 0
	if _lap_gate:
		var c: Color = LAP_COL.get(TrackData.layout, Color.WHITE)
		_warp_rect.color = Color(lerpf(c.r, 1.0, 0.5), lerpf(c.g, 1.0, 0.5), lerpf(c.b, 1.0, 0.5), 0.96)
		create_tween().tween_property(_warp_rect, "color:a", 0.0, 0.5)
		Snd.sfx("warp", -2.0)
	var last := lp >= TrackData.LAPS - 1
	if last and _lap_gate:
		_lap_gate.visible = false
	if TrackData.is_volcano():
		on_lap(0)
	else:
		hud.show_banner(Loc.t("اللفة الأخيرة!") if last else Loc.t("لفة جديدة!"), Color("ff9a3a") if last else Color("7dffb0"))
		Snd.sfx("rankup", -3.0)
	if last:
		Snd.music_pitch(1.04)
	_buzz(120)


## البركان: لفة جديدة، ومسار مختلف.
func on_lap(lp: int) -> void:
	_lap_text(lp)
	if lp == 0:
		hud.show_banner(Loc.t("هدأ البركان... قليلًا"), Color("ffd0a0"))
		_volc_tint(_calm[0], _calm[1], _calm[2])
		return
	var last := lp == VolcTrack.LAPS - 1 and runner.lap >= TrackData.LAPS - 1
	hud.show_banner(Loc.t("البركان يستيقظ!") if lp == 1 else Loc.t("الانفجار! اللفة الأخيرة") if last else Loc.t("الانفجار!"), Color("ffb03a") if lp == 1 else Color("ff5a3a"))
	Snd.sfx("rumble", 0.0, 0.9 if lp == 1 else 0.7)
	_shake = maxf(_shake, 0.5)
	_buzz(200)
	_volc_tint(Color("c8647a") if lp == 1 else Color("d86650"), Color("bc92cc") if lp == 1 else Color("c090bc"), Color("ffc698") if lp == 1 else Color("ffb888"))


func _volc_tint(fog: Color, amb: Color, light: Color) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(env, "fog_light_color", fog, 3.0)
	tw.tween_property(env, "ambient_light_color", amb, 3.0)
	tw.tween_property(sun, "light_color", light, 3.0)


## الانتقال بين الجري والتزلج.
func _ride_banner() -> void:
	if runner.riding == _ride_was:
		return
	_ride_was = runner.riding
	if phase == Phase.RACING:
		hud.show_trick(Loc.t("على اللوح!") if _ride_was else Loc.t("جريًا!"), Color("9df0ff"))
		Snd.sfx("boost", -8.0, 1.3 if _ride_was else 0.9)


## تنبيه تغيّر المركز (بعد استقراره لحظة كي لا يومض).
func _track_rank(delta: float) -> void:
	_rank_cd = maxf(_rank_cd - delta, 0.0)
	if phase != Phase.RACING or runner.time < 1.5:
		return
	var rk := logic.rank_of(logic.player)
	if _last_rank == 0:
		_last_rank = rk
	if rk != _last_rank and _rank_cd <= 0.0:
		var up := rk < _last_rank
		hud.pulse_rank(up)
		if up and rk == 1:
			hud.show_banner(Loc.t("أنت في الصدارة!"), Color("ffd54a"))
		_last_rank = rk
		_rank_cd = 0.8


## رذاذ ماء: عند السقوط في النهر وعلى المنحدر المائي.
func _splash_at(pos: Vector3, big := true) -> void:
	for p in _splash:
		if not (p as CPUParticles3D).emitting:
			p.global_position = pos
			p.scale_amount_max = 1.5 if big else 0.7
			p.restart()
			p.emitting = true
			return


func _build_pro_fx() -> void:
	for i in range(3):
		var p := CPUParticles3D.new()
		p.amount = 34
		p.lifetime = 0.9
		p.one_shot = true
		p.explosiveness = 0.92
		p.emitting = false
		p.local_coords = false
		p.direction = Vector3.UP
		p.spread = 38.0
		p.initial_velocity_min = 4.0
		p.initial_velocity_max = 9.5
		p.gravity = Vector3(0, -17.0, 0)
		p.scale_amount_min = 0.5
		var q := AbilityFx.quad("soft", false)
		q.size = Vector2(0.55, 0.55)
		p.mesh = q
		p.color = Color(0.86, 0.98, 1.0, 0.9)
		add_child(p)
		_splash.append(p)
	for i in range(logic.runners.size()):
		var r: Runner = logic.runners[i]
		r.fell.connect(func():
			if absf(r.s - eye().s) < 45.0 and TrackData.layout == 4 and not ValleyArt.gorge_at(r.s).is_empty():
				var wy := data.world(r.s, r.x, 0.0)
				var gg := ValleyArt.gorge_at(r.s)
				wy.y = ValleyArt.gorge_ref(data, gg) + float(gg[2]) + 0.3
				_splash_at(wy)
				Snd.sfx("splash", -3.0 if i == logic.player else -12.0))
	# قصاصات ملونة على جانبي بوابة النهاية
	for sd in [-1.0, 1.0]:
		var c := CPUParticles3D.new()
		c.amount = 70 if Settings.quality != Settings.Quality.LOW else 30
		c.lifetime = 3.2
		c.one_shot = true
		c.explosiveness = 0.8
		c.emitting = false
		c.local_coords = false
		c.direction = (data.right(TrackData.FINISH_S) * -sd * 0.55 + Vector3.UP + data.forward(TrackData.FINISH_S) * 0.5).normalized()
		c.spread = 26.0
		c.initial_velocity_min = 7.0
		c.initial_velocity_max = 15.0
		c.gravity = Vector3(0, -5.0, 0)
		c.damping_min = 1.5
		c.damping_max = 3.0
		c.angular_velocity_min = -500.0
		c.angular_velocity_max = 500.0
		var cm := QuadMesh.new()
		cm.size = Vector2(0.20, 0.12)
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.vertex_color_use_as_albedo = true
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mt.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_OBJECT_DITHER
		mt.distance_fade_min_distance = 1.6
		mt.distance_fade_max_distance = 3.2
		cm.material = mt
		c.mesh = cm
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
		g.colors = PackedColorArray([Color("ff4a4a"), Color("ffd23a"), Color("4ae07a"), Color("4ab0ff"), Color("ff7ad0")])
		c.color_initial_ramp = g
		add_child(c)
		c.global_position = data.world(TrackData.FINISH_S + 1.0, sd * 6.2, data.deck_h(TrackData.FINISH_S, 0.0) + 0.8)
		_confetti.append(c)
	# الجمهور: من شخصيات اللعبة التي لا تتسابق الآن
	if TrackData.is_kit() and Settings.quality != Settings.Quality.LOW:
		var ids: Array = Characters.ROSTER.filter(func(c2): return c2 != player_id and not rival_ids.has(c2))
		var spots := [[TrackData.FINISH_S + 3.0, -7.9], [TrackData.FINISH_S + 6.0, 8.0], [TrackData.FINISH_S + 9.5, -8.1], [TrackData.FINISH_S + 12.5, 8.2]]
		for k in range(mini(spots.size(), ids.size())):
			var f := Foxy.create(false, ids[k])
			add_child(f)
			var ss: float = spots[k][0]
			var sx: float = spots[k][1]
			var pos: Vector3 = TrackData.art()._g(data, ss, sx)
			var to := data.world(ss - 9.0, 0.0, 0.0)
			f.global_position = pos
			f.look_at(Vector3(to.x, pos.y, to.z), Vector3.UP)
			f.scale = Vector3.ONE * Foxy.SCALE_FACTOR
			f.visible = false
			f.set_process(false)
			crowd.append(f)


func _update_pro_fx(delta: float) -> void:
	_rocket_wait = maxf(_rocket_wait - delta, 0.0)
	if forest_fx:
		forest_fx.update(delta, logic, data, eye().s, phase != Phase.INTRO and phase != Phase.COUNTDOWN, self)
	if desert_fx:
		desert_fx.update(delta, logic, data, eye().s, phase != Phase.INTRO and phase != Phase.COUNTDOWN, self)
	if city_fx:
		city_fx.update(delta, logic, data, eye().s, phase != Phase.INTRO and phase != Phase.COUNTDOWN, self)
	if volc_fx:
		volc_fx.update(delta, logic, data, eye().s, phase != Phase.INTRO and phase != Phase.COUNTDOWN, self)
		hud.controls.choosing = hud.controls.choosing or runner.carting
	if snow_fx:
		snow_fx.update(delta, logic, data, eye().s, phase != Phase.INTRO)
		_ride_banner()
	_countdown_t += delta if phase == Phase.RACING and _rocket_wait > 0.0 else 0.0
	_track_rank(delta)
	if RaceLogic.elim:
		_tick_gates(delta)
	if phase == Phase.RACING and not data.branches.is_empty():
		_junction_hint()
	var near := runner.lap_prog() > TrackData.FINISH_S - 120.0 or phase == Phase.FINISHED
	for f in crowd:
		if f.visible != near:
			f.visible = near
			f.set_process(near)
		if near and (f.emote_t < 0.0 or f.emote_t > 2.3):
			f.anim = Foxy.Anim.IDLE
			f.start_emote()
	# على المنحدر المائي يتحول الغبار إلى رذاذ
	var wet := TrackData.layout == 4 and runner.s > ValleyArt.SLIDE[0] and runner.s < ValleyArt.SLIDE[1]
	if wet != _wet:
		_wet = wet
		var g := Gradient.new()
		g.set_color(0, Color(0.88, 0.98, 1.0, 0.95) if wet else Color(1, 0.95, 0.85, 0.7))
		g.set_color(1, Color(0.7, 0.92, 1.0, 0.0) if wet else Color(1, 0.95, 0.85, 0.0))
		_dust.color_ramp = g
		_dust.initial_velocity_max = 4.6 if wet else 2.2
		_dust.gravity = Vector3(0, -7.0, 0) if wet else Vector3(0, 1.0, 0)


const TUTORIAL_END := 330.0      # من المفترق الأول إلى نهاية جسر الشلالات


## أرقام المرحلة الآن. الفارق في المبارزة يُقدَّر من المسافة الباقية للخصم بسرعته.
func _stage_result() -> Dictionary:
	var gap := 0.0
	if RaceLogic.RACERS == 2:
		var o := logic.runners[1 - logic.player]
		var v := maxf((o.prog() - TrackData.start_s) / maxf(o.time, 1.0), 8.0)
		gap = (runner.prog() - o.prog()) / v / curve.b if o.state != Runner.State.FINISHED else real_t(o.finish_time) - real_t(runner.finish_time if runner.state == Runner.State.FINISHED else runner.time)
	return {"rank": _final_rank if phase == Phase.FINISHED else logic.rank_of(logic.player), "time": real_t(runner.finish_time if phase == Phase.FINISHED else runner.time), "coins": runner.coins_got, "hits": _hits, "margin": gap}


func _stage_hud() -> void:
	var m := _stage_result()
	var n := Adventure.score(stage, m)
	var g: Array = stage.goals
	var tx := ""
	match str(stage.k):
		"coins": tx = "%d/%d" % [m.coins, g[mini(n, 2)]]
		"hits": tx = "%d/%d" % [m.hits, g[mini(n, 2)]]
		"time": tx = "%.1f" % maxf(float(g[n - 1 if n > 0 else 0]) - float(m.time), 0.0)
		"duel", "boss": tx = "%+.1f" % clampf(float(m.margin), -99.0, 99.0)
		"race": tx = Loc.t("ضمن أول %d") % g[mini(n, 2)] if n < 2 else Loc.t("المركز الأول")
		_: return
	hud.set_goal(str(stage.k), tx, n)


func t_best() -> float:
	return real_t(runner.finish_time)


func _show_result() -> void:
	var r := {
		"time": real_t(runner.finish_time),
		"coins": runner.coins_got,
		"coins_total": _total_coins,
		"best": Settings.best_of(Settings.rec_id(track_id, TrackData.LAPS)) if not tutorial else t_best(),
		"new_best": get_meta("new_best", false),
		"stumbles": runner.stumbles,
		"falls": runner.falls,
		"crates": runner.crates_broken,
		"rank": _final_rank,
		"total": RaceLogic.RACERS,
		"rival_hits": runner.rival_hits,
		"times_hit": runner.times_hit,
		"standings": _standings_rows(),
		"cup": cup,
		"emote": foxy.emote_id,
		"prize": get_meta("prize", {}),
		"online": not net.is_empty(),
		"elim": RaceLogic.elim,
		"board": board,
		"stage": stage,
		"stage_got": get_meta("stage", {}),
	}
	r.merge(_perf_summary())
	r["replay"] = replay.ready_to_show()
	Cloud.racing = false
	Cloud.soon()
	hud.show_result(r)
	if _final_rank == 1 and net.is_empty() and stage.get("k", "") in ["", "boss"]:
		get_tree().create_timer(2.6).timeout.connect(func():
			if is_instance_valid(self) and is_inside_tree() and not replay.playing:
				Play.rate_after_win())
	_buzz(25)


func _standings_rows() -> Array:
	var rows := []
	var k := 0
	var names := {}
	var ids := {}
	for i in range(RaceLogic.RACERS):
		if i == logic.player:
			names[i] = Loc.t("أنت (%s)") % _name_of(i)
			ids[i] = player_id
		else:
			names[i] = _name_of(i)
			ids[i] = rival_ids[k]
			k += 1
	# من لم يصل بعد يُحسب زمنه من المسافة الباقية بسرعته المتوسطة، والترتيب يتبع الأزمنة
	var tm := {}
	for i in _final_standings:
		var r := logic.runners[i]
		tm[i] = r.finish_time if r.state == Runner.State.FINISHED else r.time + maxf(TrackData.race_len() - r.prog(), 0.0) / (maxf(r.prog() - TrackData.start_s, 1.0) / maxf(r.time, 1.0))
	var order: Array = _final_standings.duplicate()
	if not RaceLogic.elim:
		order.sort_custom(func(a, b): return tm[a] < tm[b])
	for i in order:
		var tt := Hud._fmt(real_t(tm[i]))
		if RaceLogic.elim and logic.out_at[i] >= 0:
			tt = Loc.t("البوابة %d") % (logic.out_at[i] + 1)
		elif RaceLogic.elim and logic.runners[i].state != Runner.State.FINISHED:
			tt = Loc.t("لم يخرج")
		rows.append({"name": names[i], "player": i == logic.player, "time_text": tt, "character": ids[i], "costume": int(costumes.get(ids[i], 0)), "emote": _foxy_of(i).emote_id})
	return rows


## آخر السباقات في الإعدادات: يقرؤها «تقرير الأداء».
func _log_perf() -> void:
	var p := _perf_summary()
	if _frame_times.size() < 200:
		return
	Settings.perf_log.push_front([track_id, int(round(p.avg_fps)), int(round(p.p95_ms)), "q%d%s r%.2f cap%d n%d" % [Settings.quality, "s" if Settings.slow else "", Settings.profile().scale, Settings.fps_cap, RaceLogic.RACERS]])
	Settings.perf_log[0][3] += " cpu %.1f from %s" % [_cpu_sum[0] / maxf(_cpu_sum[2], 1.0), _q0]      # منطق + تحضير الرسم: يكشف هل المعالج هو العائق أم الرسوم
	Settings.perf_log = Settings.perf_log.slice(0, 8)
	Settings.step_up(p.avg_fps, p.p95_ms)


func _perf_summary() -> Dictionary:
	var avg := 60.0
	var p95 := 16.7
	if _frame_times.size() > 10:
		var sorted := _frame_times.duplicate()
		sorted.sort()
		var total := 0.0
		for f in _frame_times:
			total += f
		avg = float(_frame_times.size()) / total
		p95 = sorted[int(float(sorted.size()) * 0.95)] * 1000.0
	return {"avg_fps": avg, "p95_ms": p95, "quality": Settings.quality_name()}


func _track_perf(delta: float) -> void:
	if phase == Phase.RACING:      # لا نطلب قياس زمن الرسم من المحرك: قراءته قد توقف معالج الرسوم في كل إطار
		_cpu_sum[0] += _logic_ms
		_cpu_sum[2] += 1.0
	if phase == Phase.LOADING or phase == Phase.FINISHED:
		return
	if phase == Phase.RACING:
		_race_t += delta
		_frame_times.append(delta)
		if _frame_times.size() > 6000:
			_frame_times.pop_front()
	_perf_window += delta
	_auto_cooldown -= delta
	if delta < 0.2:      # تجمّد عابر (تحميل صوت أو نافذة) ليس بطء رسم
		_perf_sum += delta
		_perf_n += 1
	else:
		_perf_slow += 1
	if _perf_window >= 1.2 and (_perf_n >= 10 or _perf_slow >= 4):      # يبدأ القياس من المشهد الافتتاحي: يستقر الهاتف قبل الانطلاق
		var fps := float(_perf_n) / _perf_sum if _perf_slow < 4 else 5.0
		_perf_bad = _perf_bad + 1 if fps < (26.0 if Settings.fps_cap == 30 else 53.0) else 0
		if _auto_cooldown <= 0.0 and _perf_bad >= 2:      # بطء مستمر لا لحظة تحميل
			var step := Settings.step_down(fps, phase == Phase.RACING and _race_t > 2.5) if Settings.auto_quality else Settings.step_res(fps)      # ما اختاره اللاعب يبقى: تنزل الدقة وحدها
			if step != "":
				Settings.save_settings()
				if step in ["quality", "slow"]:
					Settings.quality_changed.emit()
				Settings.apply_to_viewport(get_viewport(), sun)
				Engine.max_fps = Settings.fps()
				_auto_cooldown = 1.2
				if step == "hd" and Settings.quality < Settings.Quality.HIGH:
					hud.show_toast(Loc.t("أُوقفت دقة HD لأن الجهاز لا يلحق بها"))
			elif not Settings.auto_quality and Settings.quality > Settings.Quality.LOW and fps < 40.0 and _perf_bad >= 4 and phase == Phase.RACING and not _heavy_told:
				_heavy_told = true      # جودة اختارها اللاعب ولا يلحق بها هاتفه حتى بأدنى دقة: ننصحه مرة واحدة ولا نغيّر اختياره
				hud.show_toast(Loc.t("هاتفك أسرع بكثير على الجودة المنخفضة"))
		_perf_window = 0.0
		_perf_sum = 0.0
		_perf_n = 0
		_perf_slow = 0
	if Settings.show_fps:
		var info := Loc.t("FPS %d   %.1f ms\nمكالمات الرسم %d   مثلثات %dk\nالذاكرة %.0f MB   الجودة %s  دقة %.0f%%") % [
			Engine.get_frames_per_second(), delta * 1000.0,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
			float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0,
			Settings.quality_name(), float(Settings.profile().scale) * 100.0]
		hud.fps_label.text = info


var _perf_slow := 0
static var _heavy_told := false
var _vis_n := 0
var _vis_s := -99.0
var _hud_n := 0


func _update_hud() -> void:
	hud.set_time(real_t(runner.time if phase != Phase.FINISHED else runner.finish_time))
	hud.tick_cache()
	_hud_n -= 1
	if _hud_n > 0:      # الترتيب والأشرطة عشر مرات في الثانية تكفي
		return
	_hud_n = 6
	if _best_f != null:
		hud.set_gap(best_run.gap(real_t(runner.time), runner.prog()) if phase == Phase.RACING and runner.time > 1.5 else INF)
	if phase != Phase.FINISHED:
		hud.set_rank(logic.rank_of(logic.player), RaceLogic.RACERS)
	else:
		hud.set_rank(_final_rank, RaceLogic.RACERS)
	var order := []
	for i in logic.standings():
		order.append({"name": _name_of(i), "id": char_of(i), "player": i == logic.player, "out": logic.runners[i].out})
	hud.set_standings(order)
	if RaceLogic.elim:
		_elim_hud()
	var vals := []
	var cols := []
	for rv in rivals:
		var rr := logic.runners[rv.idx]
		if rr.out:
			continue
		vals.append((rr.prog() - TrackData.from_s()) / (TrackData.race_len() - TrackData.from_s()))
		cols.append(rv.color)
	hud.set_rivals(vals, cols)
	hud.progress_view.value = clampf((runner.prog() - TrackData.from_s()) / (TrackData.race_len() - TrackData.from_s()), 0.0, 1.0)
	hud.progress_view.queue_redraw()
	if not stage.is_empty() and phase == Phase.RACING:
		_stage_hud()


# ------------------------------------------------------------------ مزامنة فوكسي
## للمبتدئين: سهم «اسحب لأعلى أو لأسفل» قبل الحفرة أو الحاجز بلحظة. في أول السباقات ثم في المستوى السهل فقط.
func _guide(delta: float) -> void:
	var on := phase == Phase.RACING and not tutorial and Settings.assist and runner.assist > 0 and (Settings.races_played < 8 or RaceLogic.level == 0)
	var mv := runner.next_move(0.95 * pace) if on else 0
	hud.swipe_hint(mv, cam.unproject_position(foxy.global_position + Vector3.UP * 2.35), delta)


func _sync_foxy(delta: float) -> void:
	if runner.out:
		foxy.visible = false
	else:
		_pose_foxy(foxy, runner)
	_tick_ghosts(delta)
	_tick_best(delta)
	if runner.t_dash > 0.0 and player_id in ["fox", "zain"]:   # أثر خلف قدرات الاندفاع
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost_timer = 0.11
			_spawn_ghost()
	for rv in rivals:
		var rr := logic.runners[rv.idx]
		var f: Foxy = rv.foxy
		var near := absf(rr.s - eye().s) < 75.0 and not rr.out
		f.set_process(near)
		if not near:
			f.visible = false
		if near:
			_pose_foxy(f, rr)
			var d := f.global_position.distance_to(cam.global_position)
			# لا نرسم من يمر قرب الكاميرا مباشرة حتى لا يحجب الرؤية
			# ومن هو خلف اللاعب وقريب من الكاميرا (يملأ الشاشة) يُخفى أيضًا
			f.anim_every = 1 if phase == Phase.INTRO or d < 18.0 else (2 if d < 36.0 and not (Settings.slow and d > 26.0) else 4 if Settings.slow and d > 42.0 else 3) if Settings.quality == Settings.Quality.LOW else (1 if d < 30.0 else 2)
			f.visible = phase == Phase.INTRO or phase == Phase.LOADING or d > (3.5 if rv.idx == chaser else 3.7) and (rv.idx == chaser or not (rr.s < eye().s - 0.8 and d < 5.4))
			rv.label.visible = phase != Phase.INTRO and d > 7.0 and d < (26.0 if Settings.slow else 38.0)


func _pose_foxy(f: Foxy, r: Runner) -> void:
	var fr := data.frame_at(r.s, r.x)
	var origin := data.world(r.s, r.x, r.y) + r.join_off
	# يلتفت نحو الجهة التي يركض إليها بدل أن ينزلق جانبًا ووجهه للأمام
	var turn := 0.0
	if not (r.carting or r.winging or r.boating or r.riding or r.swing >= 0 or r.grind >= 0 or r.state in [Runner.State.FINISHED, Runner.State.WAIT, Runner.State.FALLING]):
		turn = clampf(-atan2(r.side_v(), maxf(r.speed, 7.0)) * 1.05, -0.52, 0.52)
	f.heading = lerp_angle(f.heading, turn, 1.0 - exp(-get_process_delta_time() * 16.0))
	var tw := 0.0
	var ri := logic.runners.find(r)
	if _spin.has(ri):
		_spin[ri] = float(_spin[ri]) - get_process_delta_time()
		tw = TAU * 3.0 * smoothstep(0.0, 1.0, float(_spin[ri]))
		if float(_spin[ri]) <= 0.0:
			_spin.erase(ri)
	f.global_transform = Transform3D(fr.basis * Basis(Vector3.UP, f.heading + tw), origin)
	f.run_speed = r.speed * pace
	f.lean = clampf(r.lat_v / Runner.MAX_LAT, -1.0, 1.0)
	f.vy = r.vy
	f.riding = r.riding and r.state != Runner.State.FALLING and r.state != Runner.State.FINISHED
	f.spin = r.t_trick / Runner.TRICK_TIME if r.t_trick >= 0.0 else 0.0
	f.spin_k = r.trick_k
	f.in_cart = r.carting and r.state != Runner.State.FALLING
	if f.in_cart:
		f.global_position += fr.basis.y * (0.30 + sin(clampf(r.t_hop / Runner.CART_HOP, 0.0, 1.0) * PI) * 0.45)
	f.grinding = r.grind >= 0
	f.in_wing = r.winging
	f.in_boat = r.boating and r.state != Runner.State.FALLING
	f.in_swing = r.swing >= 0
	f.in_mount = r.mounted and r.state != Runner.State.FALLING
	f.height_above = r.y - data.deck_h(r.s, r.x)
	f.set_flash(r.is_invulnerable() and r.t_bubble <= 0.0 and r.state != Runner.State.FALLING and f._hit_t < 0.0)   # لا وميض أثناء الطيران من اللكمة
	match r.state:
		Runner.State.WAIT:
			f.anim = Foxy.Anim.IDLE
		Runner.State.RUN:
			f.anim = Foxy.Anim.DASH if r.t_dash > 0.0 and r.ability != "bombo" else Foxy.Anim.RUN
		Runner.State.AIR:
			f.anim = Foxy.Anim.JUMP
		Runner.State.SLIDE:
			f.anim = Foxy.Anim.SLIDE
		Runner.State.STUMBLE:
			f.anim = Foxy.Anim.SLIDE if r.ducking() else Foxy.Anim.STUMBLE
		Runner.State.FALLING:
			f.anim = Foxy.Anim.JUMP if r.rescue else Foxy.Anim.FALL
		Runner.State.FINISHED:
			# بعد التوقف: حركة الاستعراض الخاصة بالشخصية
			f.anim = Foxy.Anim.CHEER if r.speed > 1.5 else Foxy.Anim.IDLE
			if r.speed <= 1.5 and (f.emote_t < 0.0 or f.emote_t > 2.6):
				f.start_emote()


## أطياف الاندفاع: تُنشأ مرة واحدة عند التحميل وتُعاد (إنشاء نموذج كامل لكل طيف كان يوقف الإطار ~15 مللي ثانية).
const GHOSTS := 7
var _ghosts: Array = []
var _ghost_i := 0


func _build_ghosts() -> void:
	for i in range(GHOSTS):
		var g := foxy.make_ghost(RaceFx.COLORS[player_id])
		add_child(g)
		g.visible = false
		var m: StandardMaterial3D = null
		for c in g.find_children("*", "MeshInstance3D", true, false):
			m = (c as MeshInstance3D).material_override as StandardMaterial3D
		_ghosts.append({"n": g, "m": m, "t": 9.0})


func _spawn_ghost() -> void:
	if _ghosts.is_empty():
		return
	var e: Dictionary = _ghosts[_ghost_i % _ghosts.size()]
	_ghost_i += 1
	foxy.pose_ghost(e.n)
	e.t = 0.0


func _tick_ghosts(delta: float) -> void:
	for e in _ghosts:
		if e.t > 1.0:
			continue
		e.t += delta
		# يظهر بعد لحظة (بعد أن يتقدم اللاعب) حتى لا يغطيه ويلوّنه
		e.n.visible = e.t > 0.09 and e.t < 0.55
		if e.m:
			e.m.albedo_color.a = 0.25 * (1.0 - clampf(e.t / 0.55, 0.0, 1.0))


# ------------------------------------------------------------------ الإقصاء
var _spec := false                # خرجت: أشاهد الباقين
var _spec_i := -1
var _spec_hold := 0.0
var _gates_3d: Array = []         # {n, curtain, mat, prog, lap}
var _warned := -1
var _said_t := 0.0


## من تتبعه الكاميرا.
func eye() -> Runner:
	return logic.runners[_spec_i] if _spec and _spec_i >= 0 else runner


func _setup_elim() -> void:
	logic.eliminated.connect(_on_eliminated)
	logic.said.connect(func(i: int, k: int):
		if k >= 0 and k < SAY.size():
			hud.show_toast("%s: %s" % [_name_of(i), Loc.t(SAY[k])]))
	logic.gate_passed.connect(func(i: int, k: int):
		if i == logic.player and k < logic.gates.size() - 1:
			Snd.sfx("coin", -3.0, 0.8)
			hud.show_trick(Loc.t("نجوت!"), Color("8dffb0")))


const SAY := ["أسرع!", "خلفك!", "هههه!", "أحسنت!"]


## قوس كل بوابة: عمودان وعارضة وستارة ضوء حمراء تخفت حين تمر.
func _build_gates() -> void:
	hud.progress_view.gates = Array(logic.gates).slice(0, -1).map(func(g): return (g - TrackData.from_s()) / (TrackData.race_len() - TrackData.from_s()))
	var post := _gate_mat(Color("ff3a4a"), 1.0)
	for k in range(logic.gates.size() - 1):
		var at := RaceLogic.spot_of(logic.gates[k])
		var n := Node3D.new()
		add_child(n)
		n.global_transform = Transform3D(data.frame_at(at.y, 0.0).basis, data.world(at.y, 0.0, data.deck_h(at.y, 0.0)))
		var w := TrackData.HALF_W + 0.5
		for sd in [-1.0, 1.0]:
			_gate_part(n, Vector3(0.5, 5.4, 0.5), Vector3(sd * w, 2.7, 0), post)
			for q in range(3):
				_gate_part(n, Vector3(0.56, 0.7, 0.56), Vector3(sd * w, 0.9 + q * 1.7, 0), _gate_mat(Color.WHITE, 1.0))
		_gate_part(n, Vector3(w * 2.0 + 0.5, 1.5, 0.4), Vector3(0, 5.6, 0), _gate_mat(Color("5a0a1c"), 1.0))
		_gate_part(n, Vector3(w * 2.0 + 0.8, 0.16, 0.5), Vector3(0, 6.4, 0), post)
		_gate_part(n, Vector3(w * 2.0 + 0.8, 0.16, 0.5), Vector3(0, 4.8, 0), post)
		for back in [false, true]:
			var lb := Label3D.new()
			lb.text = "%s %s" % [Loc.t("إقصاء"), Loc.digits(str(k + 1))]
			lb.font = UiKit.font()
			lb.font_size = 120
			lb.pixel_size = 0.0092
			lb.outline_size = 26
			lb.outline_modulate = Color("2a0010")
			lb.modulate = Color("ffe45a")
			lb.position = Vector3(0, 5.6, -0.24 if back else 0.24)
			lb.rotation.y = PI if back else 0.0
			lb.double_sided = false
			n.add_child(lb)
		var m := _gate_mat(Color(1.0, 0.12, 0.2, 0.30), 0.3)
		var cur := _gate_part(n, Vector3(w * 2.0, 4.6, 0.02), Vector3(0, 2.4, 0), m)
		_gates_3d.append({"n": n, "cur": cur, "m": m, "prog": logic.gates[k], "k": k})


static func _gate_mat(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c, a)
	if a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _gate_part(n: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	b.mesh = bm
	b.material_override = m
	b.position = pos
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(b)
	return b


func _tick_gates(delta: float) -> void:
	_said_t = maxf(_said_t - delta, 0.0)
	var p := eye().prog()
	for g in _gates_3d:
		var ds: float = float(g.prog) - p
		g.n.visible = ds > -25.0 and ds < 150.0
		if g.n.visible:
			var shut: bool = logic.gate > int(g.k)
			g.m.albedo_color.a = move_toward(g.m.albedo_color.a, 0.62 if shut else 0.16 + 0.10 * sin(Time.get_ticks_msec() * 0.008), delta * 3.0)


func _elim_hud() -> void:
	var left := logic.alive()
	if phase == Phase.COUNTDOWN or logic.gate >= logic.gates.size():
		hud.set_gate(-1.0, left.size(), false)
		return
	var e := eye()
	var nx: int = logic._nx[logic.runners.find(e)]
	var d := logic.gates[mini(nx, logic.gates.size() - 1)] - e.prog()
	var last: bool = not _spec and phase == Phase.RACING and left.size() > 1 and logic.rank_of(logic.player) == left.size()
	var danger := last and nx == logic.gate and d < 85.0 * pace and d > 0.0
	hud.set_gate(maxf(d, 0.0), left.size(), danger)
	if danger and _warned != nx:
		_warned = nx
		Snd.sfx("count", -1.0, 1.4)
		_buzz(60)


func _on_eliminated(i: int, k: int) -> void:
	var f := _foxy_of(i)
	fx.impact(f, Vector3(0, 1.0, 0), true, true)
	_spark(f.global_position + Vector3.UP)
	f.visible = false
	Snd.sfx("fall" if i == logic.player else "stomp", -4.0 if i == logic.player else -9.0)
	if i == logic.player:
		_out_me()
	else:
		for rv in rivals:
			if rv.idx == i:
				rv.label.visible = false
		if phase == Phase.RACING or _spec:
			hud.show_banner(Loc.t("خرج %s") % _name_of(i), Color("ffb0a0"))
	if _spec and i == _spec_i:
		_pick_spec()
	if logic.gate >= logic.gates.size() and _spec and i != logic.player:      # انتهى: لحظة للفائز قبل النتائج
		_finish_t = 1.0
		_pick_spec()
		if _spec_i >= 0:
			hud.show_banner(Loc.t("فاز %s!") % _name_of(_spec_i), Color("ffe45a"))
			Snd.sfx("cheer", -7.0)


## خرجت: سباق فردي تظهر نتيجته بعد لحظات، ومع الأصدقاء تشاهد حتى النهاية.
func _out_me() -> void:
	phase = Phase.FINISHED
	_spec = true
	_finish_t = 0.0
	_final_standings = logic.standings()
	_final_rank = _final_standings.find(logic.player) + 1
	hud.show_banner(Loc.t("خرجت من السباق!"), Color("ff7a6a"))
	Haptics.play("heavy")
	_voice(logic.player, "fall", -2.0)
	hud.controls.enabled = false
	runner.input.steer = 0.0
	hud.controls.reset_fingers()
	hud.controls.visible = false
	hud.hide_route()
	hud.swipe_hint(0, Vector2.ZERO, 1.0)
	hud.set_chaser("", 0, 0.0, 0.0, 1.0)
	_spec_hold = 1.1
	if net.is_empty():
		_settle()
	else:
		hud.show_spectate(SAY.map(func(t): return Loc.t(t)), func(k: int):
			if _said_t <= 0.0 and Net.on():
				_said_t = 2.0
				Snd.sfx("click", -4.0)
				Net.send_ev(logic.player, ["say", k])
				hud.show_toast("%s: %s" % [Loc.t("أنت"), Loc.t(SAY[k])]))


## نتبع صديقًا ما زال يركض، وإلا المتصدر.
func _pick_spec() -> void:
	var left := logic.standings().filter(func(i): return not logic.runners[i].out)
	_spec_i = left[0] if not left.is_empty() else -1
	for i in left:
		if i < logic.human.size() and logic.human[i]:
			_spec_i = i
			break
	rig.snap()


func _spec_camera(delta: float) -> void:
	_spec_hold -= delta
	if _spec_hold > 0.0:
		return
	if _spec_i < 0:
		_pick_spec()
		if _spec_i < 0:
			return
	var r := eye()
	cam.global_transform = rig.update(r, delta, 0.6 if r.t_boost > 0.0 else 0.0, 0.0, 0.0)
	cam.fov = rig.fov
	sun.global_position = data.world(r.s, r.x, r.y) + Vector3(0, 30, 0)
	_speed_show(0.0)


# ------------------------------------------------------------------ الكاميرا
var rig := RaceCam.new()


func _reset_camera() -> void:
	rig.d = data
	rig.snap()
	_place_camera(0.0)


## من خلف اللاعب وعلى وشك لكمه (رقم المتسابق أو -1). يبقى لحظة بعد زوال الخطر كي لا تهتز الكاميرا ذهابًا وإيابًا.
var chaser := -1
var _chase_hold := 0.0


func _find_chaser(delta: float) -> void:
	var best := 1e9
	var who := -1
	if phase == Phase.RACING and runner.time > runner.peace and runner.state != Runner.State.FALLING:
		for i in range(logic.runners.size()):
			var v: Runner = logic.runners[i]
			if i == logic.player or v.state in [Runner.State.FALLING, Runner.State.FINISHED]:
				continue
			var ds := runner.s - v.s
			var keep := i == chaser
			if ds > 0.5 and ds < (7.0 if keep else 6.0) and absf(v.x - runner.x) < (2.6 if keep else 1.9) and absf(v.y - runner.y) < 1.6:
				var w := ds - (0.8 if keep else 0.0)
				if w < best:
					best = w
					who = i
	if who >= 0:
		chaser = who
		_chase_hold = 0.5
	else:
		_chase_hold -= delta
		if _chase_hold <= 0.0:
			chaser = -1
	rig.chase = 1.0 if chaser >= 0 else 0.0
	if chaser < 0:
		rig.dodge = 0.0
	elif absf(logic.runners[chaser].x - runner.x) < 0.9:      # الجهة تُختار مرة وتبقى: نحو وسط الطريق
		if rig.dodge == 0.0:
			rig.dodge = 1.15 if runner.x < 0.0 else -1.15
	var lv := 0.0
	if who >= 0:
		lv = clampf(1.0 - (runner.s - logic.runners[who].s - Runner.PUNCH_RANGE) / 2.4, 0.25, 1.0)
		if logic.runners[who].punching():
			lv = 2.0      # قبضته في الطريق
	hud.set_chaser(char_of(chaser) if chaser >= 0 else "", int(hud.costumes.get(char_of(chaser), 0)) if chaser >= 0 else 0, lv, signf(logic.runners[chaser].x - runner.x) if chaser >= 0 and absf(logic.runners[chaser].x - runner.x) > 0.7 else 0.0, delta)


func _place_camera(delta: float) -> void:
	_find_chaser(delta)
	var boost_k := 1.0 if runner.t_dash > 0.0 else (0.6 if runner.t_boost > 0.0 else 0.0)
	if _shake > 0.0:
		rig.shake(_shake)
		_shake = 0.0
	cam.global_transform = rig.update(runner, delta, boost_k, -minf(_finish_t * 2.2, 3.0) if phase == Phase.FINISHED else 0.0, -7.0 if _slow_t > 0.0 else 0.0)
	cam.fov = rig.fov
	_cam_pos = rig.pos
	_cam_look = rig.look


## بعد خط النهاية تلتف الكاميرا إلى أمام اللاعب وهو يحتفل.
func _finish_camera(delta: float) -> void:
	var p := foxy.global_position
	var k := smoothstep(0.0, 1.0, clampf((_finish_t - 0.45) / 1.7, 0.0, 1.0))
	var fw := data.forward(runner.s)
	var side := 1.0 if runner.x < 0.0 else -1.0
	var back := atan2(-fw.x, -fw.z)
	var an := back + side * (PI * 0.86) * k + side * maxf(_finish_t - 2.1, 0.0) * 0.10
	var r := lerpf(4.9, 3.7, k)
	var want := p + Vector3(sin(an) * r, lerpf(2.3, 1.25, k) + sin(k * PI) * 0.5, cos(an) * r)
	_cam_pos = _cam_pos.lerp(want, 1.0 - exp(-delta * 9.0))
	_cam_look = _cam_look.lerp(p + Vector3.UP * 1.15, 1.0 - exp(-delta * 9.0))
	cam.global_position = _cam_pos
	cam.look_at(_cam_look, Vector3.UP)
	cam.fov = lerpf(cam.fov, 50.0, 1.0 - exp(-delta * 3.0))
	sun.global_position = p + Vector3(0, 30, 0)
	_speed_i = lerpf(_speed_i, 0.0, 1.0 - exp(-delta * 5.0))
	_speed_show(_speed_i)


## أوتاد رفيعة عند الحواف فقط (وحدة القياس ارتفاع الشاشة).
static func _speed_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := 238
	for i in range(n):
		var h := rng.randf()
		if h < 0.62:
			continue
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var q := []
		for v in [[a0, 0.30], [a0, 1.35], [a1, 1.35], [a1, 0.30]]:
			q.append([Vector3(cos(v[0]) * v[1], sin(v[0]) * v[1], 0), Vector2(v[1], h)])
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[k][1])
			st.add_vertex(q[k][0])
	return st.commit()


func _speed_show(k: float) -> void:
	if _speed_mat == null:
		return
	_speed_rect.visible = k > 0.02 and Settings.quality != Settings.Quality.LOW
	if _speed_rect.visible:
		var vs := get_viewport().get_visible_rect().size
		_speed_rect.position = vs * 0.5
		_speed_rect.scale = Vector2.ONE * vs.y
		_speed_mat.set_shader_parameter("intensity", k)


func _update_camera(delta: float) -> void:
	if _spec:
		_spec_camera(delta)
		return
	if phase == Phase.FINISHED and _finish_t > 0.45:
		_finish_camera(delta)
		return
	_place_camera(delta)
	# الشمس تتبع اللاعب كي تبقى الظلال حادة
	sun.global_position = foxy.global_position + Vector3(0, 30, 0)
	# خطوط السرعة: خفيفة دائمًا وأقوى مع التيربو
	var boost_k := 1.0 if runner.t_dash > 0.0 else (0.6 if runner.t_boost > 0.0 else 0.0)
	_speed_i = lerpf(_speed_i, clampf((runner.speed - 14.0) / 18.0, 0.0, 0.25) + boost_k * 0.45, 1.0 - exp(-delta * 5.0))
	_speed_show(_speed_i)


func _tick_trail(t: TrailFx, f: Foxy, r: Runner, delta: float) -> void:
	var ground := (r.state == Runner.State.RUN or r.state == Runner.State.SLIDE) and not (r.carting or r.winging or r.boating or r.hopping or r.swing >= 0)
	var on := phase == Phase.RACING and ground and r.speed > 4.0 and f.visible
	t.tick(delta, f.global_position, f.global_basis.x.normalized(), on, r.t_dash > 0.0 or r.t_boost > 0.0)


func _place_blob(b: MeshInstance3D, r: Runner, show: bool) -> void:
	var over := show and r.state != Runner.State.FALLING and data.solid_at(r.s, r.x)
	b.visible = over
	if not over:
		return
	if r.winging:
		b.visible = false
		return
	var fr := data.frame_at(r.s, r.x)
	b.global_transform = Transform3D(fr.basis * Basis.from_scale(Vector3.ONE * (1.0 / (1.0 + maxf(r.y - data.deck_h(r.s, r.x), 0.0) * 0.35))), data.world(r.s, r.x, 0.04 + data.deck_h(r.s, r.x)))


func _update_fx(delta: float) -> void:
	fx.update(delta, logic, data, cam)
	_update_pro_fx(delta)
	if item_fx:
		item_fx.update(delta, logic, data, eye().s)
		hud.controls.item = runner.item
		hud.controls.item_roll = runner.t_roll
		_warn_bees()
	ab_fx.showcase = intro.focus if intro != null else -1
	ab_fx.update(delta, logic, data, eye().s)
	var no_real_shadows := not bool(Settings.profile().shadows)
	_place_blob(_blob, runner, no_real_shadows and not runner.out)
	for i in range(rivals.size()):
		var rv: Dictionary = rivals[i]
		_place_blob(_rival_blobs[i], logic.runners[rv.idx], no_real_shadows and rv.foxy.visible)
	if trail_fx:
		_tick_trail(trail_fx, foxy, runner, delta)
	for rt in rival_trails:
		var rtv: Dictionary = rivals[rt[1]]
		_tick_trail(rt[0], rtv.foxy, logic.runners[rtv.idx], delta)
	_dust.global_position = foxy.global_position + Vector3(0, 0.1, 0)
	_dust.emitting = phase != Phase.INTRO and not runner.out and (runner.state == Runner.State.RUN and not runner.riding) or runner.state == Runner.State.SLIDE
	_dust.speed_scale = 1.6 if runner.state == Runner.State.SLIDE else 1.0
	for d in _debris:
		if d.t <= 0.0:
			continue
		d.t -= delta
		var n: MeshInstance3D = d.node
		d.v.y -= 14.0 * delta
		n.global_position += d.v * delta
		n.rotation += d.w * delta
		n.scale = Vector3.ONE * clampf(d.t * 1.5, 0.0, 1.0)
		if d.t <= 0.0:
			n.visible = false


# ------------------------------------------------------------------ إيقاف مؤقت
var _ctl_was := false


func _on_pause() -> void:
	if phase == Phase.LOADING or phase == Phase.FINISHED or paused:
		return
	paused = true
	if net.is_empty():      # مع الأصدقاء لا يتوقف السباق
		get_tree().paused = true
	Snd.duck(true)
	_ctl_was = hud.controls.enabled      # لمس لوحة الإيقاف لا يوجّه المتسابق
	hud.controls.enabled = false
	hud.controls.reset_fingers()
	hud.show_pause(not net.is_empty())


func _on_resume() -> void:
	paused = false
	hud.controls.enabled = _ctl_was or phase == Phase.RACING
	hud.controls.reset_fingers()
	get_tree().paused = false
	Snd.duck(false)
	hud.hide_overlay()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		Missions.flush()
		if phase == Phase.RACING and not paused:
			_on_pause()


func _exit_tree() -> void:
	if _droid != null:
		_droid.frameWork(0)
	Missions.flush()
	Engine.time_scale = 1.0
	get_tree().paused = false


# ------------------------------------------------------------------ مع الأصدقاء
## أزرار النتائج: مع الأصدقاء كلها تعود إلى الغرفة.
func _again(normal: Signal) -> void:
	if net.is_empty():
		normal.emit()
	else:
		room_requested.emit()


func _net_connect() -> void:
	Net.go.connect(func(at: float): _go_at = at)
	Net.race_ev.connect(func(i: int, ev: Array):
		if logic and phase != Phase.LOADING:
			logic.net_event(i, ev))
	Net.race_state.connect(func(i: int, st: PackedFloat32Array):
		if logic and phase != Phase.LOADING:
			logic.net_state(i, st))
	Net.racer_left.connect(_on_racer_left)
	Net.host_lost.connect(_on_host_lost)
	Net.bots_free.connect(func():
		for i in range(net.slots.size()):
			if int(net.slots[i].peer) == 1 and net.slots[i].bot:
				logic.take_over(i))


## زمن هذه الخطوة: يتبع ساعة المضيف بتصحيح لا يُلاحظ، وبعد توقف طويل (مكالمة مثلًا) يقفز الزمن ولا يقفز المتسابق.
func _net_delta(delta: float) -> float:
	var lag := (Net.clock() - _go_at) - curve.real(logic.t_sim) - delta
	if lag > 0.7:
		var skip := (lag - 0.05) * pace
		logic.t_sim += skip
		for i in range(RaceLogic.RACERS):
			if logic.runners[i].state != Runner.State.FINISHED:
				logic.runners[i].time += skip
		lag = 0.05
	return clampf(delta + clampf(lag * 0.15, -0.3 * delta, 0.6 * delta), 0.0, 0.12)


func _net_send(delta: float) -> void:
	_send_t -= delta / pace
	if _send_t > 0.0 or not Net.on():
		return
	_send_t = maxf(_send_t + Net.send_rate(), 0.0)
	for e in logic.pack_states():
		Net.send_state(e[0], e[1])


func _on_racer_left(slot: int, who: String) -> void:
	if logic == null or not is_inside_tree():
		return
	if logic.online():
		logic.now_bot(slot)
		if Net.hosting:
			logic.take_over(slot)
	if phase != Phase.LOADING and phase != Phase.INTRO:
		hud.show_toast(Loc.t("%s غادر، والحاسوب يكمل مكانه") % who)


## غادر المضيف: يكمل كل هاتف سباقه وحده ضد الحاسوب.
func _on_host_lost() -> void:
	if logic == null:
		return
	if _go_at < 0.0:
		_go_at = Net.clock() + Net.LEAD
	for i in range(RaceLogic.RACERS):
		logic.take_over(i)
	logic.judge = true
	hud.show_toast(Loc.t("انقطع الاتصال بالغرفة، تكمل السباق ضد الحاسوب"))
