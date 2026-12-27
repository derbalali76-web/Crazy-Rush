extends Node
## الصوت: موسيقى بتلاشٍ متقاطع + مؤثرات. كل صوت هنا اختاره علي بأذنه (tools/audio/build_picked.py)، وما لم يختره لا صوت له.

const DIR := "res://assets/audio/"
const LOOPS := ["race", "quest", "go"]
## الموسيقى الثلاث المختارة موزعة على القائمة والمسارات.
const MUSIC := {"menu": "quest", "race": "race", "snow": "quest", "volcano": "go", "city": "go", "desert": "race", "forest": "quest"}
## حدث ← الصوت المختار له. الحدث غير المذكور صامت عمدًا.
const SFX := {"click": "click", "card": "click", "beep": "click", "coin": "coin", "count": "coin", "gift": "gift", "go": "gift", "magic": "gift", "rankup": "gift", "shield": "gift",
	"punch": "punch", "crate": "punch", "stomp": "punch", "meteor": "punch", "hurt": "hit", "boing": "hit", "rail": "hit", "jump": "jump", "swing": "jump", "throw": "jump",
	"fall": "fall", "boost": "boost", "rocket": "boost", "warp": "boost", "cheer": "cheer"}
## ضحكة كل شخصية وأول صوت ألم لها. أصوات الألم الثلاثة تتناوب بعده: كان اللاعب يسمع صوتًا واحدًا دائمًا.
const VOICE := {"fox": [4, 1], "zain": [1, 1], "ziko": [5, 2], "bombo": [4, 2], "robo": [6, 3], "lulu": [1, 1], "sosu": [3, 1], "dino": [6, 3], "bibo": [2, 1], "batboot": [2, 2], "kung": [5, 3], "arthur": [6, 2]}
const MUSIC_DB := -7.0
const MUSIC_TRIM := {"quest": -5.5, "go": -2.6}      # حتى تتساوى الثلاث في الجهارة
const POOL := 10

var _music: Array[AudioStreamPlayer] = []
var _cur := 0
var _track := ""
var _pool: Array[AudioStreamPlayer] = []
var _pi := 0
var _cache := {}
var _last := {}
var _duck := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "SFX"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i in range(2):
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		add_child(p)
		_music.append(p)
	for i in range(POOL):
		var q := AudioStreamPlayer.new()
		q.bus = "SFX"
		add_child(q)
		_pool.append(q)
	for i in range(4):
		var v := AudioStreamPlayer.new()
		v.bus = "SFX"
		add_child(v)
		_voices.append(v)
	apply_volumes()
	# نقرة لكل زر في أي شاشة
	get_tree().node_added.connect(func(n: Node):
		if n is BaseButton:
			(n as BaseButton).pressed.connect(func(): sfx("click", -8.0)))


func apply_volumes() -> void:
	_set_bus("Music", Settings.music_volume * (0.35 if _duck else 1.0))
	_set_bus("SFX", Settings.sfx_volume)


func _set_bus(n: String, v: float) -> void:
	var i := AudioServer.get_bus_index(n)
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


## خفض الموسيقى أثناء الإيقاف المؤقت.
func duck(on: bool) -> void:
	_duck = on
	apply_volumes()


## كل المؤثرات تُحمَّل أثناء شاشة التحميل، فلا يتوقف إطار عند أول استعمال لأي صوت.
func preload_sfx() -> void:
	for n in SFX.values():
		_stream("s_" + n)


func _stream(n: String) -> AudioStream:
	if not _cache.has(n):
		var s: AudioStream = load(DIR + n + ".ogg") if ResourceLoader.exists(DIR + n + ".ogg") else null
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = n in LOOPS
		_cache[n] = s
	return _cache[n]


func music(n: String, fade := 0.6, from := 0.0) -> void:
	n = MUSIC.get(n, n)
	if n == _track and _music[_cur].playing and from <= 0.0:
		return
	_track = n
	var old := _music[_cur]
	_cur = 1 - _cur
	var p := _music[_cur]
	if old.playing:
		var t := create_tween()
		t.tween_property(old, "volume_db", -50.0, maxf(fade, 0.05))
		t.tween_callback(old.stop)
	if n == "":
		return
	p.stream = _stream(n)
	if p.stream == null:
		return
	p.pitch_scale = 1.0
	var full: float = MUSIC_DB + float(MUSIC_TRIM.get(n, 0.0))
	p.volume_db = full if fade < 0.2 or n not in LOOPS else -30.0
	p.play(from)
	if p.volume_db < full:
		create_tween().tween_property(p, "volume_db", full, fade)


func stop_music(fade := 0.5) -> void:
	music("", fade)


## تسريع خفيف في آخر السباق.
func music_pitch(v: float) -> void:
	_music[_cur].pitch_scale = v


var _voices: Array[AudioStreamPlayer] = []
var _vi := 0
var _v_last := {}
var _ow := {}                     # الشخصية -> آخر صوت ألم
const OW_N := 3
const VOICE_KINDS := ["laugh", "hurt", "win"]


## صوت الشخصية: ضحك وألم وفرح فقط. لا تتكلم الشخصية فوق نفسها.
func voice(id: String, kind: String, db := 0.0, gap := 450) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_v_last.get(id, -9999)) < gap:
		return false
	var s := _voice_stream(id, kind)
	if s == null:
		return false
	_v_last[id] = now
	if kind == "hurt":
		_ow[id] = ow_of(id) % OW_N + 1
	var p := _voices[_vi]
	_vi = (_vi + 1) % _voices.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = 1.0
	p.play()
	return true


## صوت الألم القادم للشخصية (1..3).
func ow_of(id: String) -> int:
	return int(_ow.get(id, VOICE.get(id, [4, 1])[1]))


func _voice_stream(id: String, kind: String) -> AudioStream:
	var v: Array = VOICE.get(id, [4, 1])
	var k := "voice/win" if kind == "win" else "voice/laugh%d" % v[0] if kind == "laugh" else "voice/ow%d" % ow_of(id) if kind == "hurt" else ""
	if k == "":
		return null
	if not _cache.has(k):
		_cache[k] = load(DIR + k + ".ogg") if ResourceLoader.exists(DIR + k + ".ogg") else null
	return _cache[k]


func preload_voices(ids: Array) -> void:
	for id in ids:
		for k in VOICE_KINDS:
			_voice_stream(id, k)
	for k in range(1, OW_N + 1):
		var n := "voice/ow%d" % k
		if not _cache.has(n):
			_cache[n] = load(DIR + n + ".ogg")


func sfx(e: String, db := 0.0, pitch := 1.0, _vary := 0.0) -> void:
	if not SFX.has(e):
		return
	var n: String = SFX[e]
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, -1000)) < 40:   # لا تتراكم النسخ نفسها في اللحظة ذاتها
		return
	_last[n] = now
	var s := _stream("s_" + n)
	if s == null:
		return
	var p := _pool[_pi]
	_pi = (_pi + 1) % POOL
	p.stream = s
	p.volume_db = minf(db + 3.0, maxf(db, -1.0))
	p.pitch_scale = clampf(pitch, 0.94, 1.08)      # يبقى الصوت كما اختير
	p.play()
