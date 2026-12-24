extends Node
## اهتزاز الهاتف: لكل حدث إحساسه (نقرة، ضربة، ضربتان، تصاعد التيربو).
## أمر المحرك vibrate_handheld يعامله أندرويد كاهتزاز لمس، فيصمت إن أطفأ صاحب الهاتف اهتزاز اللمس. لذلك نرسله من أندرويد نفسه بصفة «وسائط وألعاب».
## إن تعذر ذلك على هاتف ما يعود إلى أمر المحرك وحده، ويتذكر.

# [مدة، قوة] بالتناوب: صمت، اهتزاز، صمت، اهتزاز... القوة 1..255
const P := {
	"tick": [[0, 26], [0, 110]],
	"soft": [[0, 36], [0, 160]],
	"firm": [[0, 52], [0, 215]],
	"hit": [[0, 38, 34, 60], [0, 255, 0, 190]],                       # لكمة أو اصطدام: ضربة وارتدادها
	"heavy": [[0, 95, 40, 70], [0, 255, 0, 170]],
	"boost": [[0, 30, 30, 34, 40, 46], [0, 90, 130, 175, 215, 255]],   # تصاعد
	"win": [[0, 55, 70, 55, 70, 150], [0, 200, 0, 220, 0, 255]],
	"test": [[0, 80, 90, 80, 90, 160], [0, 255, 0, 255, 0, 255]],
}
enum { NEW, TRYING, GOOD, BAD }

var _vib: Object = null
var _fx: Object = null
var _use: Object = null
var _tried := false
var _made := {}
var _busy_to := 0
var _weight := 0
var last := ""                 # للاختبار
var sent := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Settings.haptic_state == TRYING:      # أُغلقت اللعبة أثناء أول محاولة: لا نعيدها
		Settings.haptic_state = BAD
		Settings.save_settings()


func play(kind: String) -> void:
	if not Settings.vibration or not P.has(kind):
		return
	var t: Array = P[kind][0]
	var a: Array = P[kind][1]
	var long := 0
	var top := 0
	for i in range(t.size()):
		long += t[i]
		top = maxi(top, a[i])
	var now := Time.get_ticks_msec()
	if now < _busy_to and top * long < _weight:      # لا تقطع نقرةٌ خفيفة ضربةً قوية
		return
	_busy_to = now + long
	_weight = top * long
	last = kind
	sent += 1
	if not OS.has_feature("android"):
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(maxi(long, 40))
		return
	if not _tried:
		_open()
	if _vib == null:
		Input.vibrate_handheld(maxi(long, 40), top / 255.0)
		return
	if not _made.has(kind):
		_made[kind] = _fx.createWaveform(PackedInt64Array(t), PackedInt32Array(a), -1)
	var e: Variant = _made[kind]
	if e != null:
		if _use != null:
			_vib.vibrate(e, _use)
		else:
			_vib.vibrate(e)
	if e == null or JavaClassWrapper.get_exception() != null:
		_vib = null
		Input.vibrate_handheld(maxi(long, 40), top / 255.0)
		Settings.haptic_state = BAD
		Settings.save_settings()


func _open() -> void:
	_tried = true
	if Settings.haptic_state == BAD or not Engine.has_singleton("AndroidRuntime"):
		return
	if Settings.haptic_state != GOOD:
		Settings.haptic_state = TRYING
		Settings.save_settings()
		get_tree().create_timer(3.0, true).timeout.connect(func():
			if Settings.haptic_state == TRYING:
				Settings.haptic_state = GOOD
				Settings.save_settings())
	var ctx: Object = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	if ctx == null:
		return
	var v: Object = ctx.getSystemService("vibrator")
	if v == null or not v.hasVibrator():
		return
	_fx = JavaClassWrapper.wrap("android.os.VibrationEffect")
	if _sdk() >= 33:      # صفة «وسائط»: لا يطفئها إعداد اهتزاز اللمس
		var at: Object = JavaClassWrapper.wrap("android.os.VibrationAttributes")
		if at != null:
			_use = at.createForUsage(19)
	if _fx != null and JavaClassWrapper.get_exception() == null:
		_vib = v


## «14 (SDK 34 build ...)» -> 34
func _sdk() -> int:
	return int(OS.get_version_alias().get_slice("SDK ", 1).get_slice(" ", 0)) if "SDK " in OS.get_version_alias() else 0
