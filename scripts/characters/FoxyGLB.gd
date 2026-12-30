class_name FoxyGLB
extends Foxy
## كل الأبطال: هيكل واحد مشترك وحركاته (rig.glb) + مجسم الشخصية وزيّها من CharMeshes. تُولَّد بـ tools/blender/chars.
## نفس واجهة Foxy (anim, run_speed, lean, vy, notify_*, set_hue, make_ghost...) فيُستبدل بلا تغيير في منطق السباق.
## الحركة: AnimationTree (آلة حالات + BlendSpace1D للانعطاف + TimeScale للخطوة + OneShot للكمة).

static var GLB_PATH := CharMeshes.RIG
const LOOPED := ["idle", "run", "dash", "turn_l", "turn_r", "jump", "fall", "slide", "stumble", "pit_fall", "victory"]
const GSTATES := ["idle", "run", "dash", "jump", "fall", "land", "slide", "stumble", "pit_fall", "victory"]
const GXFADE := {"idle": 0.18, "run": 0.14, "dash": 0.08, "jump": 0.07, "fall": 0.12, "land": 0.05,
	"slide": 0.08, "stumble": 0.05, "pit_fall": 0.08, "victory": 0.15}

## تخصيص لنموذج بهيكل/أسماء مختلفة (اختياري): ملف JSON بجانب GLB (انظر docs/NEW_FOXY_MODEL_SPEC.md).
## {"clips": {"run": "Run_Cycle", ...}, "punch_right": ["UpperArm_R", "LowerArm_R"], "punch_left": [...]}
const MAP_PATH := "res://assets/characters/foxy_map.json"
## true = يُبقي خامات النموذج (PBR/خرائط) كما في GLB بدل شيدر الكرتون واللون بالرؤوس.
static var keep_model_materials := false
static var clip_map := {}
static var punch_right := ["arm.R", "forearm.R"]
static var punch_left := ["arm.L", "forearm.L"]

## ملف نموذج هذه الشخصية (فارغ = فوكسي). كل الشخصيات تشترك في الهيكل نفسه والحركات نفسها.
var glb_path := ""
## نسب الصور المرسومة: رأس كبير وقبضتان وحذاء أكبر من الطبيعي (تُطبَّق على العظام، والحركات لا تحوي مقياسًا)
static var CHIBI := {"head": Vector3(1.22, 1.22, 1.22), "forearm.L": Vector3(1.16, 1.10, 1.16), "forearm.R": Vector3(1.16, 1.10, 1.16), "shin.L": Vector3(1.18, 1.0, 1.18), "shin.R": Vector3(1.18, 1.0, 1.18)}
var _base_sc := {}
const HERO_SCALE := 1.0      # أبطال برأس كبير وجسم قصير: يُكبَّرون ليظهروا بوضوح من كاميرا الخلف
var model: Node3D
var skeleton: Skeleton3D
var gplayer: AnimationPlayer
var gtree: AnimationTree
var _gplayback: AnimationNodeStateMachinePlayback
var _gstate := ""
var face: CharFace


static func load_map() -> void:
	if not FileAccess.file_exists(MAP_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
	if data is Dictionary:
		clip_map = data.get("clips", {})
		punch_right = data.get("punch_right", punch_right)
		punch_left = data.get("punch_left", punch_left)
		keep_model_materials = bool(data.get("keep_model_materials", keep_model_materials))


## اسم المقطع الفعلي في الملف لاسم منطقي.
static func cn(logical: String) -> String:
	return String(clip_map.get(logical, logical))


static func available() -> bool:
	return ResourceLoader.exists(GLB_PATH)


func build(outline := true) -> void:
	if body != null:
		return
	load_map()
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	var mm := CharMeshes.mesh(char_id, costume)
	if glb_path == "":
		glb_path = GLB_PATH
	if mm != null:
		glb_path = CharMeshes.RIG
	var ps: PackedScene = load(glb_path)
	model = ps.instantiate()
	body.add_child(model)
	for c in model.find_children("*", "", true, false):
		if c is Skeleton3D:
			skeleton = c
		elif c is AnimationPlayer:
			gplayer = c
		elif c is MeshInstance3D:
			var mi: MeshInstance3D = c
			if mm != null:      # هيكل مشترك: المثلث الوهمي يُستبدل بمجسم الشخصية وزيّها
				mi.mesh = mm
				mi.material_override = CharMeshes.material(char_id, costume, outline)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				mi.extra_cull_margin = 1.0
				_meshes.append(mi)
				continue
			var nm := String(mi.name)
			if keep_model_materials:
				pass
			elif nm.begins_with("Glossy"):
				mi.material_override = Toon.character(true, outline, 0.006)
			elif nm.begins_with("Scarf"):
				mi.material_override = Toon.double_sided(false)
			else:
				mi.material_override = Toon.character(false, outline, 0.009)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.extra_cull_margin = 1.0
			_meshes.append(mi)
	scale = Vector3.ONE * SCALE_FACTOR * (HERO_SCALE if mm != null else 1.0)
	for logical in LOOPED + ["land", "punch", "punch_l"]:
		var an_name := cn(logical)
		if gplayer.has_animation(an_name):
			gplayer.get_animation(an_name).loop_mode = Animation.LOOP_LINEAR if logical in LOOPED else Animation.LOOP_NONE
	if mm != null:
		for bn in CHIBI:
			var bi := skeleton.find_bone(bn)
			if bi >= 0:
				_base_sc[bi] = CHIBI[bn]
				skeleton.set_bone_pose_scale(bi, CHIBI[bn])
		face = CharFace.make(skeleton, char_id)
		_find_cloth(mm)
	_setup_gtree()


func _setup_gtree() -> void:
	var sm := AnimationNodeStateMachine.new()
	var i := 0
	for st in GSTATES:
		var node: AnimationRootNode
		if st == "run":
			var bt := AnimationNodeBlendTree.new()
			var bs := AnimationNodeBlendSpace1D.new()
			bs.min_space = -1.0
			bs.max_space = 1.0
			for pair in [["turn_l", -1.0], ["run", 0.0], ["turn_r", 1.0]]:
				var an := AnimationNodeAnimation.new()
				an.animation = cn(pair[0])
				bs.add_blend_point(an, pair[1])
			var ts := AnimationNodeTimeScale.new()
			bt.add_node("turn", bs, Vector2(-300, 0))
			bt.add_node("ts", ts, Vector2(-150, 0))
			bt.connect_node("ts", 0, "turn")
			bt.connect_node("output", 0, "ts")
			node = bt
		elif st == "dash":
			var bt2 := AnimationNodeBlendTree.new()
			var an2 := AnimationNodeAnimation.new()
			an2.animation = cn("dash")
			var ts2 := AnimationNodeTimeScale.new()
			bt2.add_node("clip", an2, Vector2(-300, 0))
			bt2.add_node("ts", ts2, Vector2(-150, 0))
			bt2.connect_node("ts", 0, "clip")
			bt2.connect_node("output", 0, "ts")
			node = bt2
		else:
			var an3 := AnimationNodeAnimation.new()
			an3.animation = cn(st)
			node = an3
		sm.add_node(st, node, Vector2(150.0 * (i % 5), 120.0 * (i / 5)))
		i += 1
	for a in GSTATES:
		for b in GSTATES:
			if a != b:
				var tr := AnimationNodeStateMachineTransition.new()
				tr.xfade_time = GXFADE[b]
				tr.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
				sm.add_transition(a, b, tr)
	# جذر: آلة الحالات + لكمة (OneShot مفلترة على الذراع اليمنى)
	var root := AnimationNodeBlendTree.new()
	var punch := AnimationNodeAnimation.new()
	punch.animation = cn("punch")
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.04
	shot.fadeout_time = 0.1
	shot.filter_enabled = true
	var arm_tracks := 0
	var anim_ref := gplayer.get_animation(cn("punch"))
	for t in range(anim_ref.get_track_count()):
		var p: String = String(anim_ref.track_get_path(t))
		if _path_has_any(p, punch_right):
			shot.set_filter_path(anim_ref.track_get_path(t), true)
			arm_tracks += 1
	var punch_l := AnimationNodeAnimation.new()
	punch_l.animation = cn("punch_l")
	var shot_l := AnimationNodeOneShot.new()
	shot_l.fadein_time = 0.04
	shot_l.fadeout_time = 0.1
	shot_l.filter_enabled = true
	var anim_l := gplayer.get_animation(cn("punch_l"))
	for t2 in range(anim_l.get_track_count()):
		var p2: String = String(anim_l.track_get_path(t2))
		if _path_has_any(p2, punch_left):
			shot_l.set_filter_path(anim_l.track_get_path(t2), true)
	root.add_node("sm", sm, Vector2(-500, 0))
	root.add_node("punch", punch, Vector2(-500, 200))
	root.add_node("punch_l", punch_l, Vector2(-500, 400))
	root.add_node("shot", shot, Vector2(-250, 0))
	root.add_node("shot_l", shot_l, Vector2(0, 0))
	root.connect_node("shot", 0, "sm")
	root.connect_node("shot", 1, "punch")
	root.connect_node("shot_l", 0, "shot")
	root.connect_node("shot_l", 1, "punch_l")
	root.connect_node("output", 0, "shot_l")
	gtree = AnimationTree.new()
	gtree.name = "RigTree"
	add_child(gtree)
	gtree.anim_player = gtree.get_path_to(gplayer)
	gtree.tree_root = root
	gtree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	gtree.active = true


static func _path_has_any(path: String, names: Array) -> bool:
	for n in names:
		if path.ends_with(":" + String(n)) or path.contains(":" + String(n) + ":"):
			return true
	return false


func _gstate_for_anim() -> String:
	if _land_t > 0.0 and (anim == Anim.RUN or anim == Anim.DASH or anim == Anim.IDLE):
		return "land"
	match anim:
		Anim.RUN: return "run"
		Anim.DASH: return "dash"
		Anim.JUMP: return "jump" if vy > 0.0 else "fall"
		Anim.SLIDE: return "slide"
		Anim.STUMBLE: return "stumble"
		Anim.FALL: return "pit_fall"
		Anim.CHEER: return "victory"
	return "idle"


const RUN_SLOW := 2.0          # مقاطع الجري مكتوبة بنصف السرعة (make_clips2.SLOW)
const DASH_REF := 19.0
const PUNCH_LEN := 0.50
var _p_side := 1.0
var _p_yaw := 0.0
var _p_dir := Vector3(0, 0, -1)
var _p_big := false
var _p_arms := {}              # +1/-1 -> [عظمة العضد، عظمة الساعد]
var _p_dirty := false
var _stars: Node3D


## اللكمة تُحسب لحظيًا: الذراع تمتد نحو الهدف نفسه (target = فرق جانبي/أمامي بالمتر)، لا مقطع ثابت.
var _wind := 0.0
var _block_t := -1.0
var _hop_on := false


func start_wind(t: float) -> void:
	start_punch(1.0)
	_wind = t


func start_block() -> void:
	_block_t = 0.0
	punch_t = -1.0


func start_hop() -> void:
	_hop_on = true
	_squash = -0.5


func start_punch(side := 1.0, target := Vector2.ZERO, big := false, kick := false) -> void:
	punch_t = 0.05 if _wind > 0.0 or punch_t > 0.04 else 0.0      # كان يرفع قبضته: يكمل منها
	_wind = 0.0
	_p_side = 1.0 if side >= 0.0 else -1.0
	_p_big = big
	_p_kick = kick
	var t := target if target != Vector2.ZERO else Vector2(_p_side * 0.55, 1.0)
	_p_yaw = clampf(atan2(t.x, maxf(t.y, 0.05)), -1.25, 1.25)
	var d := Vector3(t.x, 0.0, -maxf(t.y, 0.0)).normalized()
	# الكاميرا خلف المتسابق: ميل أدنى للخارج كي لا يختفي الذراع خلف الجسم
	if absf(d.x) < 0.5:
		d = Vector3(_p_side * 0.5, 0.0, -0.87)
	_p_dir = (d + Vector3(0, 0.12, 0)).normalized()
	if _p_arms.is_empty() and skeleton != null:
		for pair in [punch_right, punch_left]:
			var a := skeleton.find_bone(pair[0])
			var f := skeleton.find_bone(pair[1])
			if a >= 0 and f >= 0:
				var p := global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_rest(a).origin)
				_p_arms[1.0 if p.x >= 0.0 else -1.0] = [a, f]


## يوجّه عظمة نحو اتجاه (بمحاور المتسابق) بوزن w.
func _aim_bone(bone: int, dir: Vector3, w: float, sc: float, frame: Node3D = null) -> void:
	var fb := (frame if frame != null else self as Node3D).global_transform.basis.orthonormalized()
	var to_skel := (skeleton.global_transform.basis.orthonormalized().inverse() * fb)
	var want := (to_skel * dir).normalized()
	var gp := skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	var cur := gp.y.normalized()
	var axis := cur.cross(want)
	var ang := cur.angle_to(want)
	if axis.length() > 0.0001:
		gp = Basis(axis.normalized(), ang * w) * gp
	var par := skeleton.get_bone_parent(bone)
	var pb := skeleton.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis()
	skeleton.set_bone_pose_rotation(bone, (pb.inverse() * gp).get_rotation_quaternion())
	skeleton.set_bone_pose_scale(bone, _base_sc.get(bone, Vector3.ONE) * sc)


## 0..1: كم اكتملت الضربة (مدّ الذراع). السحب للخلف 0–0.10 ث، الضرب حتى 0.18، ثبات حتى 0.36.
func _strike_k() -> float:
	return smoothstep(0.10, 0.18, punch_t) * (1.0 - smoothstep(0.38, PUNCH_LEN, punch_t))


## الركلة في الهواء: ساق ممدودة نحو الهدف نفسه والأخرى مطوية، والجسم يميل إلى الخلف.
var _p_kick := false


func _apply_kick() -> void:
	if not _p_kick or skeleton == null:
		return
	_find_limbs()
	if punch_t < 0.0:
		_p_kick = false
		for k in ["lr", "ll"]:
			for b in _limbs[k]:
				skeleton.set_bone_pose_scale(b, _base_sc.get(b, Vector3.ONE))
		return
	var w := smoothstep(0.0, 0.07, punch_t) * (1.0 - smoothstep(0.38, PUNCH_LEN, punch_t))
	var k := _strike_k()
	var sd := _p_side
	var go: Array = _limbs["lr" if sd > 0.0 else "ll"]
	var tu: Array = _limbs["ll" if sd > 0.0 else "lr"]
	var d := Vector3(_p_dir.x, 0.10, _p_dir.z).normalized()
	var chamber := Vector3(sd * 0.35, -0.10, -1.0).normalized()
	_aim_bone(go[0], chamber.slerp(d, k), w, lerpf(1.0, 1.25, k))
	_aim_bone(go[1], Vector3(sd * 0.1, -1.0, 0.5).normalized().slerp(d, k), w, lerpf(1.0, 1.5, k))
	_aim_bone(tu[0], Vector3(-sd * 0.25, -0.55, -0.70).normalized(), w, 1.0)
	_aim_bone(tu[1], Vector3(-sd * 0.05, -0.70, 0.75).normalized(), w, 1.0)
	_aim_bone(_limbs["r"][0], Vector3(0.95, 0.30, 0.40).normalized(), w, 1.0)
	_aim_bone(_limbs["r"][1], Vector3(0.60, 0.80, -0.20).normalized(), w, 1.0)
	_aim_bone(_limbs["l"][0], Vector3(-0.95, 0.30, 0.40).normalized(), w, 1.0)
	_aim_bone(_limbs["l"][1], Vector3(-0.60, 0.80, -0.20).normalized(), w, 1.0)


func _apply_punch() -> void:
	if _p_kick or not _p_arms.has(_p_side):
		return
	var arms: Array = _p_arms[_p_side]
	if punch_t < 0.0:
		if _p_dirty:
			_p_dirty = false
			for b in arms:
				skeleton.set_bone_pose_scale(b, _base_sc.get(b, Vector3.ONE))
		return
	_p_dirty = true
	var w := smoothstep(0.0, 0.06, punch_t) * (1.0 - smoothstep(0.40, PUNCH_LEN, punch_t))
	var k := smoothstep(0.10, 0.18, punch_t)
	var up_wind := Vector3(_p_side * 0.85, 0.15, 0.6).normalized()
	var fo_wind := Vector3(_p_side * 0.55, 0.85, -0.1).normalized()
	var fist := (2.5 if _p_big else 1.9)
	_aim_bone(arms[0], up_wind.slerp(_p_dir, k), w, lerpf(1.0, 1.18, _strike_k()))
	_aim_bone(arms[1], fo_wind.slerp(_p_dir, k), w, lerpf(1.0, fist, _strike_k()) * lerpf(1.0, 1.2, w * (1.0 - k)))


var _limbs := {}               # r,l,lr,ll -> [عظمة عليا، عظمة سفلى]
var _em_w := 0.0


## حركة الاستعراض (CharMoves) فوق وقفة عادية، بدخول وخروج ناعمين.
func _apply_emote(delta: float) -> void:
	_em_w = move_toward(_em_w, 1.0 if emote_t >= 0.0 else 0.0, delta * 7.0)
	if _em_w <= 0.0 or skeleton == null:
		return
	if emote_t >= 0.0:
		emote_t += delta
		_em_last = emote_t
	_find_limbs()
	var p := CharMoves.shared(emote_id, _em_last) if emote_id > 0 else CharMoves.pose(char_id, _em_last)
	var w := smoothstep(0.0, 1.0, _em_w)
	var b := Basis(Vector3.UP, float(p.yaw)) * Basis(Vector3.RIGHT, float(p.pitch) + float(p.flip)) * Basis(Vector3.BACK, float(p.roll))
	var c := Vector3(0, 1.05, 0) if float(p.flip) != 0.0 else Vector3.ZERO
	var bw := Basis.IDENTITY.slerp(b.orthonormalized(), w) if w < 1.0 else b
	body.basis = bw * Basis.from_scale(body.scale)
	body.position = ((p.pos as Vector3) + c - b * c) * w
	for k in ["r", "l", "lr", "ll"]:
		if p.has(k):
			_aim_bone(_limbs[k][0], p[k][0], w, lerpf(1.0, float(p.get("arm", 1.0)), w) if k.length() == 1 else 1.0, body)
			_aim_bone(_limbs[k][1], p[k][1], w, 1.0, body)


var _em_last := 0.0
var _ride_w := 0.0
var _grind_w := 0.0
var _board: MeshInstance3D
const BOARD_COLORS := {"fox": Color("ff7a1e"), "bombo": Color("e23a3a"), "ziko": Color("3a6ae2"), "robo": Color("8fd0ff"), "lulu": Color("ff7ad0"), "dino": Color("5ac84a"), "bibo": Color("ffd23a"), "batboot": Color("7a5ae0"), "kung": Color("3ab88a"), "sosu": Color("ff5a2a"), "zain": Color("ffe04a"), "arthur": Color("5ad0ff")}


## وقفة التزلج: الجسم جانبي على اللوح، ركبتان مثنيتان، ذراعان للتوازن، والرأس إلى الأمام.
func _apply_ride(delta: float) -> void:
	_ride_w = move_toward(_ride_w, 1.0 if riding else 0.0, delta * 5.0)
	if _board != null:
		_board.visible = _ride_w > 0.05
	if _ride_w <= 0.0 or skeleton == null:
		return
	if _board == null:
		_board = MeshInstance3D.new()
		_board.mesh = ValleyKit.mesh("s_board")
		var m: ShaderMaterial = ValleyKit.mat("snow").duplicate()
		m.set_shader_parameter("tint", BOARD_COLORS.get(char_id, Color.WHITE))
		m.set_shader_parameter("emit", 0.18)
		_board.material_override = m
		add_child(_board)
	_board.visible = _ride_w > 0.05 and body.visible and (_meshes.is_empty() or _meshes[0].visible)      # يومض مع صاحبه أثناء الحماية
	_find_limbs()
	var w := smoothstep(0.0, 1.0, _ride_w)
	var air := smoothstep(0.15, 0.8, height_above)
	var duck := 1.0 if anim == Anim.SLIDE else 0.0
	var ln := _lean_s
	var tw := sin(_time * 2.3) * 0.05
	var flip := smoothstep(0.0, 1.0, spin) * TAU
	var yaw := 1.05
	var carve := Basis(Vector3.BACK, -ln * 0.42)                       # يميل إلى داخل المنعطف
	_grind_w = move_toward(_grind_w, 1.0 if grinding else 0.0, delta * 8.0)
	var turn := Basis(Vector3.UP, -ln * 0.45 + flip + _grind_w * 1.35)      # على السكة: اللوح بالعرض
	if grinding:
		carve = Basis(Vector3.BACK, sin(_time * 9.0) * 0.10)
	var frame := carve * turn
	if spin > 0.0 and spin_k == 0:
		frame = carve * Basis(Vector3.UP, -ln * 0.45) * Basis(Vector3.RIGHT, flip)
	elif spin > 0.0 and spin_k == 2:
		frame = carve * Basis(Vector3(0.6, 0.55, -0.6).normalized(), flip)
	var c := Vector3(0, 0.95, 0) if spin > 0.0 else Vector3.ZERO
	var lift := 0.10 - 0.16 - 0.20 * duck + 0.06 * air
	_board.transform = Transform3D(Basis.IDENTITY.slerp((frame).orthonormalized(), 1.0) * Basis.from_scale(Vector3.ONE * minf(w * 1.3, 1.0) * 1.06), c - frame * c + Vector3(0, 0.02, 0))
	var bw := frame * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.16 - 0.25 * duck)
	body.basis = Basis.IDENTITY.slerp(bw.orthonormalized(), w) * Basis.from_scale(body.scale)
	body.position = (c - frame * c + frame * Vector3(0, lift, 0)) * w
	# الساقان متباعدتان على طول اللوح
	var kn := 0.42 + 0.30 * duck + 0.22 * air
	_aim_bone(_limbs["lr"][0], Vector3(0.62, -1.0, -kn).normalized(), w, 1.0, body)
	_aim_bone(_limbs["lr"][1], Vector3(0.10, -1.0, kn * 0.9).normalized(), w, 1.0, body)
	_aim_bone(_limbs["ll"][0], Vector3(-0.62, -1.0, -kn).normalized(), w, 1.0, body)
	_aim_bone(_limbs["ll"][1], Vector3(-0.10, -1.0, kn * 0.9).normalized(), w, 1.0, body)
	if punch_t < 0.0:
		var up := 0.15 + 0.5 * air + tw
		_aim_bone(_limbs["r"][0], Vector3(1.0, up - ln * 0.35, -0.15).normalized(), w, 1.0, body)
		_aim_bone(_limbs["r"][1], Vector3(0.9, up + 0.25, -0.55).normalized(), w, 1.0, body)
		_aim_bone(_limbs["l"][0], Vector3(-1.0, up + ln * 0.35, -0.15).normalized(), w, 1.0, body)
		_aim_bone(_limbs["l"][1], Vector3(-0.9, up + 0.25, -0.55).normalized(), w, 1.0, body)
		if spin > 0.0:      # يمسك طرف اللوح أثناء الحركة
			var gk := sin(clampf(spin, 0.0, 1.0) * PI) * w
			_aim_bone(_limbs["r"][0], Vector3(0.35, -1.0, -0.35).normalized(), gk, 1.0, body)
			_aim_bone(_limbs["r"][1], Vector3(0.25, -1.0, -0.10).normalized(), gk, 1.0, body)
	var hb := skeleton.find_bone("head")
	if hb >= 0:
		var to_skel := skeleton.global_transform.basis.orthonormalized().inverse() * body.global_transform.basis.orthonormalized()
		var g := skeleton.get_bone_global_pose(hb).basis.orthonormalized()
		var ax := (to_skel * Vector3.UP).normalized()
		g = Basis(ax, -yaw * 0.85 * w) * g
		var pb := skeleton.get_bone_global_pose(skeleton.get_bone_parent(hb)).basis.orthonormalized()
		skeleton.set_bone_pose_rotation(hb, (pb.inverse() * g).get_rotation_quaternion())


var _boat_w := 0.0
var _swing_w := 0.0


## في القارب: راكع مائل للأمام ويداه على الحافتين. وعلى الكرمة: ذراعان ممدودتان لأعلى وساقان تتأرجحان.
func _apply_forest(delta: float) -> void:
	_boat_w = move_toward(_boat_w, 1.0 if in_boat else 0.0, delta * 6.0)
	_swing_w = move_toward(_swing_w, 1.0 if in_swing else 0.0, delta * 8.0)
	if skeleton == null or _boat_w <= 0.0 and _swing_w <= 0.0:
		return
	_find_limbs()
	if _boat_w > 0.0:
		var w := smoothstep(0.0, 1.0, _boat_w)
		var duck := 1.0 if anim == Anim.SLIDE else 0.0
		var b := Basis(Vector3.BACK, -_lean_s * 0.30 + (sin(_time * 30.0) * 0.25 if anim == Anim.STUMBLE else 0.0)) * Basis(Vector3.RIGHT, -0.22 - 0.65 * duck)
		body.basis = Basis.IDENTITY.slerp(b.orthonormalized(), w) * Basis.from_scale(body.scale)
		body.position = Vector3(0, -0.14 - 0.16 * duck + 0.04 * sin(_time * 5.0), 0.10) * w
		for q in [["lr", 1.0], ["ll", -1.0]]:
			_aim_bone(_limbs[q[0]][0], Vector3(q[1] * 0.42, -0.30, -0.86).normalized(), w, 1.0, body)
			_aim_bone(_limbs[q[0]][1], Vector3(q[1] * 0.10, -0.75, 0.65).normalized(), w, 1.0, body)
		if punch_t < 0.0:
			for q in [["r", 1.0], ["l", -1.0]]:
				_aim_bone(_limbs[q[0]][0], Vector3(q[1] * 0.95, -0.55 + 0.2 * sin(_time * 5.0), -0.35).normalized(), w, 1.0, body)
				_aim_bone(_limbs[q[0]][1], Vector3(q[1] * 0.55, -0.70, -0.50).normalized(), w, 1.0, body)
	if _swing_w > 0.0:
		var w2 := smoothstep(0.0, 1.0, _swing_w)
		body.basis = Basis.IDENTITY.slerp(Basis(Vector3.RIGHT, 0.34 * sin(_time * 3.2)).orthonormalized(), w2) * Basis.from_scale(body.scale)
		for q in [["r", 1.0], ["l", -1.0]]:
			_aim_bone(_limbs[q[0]][0], Vector3(q[1] * 0.14, 1.0, -0.22).normalized(), w2, 1.0, body)
			_aim_bone(_limbs[q[0]][1], Vector3(-q[1] * 0.16, 1.0, -0.10).normalized(), w2, 1.0, body)
		for q in [["lr", 1.0], ["ll", -1.0]]:
			_aim_bone(_limbs[q[0]][0], Vector3(q[1] * 0.18, -0.80, -0.55 + 0.35 * q[1]).normalized(), w2, 1.0, body)
			_aim_bone(_limbs[q[0]][1], Vector3(q[1] * 0.05, -0.85, 0.55).normalized(), w2, 1.0, body)


const MOUNT_SEAT := 1.02      # ارتفاع الركوب على النعامة
var _mount_w := 0.0


## راكب: جالس على السرج، ساقان على الجانبين ويدان على اللجام، يهتز مع الخطوات.
func _apply_mount(delta: float) -> void:
	_mount_w = move_toward(_mount_w, 1.0 if in_mount else 0.0, delta * 5.0)
	if _mount_w <= 0.0 or skeleton == null:
		return
	_find_limbs()
	var w := smoothstep(0.0, 1.0, _mount_w)
	var duck := 1.0 if anim == Anim.SLIDE else 0.0
	var air := smoothstep(0.3, 1.2, height_above)
	var b := Basis(Vector3.BACK, -_lean_s * 0.26 + (sin(_time * 30.0) * 0.25 if anim == Anim.STUMBLE else 0.0)) * Basis(Vector3.RIGHT, -0.16 - 0.75 * duck + 0.18 * air)
	body.basis = Basis.IDENTITY.slerp(b.orthonormalized(), w) * Basis.from_scale(body.scale)
	body.position = Vector3(0, MOUNT_SEAT - 0.30 * duck + 0.09 * sin(_time * run_speed * 1.96) * (1.0 - air), 0.05) * w
	for q in [["lr", 1.0], ["ll", -1.0]]:
		_aim_bone(_limbs[q[0]][0], Vector3(q[1] * 0.85, -0.45, -0.55).normalized(), w, 1.0, body)
		_aim_bone(_limbs[q[0]][1], Vector3(q[1] * 0.20, -1.0, 0.25).normalized(), w, 1.0, body)
	if punch_t < 0.0:
		for q in [["r", 1.0], ["l", -1.0]]:
			_aim_bone(_limbs[q[0]][0], Vector3(q[1] * 0.35, lerpf(-0.45, 0.8, air), -0.85).normalized(), w, 1.0, body)
			_aim_bone(_limbs[q[0]][1], Vector3(-q[1] * 0.10, lerpf(-0.10, 1.0, air), -1.0).normalized(), w, 1.0, body)


var _wing_w := 0.0


## طيران بالأجنحة: الجسم منبسط للأمام، الذراعان ممدودتان والساقان للخلف، ويميل مع الانعطاف والصعود.
func _apply_wing(delta: float) -> void:
	_wing_w = move_toward(_wing_w, 1.0 if in_wing else 0.0, delta * 4.0)
	if _wing_w <= 0.0 or skeleton == null:
		return
	_find_limbs()
	var w := smoothstep(0.0, 1.0, _wing_w)
	var hit := anim == Anim.STUMBLE
	var pitch := -1.02 + clampf(vy * 0.035, -0.35, 0.40)
	var b := Basis(Vector3.BACK, -_lean_s * 0.75 + (_time * 14.0 if hit else 0.0)) * Basis(Vector3.RIGHT, pitch)
	body.basis = Basis.IDENTITY.slerp(b.orthonormalized(), w) * Basis.from_scale(body.scale)
	body.position = Vector3(0, 0.25 + 0.05 * sin(_time * 5.0), 0.55) * w
	var fl := sin(_time * 7.0) * 0.10
	for q in [["lr", 1.0], ["ll", -1.0]]:
		_aim_bone(_limbs[q[0]][0], Vector3(q[1] * 0.16, -1.0, 0.10 + fl * q[1]).normalized(), w, 1.0, body)
		_aim_bone(_limbs[q[0]][1], Vector3(q[1] * 0.06, -1.0, 0.22 - fl * q[1]).normalized(), w, 1.0, body)
	if punch_t < 0.0:
		for q in [["r", 1.0], ["l", -1.0]]:
			_aim_bone(_limbs[q[0]][0], Vector3(q[1] * 0.62, 0.75, -0.20).normalized(), w, 1.0, body)
			_aim_bone(_limbs[q[0]][1], Vector3(q[1] * 0.22, 1.0, -0.12).normalized(), w, 1.0, body)


var _cart_w := 0.0


## واقف داخل العربة: ركبتان مثنيتان ويدان على الحافة، يميل مع المنعطف وينحني تحت العوارض.
func _apply_cart(delta: float) -> void:
	_cart_w = move_toward(_cart_w, 1.0 if in_cart else 0.0, delta * 6.0)
	if _cart_w <= 0.0 or skeleton == null:
		return
	_find_limbs()
	var w := smoothstep(0.0, 1.0, _cart_w)
	var duck := 1.0 if anim == Anim.SLIDE else 0.0
	var air := smoothstep(0.3, 1.2, height_above)
	var b := Basis(Vector3.BACK, -_lean_s * 0.34) * Basis(Vector3.RIGHT, -0.14 - 0.70 * duck + 0.16 * air)
	body.basis = Basis.IDENTITY.slerp(b.orthonormalized(), w) * Basis.from_scale(body.scale)
	body.position = Vector3(0, (-0.10 - 0.26 * duck + 0.03 * sin(_time * 19.0) * (1.0 - air)), 0) * w
	for q in [["lr", 1.0], ["ll", -1.0]]:
		_aim_bone(_limbs[q[0]][0], Vector3(q[1] * 0.25, -1.0, -0.55 - 0.5 * duck).normalized(), w, 1.0, body)
		_aim_bone(_limbs[q[0]][1], Vector3(q[1] * 0.05, -1.0, 0.60).normalized(), w, 1.0, body)
	if punch_t < 0.0:
		for q in [["r", 1.0], ["l", -1.0]]:
			_aim_bone(_limbs[q[0]][0], Vector3(q[1] * 0.75, lerpf(-0.55, 0.9, air), -0.45).normalized(), w, 1.0, body)
			_aim_bone(_limbs[q[0]][1], Vector3(q[1] * 0.10, lerpf(-0.55, 1.0, air), -0.80).normalized(), w, 1.0, body)


func _find_limbs() -> void:
	if not _limbs.is_empty():
		return
	for g in [["r", "l", "arm", "forearm"], ["lr", "ll", "thigh", "shin"]]:
		for sd in ["R", "L"]:
			var a := skeleton.find_bone("%s.%s" % [g[2], sd])
			var q := body.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_rest(a).origin)
			_limbs[g[0] if q.x >= 0.0 else g[1]] = [a, skeleton.find_bone("%s.%s" % [g[3], sd])]


## السقوط: شقلبة أمامية بزخمه، ثم ممدد على ظهره والنجوم فوقه، ثم ينهض.
var _down_t := -1.0
var _down_d := 1.0


func start_down() -> void:
	notify_hit(1.0, 1.0)
	_hit_t = -1.0
	_down_t = 0.0
	punch_t = -1.0
	stop_emote()
	if face != null:
		face.dizzy = true


func _end_down() -> void:
	_down_t = -1.0
	if _stars != null:
		_stars.position = Vector3(0, 2.05, 0)
	if face != null:
		face.dizzy = false


func _apply_down(delta: float) -> void:
	if _down_t < 0.0 or skeleton == null:
		return
	_down_t += delta
	var u := _down_t
	if u >= Runner.DOWN_TIME + 0.10:
		_end_down()
		return
	_find_limbs()
	var roll := smoothstep(0.0, Runner.DOWN_ROLL, u)
	var up := smoothstep(Runner.DOWN_TIME - 0.34, Runner.DOWN_TIME + 0.02, u)
	var lie := roll * (1.0 - up)
	var w := smoothstep(0.0, 0.07, u) * (1.0 - smoothstep(Runner.DOWN_TIME - 0.10, Runner.DOWN_TIME + 0.10, u))
	# -270 درجة: ينتهي على ظهره ورأسه نحو من خلفه، ثم يكمل إلى الوقوف
	var pitch := -PI * 1.5 * roll - PI * 0.5 * up
	var hop := sin(clampf(u / Runner.DOWN_ROLL, 0.0, 1.0) * PI) * 0.55
	var hb := u - Runner.DOWN_ROLL
	if hb > 0.0 and hb < 0.24:      # ارتداد صغير حين يرتطم
		hop += sin(hb / 0.24 * PI) * 0.16
	var b := Basis(Vector3.UP, _down_d * 0.95 * lie) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, sin(u * 9.0) * 0.10 * lie)
	var c := Vector3(0, 0.95, 0)
	var cy := lerpf(0.95, 0.44, lie) + hop
	body.basis = b.orthonormalized() * Basis.from_scale(body.scale)
	body.position = Vector3(0, cy, 0) - b * c
	var tuck := sin(clampf(u / Runner.DOWN_ROLL, 0.0, 1.0) * PI)
	var kick := sin(u * 22.0) * 0.12 * lie
	for q in [["lr", 1.0], ["ll", -1.0]]:
		_aim_bone(_limbs[q[0]][0], Vector3(q[1] * lerpf(0.55, 0.15, tuck), -1.0 + tuck, -0.35 - tuck + kick * q[1]).normalized(), w, 1.0, body)
		_aim_bone(_limbs[q[0]][1], Vector3(q[1] * 0.25, -1.0, 0.25 + tuck).normalized(), w, 1.0, body)
	for q in [["r", 1.0], ["l", -1.0]]:
		_aim_bone(_limbs[q[0]][0], Vector3(q[1], lerpf(0.35, -0.5, tuck) - 0.7 * up, -0.2 - 0.6 * tuck).normalized(), w, 1.0, body)
		_aim_bone(_limbs[q[0]][1], Vector3(q[1] * lerpf(0.8, -0.2, tuck), lerpf(0.55, -0.2, tuck) - 0.8 * up, -0.3 - 0.6 * tuck).normalized(), w, 1.0, body)
	if _stars != null:
		_stars.position = Vector3(0, 2.05, 0).lerp(Vector3(0, 1.30, 0.75), lie)


func notify_hit(power := 1.0, dir := 0.0) -> void:
	if _down_t >= 0.0 and _down_t < 0.4:      # الضربة نفسها: جهتها فقط
		_down_d = signf(dir) if dir != 0.0 else _down_d
		return
	super.notify_hit(power, dir)
	if dir != 0.0 and _stars == null:
		_stars = Node3D.new()
		_stars.position = Vector3(0, 2.05, 0)
		add_child(_stars)
		var sm := FxShapes.star_mesh(5, 0.45)
		var mat := FxShapes.mat(Color("ffe23a"))
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		for i in range(4):
			var n := MeshInstance3D.new()
			n.mesh = sm
			n.material_override = mat
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.scale = Vector3.ONE * 0.17
			n.position = Vector3(cos(i * PI * 0.5), 0, sin(i * PI * 0.5)) * 0.62
			_stars.add_child(n)
	_star_t = 1.1 if dir != 0.0 else _star_t


var _star_t := 0.0


var _skip_dt := 0.0
var _skip_n := 0


func _process(delta: float) -> void:
	if body == null or not animated:
		return
	var real := delta
	if anim_every > 1 and punch_t < 0.0 and emote_t < 0.0 and _down_t < 0.0:      # البعيد تتحرك عظامه إطارًا من كل إطارين أو ثلاثة: لا حساب ولا جلد في الباقي
		_skip_dt += delta
		_skip_n += 1
		if _skip_n < anim_every:
			_update_body_fx(delta)
			return
	if _skip_n > 0:
		delta = maxf(_skip_dt, delta)
		_skip_dt = 0.0
		_skip_n = 0
	_time += delta
	_lean_s = lerpf(_lean_s, lean, 1.0 - exp(-delta * 7.0))
	if punch_t >= 0.0:
		punch_t += delta
		if _wind > 0.0:      # القبضة مرفوعة ترتجف حتى تنطلق
			_wind -= delta
			punch_t = minf(punch_t, 0.09)
			if _wind <= -0.3:
				punch_t = -1.0
		if punch_t > PUNCH_LEN:
			punch_t = -1.0
	if gtree != null and gtree.is_inside_tree():
		if _gplayback == null:
			_gplayback = gtree.get("parameters/sm/playback")
			if _gplayback != null:
				_gstate = _gstate_for_anim()
				_gplayback.start(_gstate, true)
		if _gplayback != null:
			var st := _gstate_for_anim()
			if st != _gstate:
				_gstate = st
				_gplayback.travel(st)
			var ts := clampf(maxf(run_speed, 6.0) / REF_SPEED, 0.45, 2.0)
			gtree.set("parameters/sm/run/ts/scale", ts * RUN_SLOW)
			gtree.set("parameters/sm/dash/ts/scale", clampf(run_speed / DASH_REF, 0.6, 1.4) * RUN_SLOW)
			gtree.set("parameters/sm/run/turn/blend_position", clampf(_lean_s * 1.25, -1.0, 1.0))
			gtree.advance(delta)
	_update_body_fx(real)
	_apply_ride(delta)
	_apply_cart(delta)
	_apply_wing(delta)
	_apply_mount(delta)
	_apply_forest(delta)
	_apply_punch()
	_apply_kick()
	_apply_emote(delta)
	_apply_down(delta)
	_apply_cloth(delta)
	if face != null:
		face.update(delta, self)
	if _stars != null:
		_star_t = maxf(_star_t - delta, 0.0)
		_stars.visible = _star_t > 0.0
		_stars.rotation.y += delta * 7.0


## العباءة والوشاح والشعر الطويل: ترتفع خلفه كلما أسرع وترفرف، وتعلو عند السقوط، وتميل مع المنعطف. فوق حركة الملف لا بدلها.
const CLOTH := {"cape": [0.30, 0.10, 0.09], "scarf": [0.05, 0.10, 0.16], "hair": [0.06, 0.05, 0.05]}      # [رفع، موجة، تأرجح] بالراديان لكل عظمة
static var _cloth_of := {}      # مجسم -> أسماء ما يستعمله منها
var _cloth: Array = []          # [عظمة، محور جانبي، محور رأسي، ترتيبها، إعداداتها]
var _wind_k := 0.0
var _air_k := 0.0


func _find_cloth(mm: Mesh) -> void:
	var key := mm.resource_path
	if not _cloth_of.has(key):
		var used := []
		var a := mm.surface_get_arrays(0)
		if a.size() > Mesh.ARRAY_BONES and a[Mesh.ARRAY_BONES] != null:
			for n in CLOTH:
				if a[Mesh.ARRAY_BONES].has(skeleton.find_bone(n + ".2")):
					used.append(n)
		_cloth_of[key] = used
	for n in _cloth_of[key]:
		for i in range(3):
			var b := skeleton.find_bone("%s.%d" % [n, i + 1])
			if b < 0:
				continue
			var par := skeleton.get_bone_global_rest(skeleton.get_bone_parent(b)).basis.orthonormalized().inverse()
			_cloth.append([b, (par * Vector3.RIGHT).normalized(), (par * Vector3.UP).normalized(), i, CLOTH[n]])


func _apply_cloth(delta: float) -> void:
	if _cloth.is_empty() or skeleton == null:
		return
	_wind_k = lerpf(_wind_k, clampf(run_speed / 26.0, 0.0, 1.5), 1.0 - exp(-delta * 4.0))
	_air_k = lerpf(_air_k, clampf(-vy / 12.0, -0.5, 1.0), 1.0 - exp(-delta * 7.0))
	for e in _cloth:
		var c: Array = e[4]
		var ph: float = _time * (7.0 + 6.0 * _wind_k) - float(e[3]) * 1.15
		var up: float = c[0] * (_wind_k + _air_k * 0.8) + sin(ph) * c[1] * _wind_k * (0.7 + 0.4 * e[3])
		var side: float = sin(ph * 0.63 + 1.0) * c[2] * _wind_k - _lean_s * c[2] * 1.6
		var q := Quaternion(e[1], CLOTH_SIGN * up) * Quaternion(e[2], side)
		skeleton.set_bone_pose_rotation(e[0], q * skeleton.get_bone_pose_rotation(e[0]))


const CLOTH_SIGN := -1.0


## تمدد/انضغاط، ارتداد الاصطدام، ميل الجسم نحو المنعطف (على العقدة الأم للنموذج).
func _update_body_fx(delta: float) -> void:
	_squash = move_toward(_squash, 0.0, delta * (4.5 if _squash > 0.0 else 7.0))
	_land_t = maxf(_land_t - delta, 0.0)
	var q := _squash
	var sy := 1.0 - q * 0.17
	var sxz := 1.0 + q * 0.10
	if anim == Anim.JUMP and vy > 3.0:
		sy += 0.05
		sxz -= 0.03
	body.scale = Vector3(sxz, sy, sxz)
	if _hit_t >= 0.0:
		_hit_t += delta
		var u := _hit_t / (0.62 if _hit_dir != 0.0 else 0.55)
		if u >= 1.0:
			_hit_t = -1.0
			body.rotation = Vector3.ZERO
			body.position = Vector3.ZERO
		else:
			var env := sin(u * PI)
			body.rotation = Vector3(-env * 0.45 * _hit_power, sin(u * 18.0) * 0.14 * (1.0 - u) * _hit_power, sin(u * 12.0) * 0.12 * (1.0 - u))
			body.position = Vector3(0, env * 0.16 * _hit_power, env * 0.22 * _hit_power)
			if _hit_dir != 0.0:
				# لُكم: يطير قليلًا ويميل بعيدًا عن الضارب ويلف حول نفسه
				var e2 := sin(sqrt(u) * PI)
				body.rotation = Vector3(-e2 * 0.25, -_hit_dir * TAU * smoothstep(0.0, 1.0, u), -_hit_dir * e2 * 0.75 * _hit_power)
				body.position = Vector3(_hit_dir * e2 * 0.30, e2 * 0.55 * _hit_power, 0.0)
	else:
		body.rotation = Vector3(0.0, -_lean_s * 0.30, 0.0)
		body.position = Vector3.ZERO
		if punch_t >= 0.0:
			var sk := _strike_k()
			var wind := smoothstep(0.0, 0.08, punch_t) * (1.0 - smoothstep(0.10, 0.18, punch_t))
			body.rotation.y += -_p_yaw * 0.75 * sk + _p_side * -0.45 * wind + _p_side * 0.35 * sk
			body.rotation.z = -_p_side * 0.16 * sk
			body.position = _p_dir * Vector3(1, 0, 1) * 0.38 * sk
			if _p_kick:
				body.rotation.x += 0.38 * sk
			if _wind > 0.0:
				body.rotation.x += 0.16
				body.position.y += 0.05 * absf(sin(_time * 22.0))
	if _hop_on:      # وثبة الأرنب: مقدمته تعلو في الصعود وتنزل في الهبوط
		if anim == Anim.JUMP or anim == Anim.FALL:
			body.rotation.x += clampf(vy * 0.055, -0.5, 0.42)
		elif _land_t > 0.0 or anim == Anim.RUN:
			_hop_on = false
	if _block_t >= 0.0:      # التفاتة كاملة وذراع ممدودة نحو من خلفه
		_block_t += delta
		var bu := _block_t / 0.46
		if bu >= 1.0:
			_block_t = -1.0
		else:
			body.rotation.y += TAU * smoothstep(0.0, 1.0, bu)
			body.position.y += 0.14 * sin(bu * PI)
			body.scale *= 1.0 + 0.06 * sin(bu * PI)


## وضعية ثابتة لأدوات التطوير: يشغّل المقطع عند نسبة u من طوله.
func debug_pose(phase: float) -> void:
	if gtree == null or not gtree.is_inside_tree():
		return
	if phase < 0.0:
		gtree.active = false
		gplayer.stop()
		skeleton.reset_bone_poses()
		return
	var name_ := _gstate_for_anim()
	var clip := cn(name_)
	gtree.active = false
	gplayer.play(clip)
	gplayer.seek(fposmod(phase / TAU, 1.0) * gplayer.get_animation(clip).length, true)
	gplayer.pause()


func pose_ghost(g: Node3D) -> void:
	if not g.has_meta("sk"):
		return
	var sk: Skeleton3D = g.get_meta("sk")
	for b in range(sk.get_bone_count()):
		sk.set_bone_pose(b, skeleton.get_bone_pose(b))
	g.global_transform = global_transform


func make_ghost(color := Color(0.45, 0.9, 1.0)) -> Node3D:
	var g := Node3D.new()
	var ps: PackedScene = load(glb_path)
	var m: Node3D = ps.instantiate()
	g.add_child(m)
	var gm := Toon.ghost(color)
	for c in m.find_children("*", "", true, false):
		if c is AnimationPlayer:
			c.queue_free()
		elif c is Skeleton3D:
			g.set_meta("sk", c)
			for b in range(c.get_bone_count()):
				c.set_bone_pose(b, skeleton.get_bone_pose(b))
		elif c is MeshInstance3D:
			if not _meshes.is_empty() and CharMeshes.has(char_id):      # ملف الهيكل فيه مثلث وهمي
				c.mesh = _meshes[0].mesh
			c.material_override = gm
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.global_transform = global_transform
	return g
