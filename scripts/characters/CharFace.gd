class_name CharFace
extends RefCounted
## وجه حي: فم يفتح وينطق ويضحك، عينان ترمشان وتنظران، وحاجبان يعبّران. عظام الوجه تتبع عظمة الرأس،
## وهنا تُحسب وضعياتها من حالة المتسابق (ركض، اندفاع، لكمة، سقوط، فوز). الشبكة مبنية والفم مفتوح: open=1 كما بُنيت، 0 مغلق.

const HDZ := -5.0            # base.HDZ في المولّد
const REST := {"fox": 0.0, "kung": 0.0, "lulu": 0.75, "dino": 0.80, "bombo": 0.62, "ziko": 0.0, "robo": 0.45, "bibo": 0.85, "batboot": 0.85, "sosu": 0.55, "zain": 0.62, "arthur": 0.80}      # وقفة كل شخصية كما في صورتها
const FAR := 18.0            # أبعد من هذا لا يُرى الوجه: لا حساب

var _sk: Skeleton3D
var _d := {}
var _rest := 0.0
var _amp := 1.0               # من فمه مغلق في وقفته (فوكسي، كونغ) يفتحه أوسع حين يتكلم
var _b := {}
var _hinv := Transform3D()
var _r := {}
var _t := 0.0
var _seed := 0.0
var _blink := 0.0
var _next := 1.5
var _look := Vector2.ZERO
var _look_to := Vector2.ZERO
var _look_t := 0.0
var _talk := 0.0
var _talk_t := 0.0
var _was := Foxy.Anim.IDLE
var _in := 0.0
# القيم الحالية (تتبع أهدافها بنعومة)
var open := 0.0              # فتحة الفم
var wide := 0.0              # زاويتا الفم: + ابتسامة عريضة، - «أوو»
var smile := 0.0             # رفع الزاويتين
var brow := 0.0              # رفع الحاجبين
var tilt := 0.0              # + غضب، - دهشة
var lid := 0.0               # + نصف مغمضة، - واسعة


static func make(sk: Skeleton3D, id: String) -> CharFace:
	if sk == null or sk.find_bone("jaw") < 0 or not FaceData.D.has(id):
		return null
	var f := CharFace.new()
	f._sk = sk
	f._d = FaceData.D[id]
	f._rest = REST.get(id, 0.0)
	f.id = id
	f.open = f._rest
	f._amp = 1.3 if f._rest == 0.0 else 1.0
	f._hinv = sk.get_bone_global_rest(sk.find_bone("head")).affine_inverse()
	for n in ["jaw", "lip.L", "lip.R", "eye.L", "eye.R", "lid.L", "lid.R", "brow.L", "brow.R"]:
		var b := sk.find_bone(n)
		f._b[n] = b
		f._r[n] = sk.get_bone_global_rest(b)
	f._seed = randf() * 10.0
	f._next = randf_range(0.6, 3.0)
	f.apply()
	return f


var chatty := false          # في القوائم: يحيّي ثم يقول شيئًا بين حين وآخر
var _chat := 8.0
var voiced := false         # يُسمع صوته في القوائم (شخصية واحدة على الشاشة)
var id := "fox"
var can_glance := false      # منافس أمامك يلتفت إليك ضاحكًا
var dizzy := false           # مضروب: عيناه تدوران وفمه مائل
var _gl_t := -1.0
var _gl_wait := 3.0
var _gl_side := 1.0


## يتكلم أو يهتف مدة بالثواني.
func talk(sec := 1.4) -> void:
	_talk = maxf(_talk, sec)
	_talk_t = 0.0


const VOICE_LEN := {"laugh": 1.8, "hi": 0.4, "win": 0.95, "punch": 0.4, "hurt": 0.4, "fall": 1.2, "jump": 0.2}


## (عبر الشجرة لا بالاسم: اختبارات الوجه تعمل بلا أصوات)
func _shout(kind: String, db: float, gap: int) -> bool:
	var snd := (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"Snd")
	return snd != null and snd.voice(id, kind, db, gap)


## يهتف بصوته وفمه يتحرك معه.
func say(kind: String, db := -5.0) -> void:
	if voiced and not _shout(kind, db, 1200):
		return
	talk(float(VOICE_LEN.get(kind, 0.6)) + 0.1)


func update(delta: float, r: Foxy) -> void:
	_t += delta
	if r.is_inside_tree():
		var cam := r.get_viewport().get_camera_3d()
		if cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE and cam.global_position.distance_squared_to(r.global_position) > FAR * FAR:
			return
	if r.anim != _was:
		_was = r.anim
		_in = 0.0
	_in += delta
	var o := _rest
	var w := 0.0
	var s := 0.25
	var br := 0.0
	var ti := 0.0
	var li := 0.0
	var sp := 14.0
	match r.anim:
		Foxy.Anim.RUN:      # يلهث مع الخطوات
			o = _rest * 0.55 + 0.22 + 0.20 * sin(_t * 9.0 + _seed)
			ti = 0.25
		Foxy.Anim.DASH:
			o = 1.25 + 0.10 * sin(_t * 26.0)
			w = 0.6
			s = 0.7
			ti = 0.7
			li = 0.10
		Foxy.Anim.JUMP:
			o = 1.05
			w = -0.35
			br = 0.7
			ti = -0.4
			li = -0.18
		Foxy.Anim.SLIDE:
			o = 0.12
			w = 0.5
			ti = 0.8
			li = 0.30
		Foxy.Anim.STUMBLE:
			o = 1.25 + 0.25 * sin(_t * 22.0)
			w = -0.5
			s = -0.7
			br = 0.9
			ti = -1.0
			li = 0.35 if fmod(_t, 0.5) < 0.2 else -0.10
		Foxy.Anim.FALL:
			o = 1.55 + 0.12 * sin(_t * 30.0)
			w = -0.4
			s = -0.4
			br = 1.0
			ti = -1.0
			li = -0.28
		Foxy.Anim.CHEER:      # يضحك
			o = 0.55 + 0.75 * absf(sin(_t * 5.5)) * (0.75 + 0.25 * sin(_t * 1.7))
			w = 0.7
			s = 1.0
			br = 0.45
			li = 0.22
		_:
			o = _rest + 0.05 * sin(_t * 1.8 + _seed)
	if r.emote_t >= 0.0:      # استعراض: هتاف وضحك
		o = 0.45 + 0.85 * absf(sin(_t * 6.2 + _seed)) * (0.7 + 0.3 * sin(_t * 2.1))
		w = 0.6
		s = 0.9
		br = 0.5
		sp = 24.0
	elif chatty:
		_chat -= delta
		if _chat <= 0.0:
			_chat = randf_range(9.0, 16.0)
			say("laugh" if randf() < 0.6 else "hi", -9.0)
	if _gl_t >= 0.0:
		o = 0.5 + 0.8 * absf(sin(_t * 8.0))
		w = 0.6
		s = 1.0
		br = 0.4
	if r.punch_t >= 0.0:      # صيحة اللكمة: يضغط أسنانه ثم يصرخ
		o = 0.1 if r.punch_t < 0.10 else 1.35
		w = 0.4
		ti = 1.0
		li = 0.12
		sp = 34.0
	if _talk > 0.0:
		_talk -= delta
		_talk_t += delta
		var u := _talk_t * 12.5 + _seed
		var syl := absf(sin(u)) * (0.55 + 0.45 * sin(u * 0.37 + 1.0))      # مقاطع غير متساوية كالكلام
		o = lerpf(o, 0.08 + 1.05 * syl, 0.92)
		w = 0.55 * sin(u * 0.61 + 2.0)
		s = 0.5
		br = 0.35 + 0.35 * sin(u * 0.23)
		sp = 30.0
	if dizzy:
		o = 0.55 + 0.30 * sin(_t * 7.0)
		w = -0.5 + 0.4 * sin(_t * 3.1)
		s = -0.9
		br = 0.9
		ti = -1.0
		li = 0.30 + 0.16 * sin(_t * 4.3)
	var k := 1.0 - exp(-delta * sp)
	open = lerpf(open, o * _amp, k)
	wide = lerpf(wide, w, k)
	smile = lerpf(smile, s, k)
	var k2 := 1.0 - exp(-delta * 11.0)
	brow = lerpf(brow, br, k2)
	tilt = lerpf(tilt, ti, k2)
	lid = lerpf(lid, li, k2)
	_next -= delta
	if _next <= 0.0:
		_blink = 0.001
		_next = randf_range(1.8, 4.6) if randf() > 0.18 else 0.24      # رمشة مزدوجة أحيانًا
	if _blink > 0.0:
		_blink += delta
		if _blink > 0.17:
			_blink = 0.0
	_glance(delta, r)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = randf_range(0.7, 2.6)
		_look_to = Vector2(randf_range(-1.0, 1.0), randf_range(-0.5, 0.4)) if randf() > 0.45 else Vector2.ZERO
	if dizzy:
		_look_to = Vector2(cos(_t * 11.0), sin(_t * 11.0))
	_look = _look.lerp(_look_to + Vector2(-r.lean * 0.6, 0.0), 1.0 - exp(-delta * 18.0))
	apply()


## المنافس الذي أمامك مباشرة يلتفت إليك لحظة ويبتسم بلا صوت: هكذا ترى وجوههم أثناء السباق.
func _glance(delta: float, r: Foxy) -> void:
	if not can_glance:
		return
	if _gl_t < 0.0:
		_gl_wait -= delta
		if _gl_wait > 0.0 or r.anim != Foxy.Anim.RUN or r.punch_t >= 0.0 or not r.is_inside_tree():
			return
		_gl_wait = randf_range(0.5, 1.0)
		var cam := r.get_viewport().get_camera_3d()
		if cam == null:
			return
		var c := r.global_transform.affine_inverse() * cam.global_position
		if c.z < 6.0 or c.z > 15.0 or absf(c.x) > 5.0:
			return
		_gl_t = 0.0
		_gl_side = -1.0 if c.x > 0.0 else 1.0
	_gl_t += delta
	var w := smoothstep(0.0, 0.22, _gl_t) * (1.0 - smoothstep(0.85, 1.1, _gl_t))
	if _gl_t > 1.1 or r.anim != Foxy.Anim.RUN:
		_gl_t = -1.0
		_gl_wait = randf_range(5.0, 10.0)
		return
	var hb := _sk.find_bone("head")
	var ax := (_sk.global_transform.basis.orthonormalized().inverse() * r.global_transform.basis.orthonormalized() * Vector3.UP).normalized()
	var g := Basis(ax, _gl_side * 2.25 * w) * _sk.get_bone_global_pose(hb).basis.orthonormalized()
	var pb := _sk.get_bone_global_pose(_sk.get_bone_parent(hb)).basis.orthonormalized()
	_sk.set_bone_pose_rotation(hb, (pb.inverse() * g).get_rotation_quaternion())


## محاور النحت بالسنتيمتر -> محاور المجسم بالمتر.
static func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z + HDZ, -y) * 0.01


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z, -y) * 0.01


func _bone(n: String, off: Vector3, rot := Basis.IDENTITY, pivot := Vector3.ZERO) -> void:
	var m := Transform3D(rot, pivot + off - rot * pivot)
	_sk.set_bone_pose(_b[n], _hinv * m * (_r[n] as Transform3D))


func apply() -> void:
	var gap := float(_d.get("gap", 0.0))
	if _d.has("hinge"):
		var h: Array = _d.hinge
		_bone("jaw", Vector3.ZERO, Basis(Vector3.RIGHT, deg_to_rad(float(h[2])) * (1.0 - open)), _p(0, h[0], h[1]))
	elif _d.has("mask"):      # اللثام يتحرك مع الفك دون فتحة
		_bone("jaw", _v(0, 0.15 * gap * open, -gap * 0.55 * open))
	else:
		var up := gap * (1.0 - open) + 0.25 * (1.0 - minf(open * 3.0, 1.0))
		_bone("jaw", _v(0, 0.34 * up, up))
	for sd in [["L", -1.0], ["R", 1.0]]:
		var q: float = sd[1]
		_bone("lip." + sd[0], _v(q * 1.7 * wide, -0.5 * maxf(wide, 0.0), 1.3 * smile - 0.35 * gap * maxf(open - 1.0, 0.0)))
		if not _d.has("eye"):
			continue
		var e: Array = _d.eye
		var c := _p(q * float(e[0]), e[1], e[2])
		var bl := sin(clampf(_blink / 0.17, 0.0, 1.0) * PI)
		if _d.has("led"):
			_bone("eye." + sd[0], Vector3(_look.x * 0.012, _look.y * 0.012, 0), Basis.from_scale(Vector3(1.0 + 0.12 * bl, clampf(1.0 - maxf(lid, 0.0) * 1.1 - minf(lid, 0.0) * 0.6, 0.3, 1.25) * (1.0 - 0.92 * bl), 1.0)), c)
			continue
		var cl := clampf(maxf(lid, bl), 0.0, 1.0)
		var big := 1.0 + 0.30 * clampf(-lid, 0.0, 0.4)      # عينان متسعتان من الدهشة
		_bone("eye." + sd[0], Vector3.ZERO, Basis(Vector3.UP, -_look.x * 0.20) * Basis(Vector3.RIGHT, _look.y * 0.16) * Basis.from_scale(Vector3(big, big, big)), c)
		var rz := float(_d.r[2])
		if cl < 0.03:
			_bone("lid." + sd[0], _v(0, -9.0, 0), Basis.from_scale(Vector3(0.02, 0.02, 0.02)), c)
		else:      # يبدأ من تحت الجفن العلوي الثابت
			_bone("lid." + sd[0], Vector3.ZERO, Basis.from_scale(Vector3(1.0, lerpf(0.30, 1.0, cl), 1.0)), _p(q * float(e[0]), e[1], float(e[2]) + rz * 1.02))
		if _d.has("brow"):
			var bc := _p(q * float(_d.brow[0]), _d.brow[1], _d.brow[2])
			_bone("brow." + sd[0], _v(0, 0.25, 2.6 * brow - 0.7 * maxf(tilt, 0.0) - 1.0 * maxf(cl, 0.0)), Basis(Vector3.BACK, q * 0.24 * tilt), bc)
