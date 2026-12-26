extends Node
## الإعلانات بمكافأة (AdMob) عبر إضافة أندرويد الصغيرة CrazyAds (ci/android). كل إعلان مناسب للجميع (G) وبلا تتبع شخصي.
## على غير أندرويد لا توجد إعلانات؛ fake للاختبارات فقط.

signal closed(ok: bool)      # أُغلق الإعلان: ok = شوهد كاملًا

## الإعلان الحقيقي في نسخة المتجر وحدها (ميزة store في إعداد التصدير). النسخ المباشرة والمحاكي بإعلانات Google التجريبية.
const UNIT_STORE := "ca-app-pub-2543802268630336/7484596431"
const UNIT_TEST := "ca-app-pub-3940256099942544/5224354917"

var fake := false
var busy := false
var _p: Object = null
var _want := false
var _wait := 0.0
var _earned := false
var _reward := Callable()      # تُمنح هنا لا في الشاشة: قد تُغلق الشاشة أو يُعاد بناؤها والإعلان مفتوح


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if Engine.has_singleton("CrazyAds"):
		_p = Engine.get_singleton("CrazyAds")
		_p.connect("loaded", _on_loaded)
		_p.connect("failed", _on_failed)
		_p.connect("earned", func(): _earned = true)
		_p.connect("dismissed", _on_dismissed)


func supported() -> bool:
	return _p != null or fake


func ready_now() -> bool:
	return fake or _p != null and _p.isReady()


## يُستدعى عند فتح شاشة فيها زر إعلان: لا اتصال قبل ذلك، فيبقى تشغيل اللعبة خفيفًا.
func warm() -> void:
	if _p and not ready_now():
		_p.load(UNIT_STORE if OS.has_feature("store") else UNIT_TEST)


## يعرض إعلانًا (ينتظر تحميله حتى 12 ثانية) ثم يمنح reward (دالة ثابتة) ويطلق closed.
func watch(reward := Callable()) -> void:
	if busy:
		return
	busy = true
	_reward = reward
	_earned = false
	if fake:
		_finish.call_deferred(true)
	elif _p == null:
		_finish.call_deferred(false)
	elif _p.isReady():
		_show()
	else:
		_want = true
		_wait = 12.0
		set_process(true)
		_p.load(UNIT_STORE if OS.has_feature("store") else UNIT_TEST)


func _show() -> void:
	_want = false
	set_process(false)
	AudioServer.set_bus_mute(0, true)
	_calm(true)
	# إطاران بلا رسم قبل فتح الإعلان: رسم اللعبة كان يزاحم فتحه على معالج الرسوم، فتقول الهواتف الضعيفة «التطبيق لا يستجيب»
	await get_tree().create_timer(0.12, true, false, true).timeout
	if busy:
		_p.show()


## أثناء الإعلان لا ترسم اللعبة ولا تحسب شيئًا يُذكر.
func _calm(on: bool) -> void:
	RenderingServer.render_loop_enabled = not on
	if on:
		_fps = Engine.max_fps
		Engine.max_fps = 15
	else:
		Engine.max_fps = _fps


var _fps := 0


## شبكة أمان: عاد اللاعب إلى اللعبة ولم تصل إشارة الإغلاق.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and busy and not RenderingServer.render_loop_enabled:
		_calm(false)
		await get_tree().create_timer(2.5, true, false, true).timeout
		if busy and not _want:
			_finish(_earned)


func _process(d: float) -> void:
	_wait -= d
	if _want and _wait <= 0.0:
		_finish(false)


func _on_loaded() -> void:
	if _want:
		_show()


func _on_failed(_code: int) -> void:
	if busy:
		_finish(false)


func _on_dismissed() -> void:
	if not busy:
		return
	await get_tree().create_timer(0.25).timeout      # قد تصل المكافأة بعد الإغلاق بلحظة
	_finish(_earned)
	warm()


func _finish(ok: bool) -> void:
	_want = false
	set_process(false)
	AudioServer.set_bus_mute(0, false)
	if not RenderingServer.render_loop_enabled:
		_calm(false)
	busy = false
	if ok and _reward.is_valid():
		_reward.call()
	_reward = Callable()
	closed.emit(ok)
