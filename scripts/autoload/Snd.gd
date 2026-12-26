extends Node
## الصوت: موسيقى بتلاشٍ متقاطع + مؤثرات. الموسيقى من tools/audio/make_audio.py، والمؤثرات والأصوات تسجيلات حقيقية حرة (assets/audio/LICENSES.md).

const DIR := "res://assets/audio/"
const LOOPS := ["menu", "race", "snow", "volcano", "city", "desert", "forest"]
const MUSIC_DB := -7.0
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
	for n in ["beep", "bees", "boing", "boost", "cheer", "coin", "crate", "fall", "fire", "firework", "go", "hurt", "ice", "jump", "land", "magic", "meteor", "near", "punch", "rail", "rankdown", "rankup", "rocket", "rumble", "shield", "splash", "squawk", "stomp", "swing", "throw", "thunder", "warp", "zap"]:
		_stream("s_" + n)


func _stream(n: String) -> AudioStream:
	if not _cache.has(n):
		var s: AudioStream = load(DIR + n + ".ogg") if ResourceLoader.exists(DIR + n + ".ogg") else null
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = n in LOOPS
		_cache[n] = s
	return _cache[n]


func music(n: String, fade := 0.6, from := 0.0) -> void:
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
	p.volume_db = MUSIC_DB if fade < 0.2 or n not in LOOPS else -30.0
	p.play(from)
	if p.volume_db < MUSIC_DB:
		create_tween().tween_property(p, "volume_db", MUSIC_DB, fade)


func stop_music(fade := 0.5) -> void:
	music("", fade)


## تسريع خفيف في آخر السباق.
func music_pitch(v: float) -> void:
	_music[_cur].pitch_scale = v


var _voices: Array[AudioStreamPlayer] = []
var _vi := 0
var _v_last := {}
const VOICE_KINDS := ["laugh", "punch", "hurt", "fall", "win", "hi", "jump"]


## صوت الشخصية (tools/audio/build_real.py): هتاف قصير بلا كلمات. لا تتكلم الشخصية فوق نفسها إلا إن سقطت.
func voice(id: String, kind: String, db := 0.0, gap := 450) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_v_last.get(id, -9999)) < gap and kind != "fall":
		return false
	var s := _voice_stream(id, kind)
	if s == null:
		return false
	_v_last[id] = now
	var p := _voices[_vi]
	_vi = (_vi + 1) % _voices.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = randf_range(0.96, 1.05)
	p.play()
	return true


func _voice_stream(id: String, kind: String) -> AudioStream:
	var k := "voice/%s_%s" % [id, kind]
	if not _cache.has(k):
		_cache[k] = load(DIR + k + ".ogg") if ResourceLoader.exists(DIR + k + ".ogg") else null
	return _cache[k]


func preload_voices(ids: Array) -> void:
	for id in ids:
		for k in VOICE_KINDS:
			_voice_stream(id, k)


func sfx(n: String, db := 0.0, pitch := 1.0, vary := 0.05) -> void:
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
	p.volume_db = minf(db + 3.0, maxf(db, -1.0))      # التسجيلات الحقيقية أهدأ من المولّدة، والقوي يبقى كما هو
	p.pitch_scale = pitch * randf_range(1.0 - vary, 1.0 + vary)
	p.play()
