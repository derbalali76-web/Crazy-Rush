extends Node
## اللعب مع الأصدقاء: على الشبكة المحلية (واي فاي أو نقطة اتصال هاتف) بلا خادم، أو عبر الإنترنت برمز من خمسة أرقام (RoomPeer).
## هاتف واحد يستضيف الغرفة، والبقية يعثرون عليها تلقائيًا بنداء UDP، ثم يتصلون به مباشرة (ENet).
## كل هاتف يحاكي متسابقه، والمضيف يحاكي منافسي الحاسوب أيضًا. القرار في الغرفة للمضيف وحده.

signal rooms_changed                       # نتائج البحث
signal room_changed                        # لاعبو الغرفة أو خياراتها
signal joined
signal closed(reason: String)              # انتهت الغرفة أو تعذّر الدخول (نص عربي = مفتاح Loc)
signal race_starting(cfg: Dictionary)
signal go(at: float)                       # لحظة الانطلاق بساعة المضيف
signal racer_left(slot: int, who: String)  # غادر لاعب أثناء السباق
signal host_lost                           # غادر المضيف أثناء السباق
signal bots_free                           # عاد المضيف إلى الغرفة قبل غيره: منافسو الحاسوب صاروا محليين
signal race_ev(slot: int, ev: Array)
signal race_state(slot: int, st: PackedFloat32Array)

const PORT := 42424
const FIND_PORT := 42425
const PROTO := 6                 # يزيد كلما تغيّر شكل الرسائل
const MAX := 6                  # أكبر غرفة؛ صاحبها يختار 4 أو 6 (opts.max)
const ROOM_TTL := 6.0
const JOIN_WAIT := 6.0
const WEB_WAIT := 14.0          # الدخول عبر الإنترنت أبطأ (أول اتصال آمن)
const WEB_LOST := 9.0           # أثناء السباق: من صمت هذه المدة انقطع
const LOAD_WAIT := 60.0
const LEAD := 5.2                # من اكتمال التحميل إلى «انطلق!»: التفاف الكاميرا ثم العد

const WEB_FAIL := "تعذّر الاتصال: تأكد من الإنترنت أو حاول لاحقًا"

enum { OFF, JOINING, ROOM, LOADING, RACE }

var phase := OFF
var hosting := false
var web := false                # غرفة إنترنت
var code := ""                  # رمزها
var players := {}                # رقم الجهاز -> {name, char, costume, trail, emote, at}   at: room | pick | race
var opts := {"track": "waterfalls", "level": 1, "bots": true, "pace": 2, "laps": 1, "max": 4, "elim": false}
var cfg := {}                    # السباق الجاري
var rooms := {}                  # عنوان -> بيانات غرفة ظهرت في البحث
var me := {}
var rtt := 0.0

var _find: PacketPeerUDP         # المضيف: يستمع للنداء. المنضم: ينادي
var _finding := false
var _probe_t := 0.0
var _sweep: Array = []           # عناوين ينادي عليها واحدًا واحدًا (حين يحجب الراوتر النداء العام)
var _sweep_n := 0
var _sweep_t := 0.0
var _off := 0.0                  # فرق ساعتي عن ساعة المضيف
var _off_goal := 0.0
var _pings: Array = []
var _ping_t := 0.0
var _join_t := 0.0
var _loaded := {}
var _load_t := 0.0
var _kick_msg := ""
var _why := ""
var _web_t := -99.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer)
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func():
		_fail({"none": "لا توجد غرفة بهذا الرمز", "full": "الغرفة ممتلئة"}.get(_why, WEB_FAIL) if web else "تعذّر الاتصال بالغرفة"))
	multiplayer.server_disconnected.connect(_on_host_gone)


func on() -> bool:
	return phase != OFF and phase != JOINING


func my_id() -> int:
	return multiplayer.get_unique_id() if on() else 1


# ------------------------------------------------------------------ عناوين الشبكة المحلية
## [{name, ip}] للشبكات المحلية فقط (واي فاي أو نقطة اتصال)، بلا بيانات الهاتف.
static func nets() -> Array:
	var out := []
	for f in IP.get_local_interfaces():
		var n := str(f.name).to_lower()
		var skip := false
		for bad in ["lo", "rmnet", "ccmni", "pdp", "dummy", "tun", "ppp", "clat", "v4-"]:
			if n == bad or (bad != "lo" and n.begins_with(bad)):
				skip = true
		if skip:
			continue
		for a in f.addresses:
			if is_private(str(a)):
				out.append({"name": n, "ip": str(a)})
	return out


static func is_private(ip: String) -> bool:
	var p := ip.split(".")
	if p.size() != 4 or not ip.is_valid_ip_address():
		return false
	var b := int(p[1])
	return p[0] == "10" or (p[0] == "192" and b == 168) or (p[0] == "172" and b >= 16 and b <= 31)


# ------------------------------------------------------------------ إنشاء غرفة
func host() -> bool:
	leave()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, MAX - 1) != OK:
		return false
	multiplayer.multiplayer_peer = p
	_open_host()
	_find = PacketPeerUDP.new()
	_find.set_broadcast_enabled(true)      # على أندرويد: يسمح للهاتف باستقبال النداء العام
	if _find.bind(FIND_PORT) != OK:
		push_warning("Net: discovery port busy")
	room_changed.emit()
	return true


func _open_host() -> void:
	hosting = true
	phase = ROOM
	_off = 0.0
	_off_goal = 0.0
	rtt = 0.0
	_fill_me()
	players = {1: me.duplicate()}
	opts = {"track": Settings.track, "level": Settings.difficulty, "bots": true, "pace": Settings.pace, "laps": Settings.laps, "max": Settings.room_max, "elim": Settings.elim}


# ------------------------------------------------------------------ غرفة عبر الإنترنت
func host_web() -> bool:
	return _open_web("/new", true)


func join_web(c: String) -> bool:
	if not _open_web("/join/" + c, false):
		return false
	code = c
	return true


func _open_web(path: String, as_host: bool) -> bool:
	leave()
	var p := RoomPeer.new()
	if not p.open(path, as_host):
		return false
	web = true
	_why = ""
	phase = JOINING
	_join_t = WEB_WAIT
	_fill_me()
	p.ready_code.connect(func(c: String):
		_open_host()
		code = c
		joined.emit()
		room_changed.emit())
	p.refused.connect(func(why: String): _why = why)
	multiplayer.multiplayer_peer = p
	return true


func send_rate() -> float:
	return 1.0 / 15.0 if web else 1.0 / 30.0


## من انقطع بلا وداع أثناء السباق (نفق، بطارية): المضيف يخرجه، والضيف يكمل وحده إن صمت المضيف.
func _watch_web() -> void:
	var p := multiplayer.multiplayer_peer as RoomPeer
	if p == null or phase != RACE and phase != LOADING:
		_web_t = -99.0
		return
	var t := RoomPeer._now()
	if t - _web_t > 1.5:      # هاتفي أنا توقف (مكالمة أو تطبيق آخر): لا نحاسب الآخرين على صمتي
		for q in p.heard:
			p.heard[q] = t
	_web_t = t
	var lost := WEB_LOST if phase == RACE else 25.0      # هاتف ضعيف قد يصمت وهو يحمّل الحلبة
	if hosting:
		for q in p.heard.keys():
			if t - float(p.heard[q]) > lost and players.has(q) and players[q].at == "race":
				p.disconnect_peer(q)
	elif t - float(p.heard.get(1, t)) > lost:
		_on_host_gone()


func _fill_me() -> void:
	var c := Settings.selected_character
	me = {"name": clean_name(Settings.player_name), "char": c, "costume": Rewards.worn(c), "trail": Rewards.equipped("trail"), "emote": Rewards.equipped("emote"), "at": "room", "slow": Settings.slow, "lb": Leader.id}


static func clean_name(v: Variant) -> String:
	var out := ""
	for ch in str(v).strip_edges().left(12):
		if ch.unicode_at(0) >= 32 and not ch in "[]{}<>\\":
			out += ch
	return out if out != "" else "?"


# ------------------------------------------------------------------ البحث عن غرف
func search(on_: bool) -> void:
	if hosting:
		return
	_finding = on_
	if not on_:
		if _find:
			_find.close()
			_find = null
		return
	rooms.clear()
	_find = PacketPeerUDP.new()
	_find.set_broadcast_enabled(true)
	_find.bind(0)
	_probe_t = 0.0
	_sweep_t = 0.0
	_sweep_n = 0
	_sweep.clear()
	rooms_changed.emit()


func _probe(ip: String) -> void:
	if _find.set_dest_address(ip, FIND_PORT) == OK:
		_find.put_packet(("CRAZYRUSH?%d" % PROTO).to_utf8_buffer())


func _tick_search(delta: float) -> void:
	_probe_t -= delta
	if _probe_t <= 0.0:
		_probe_t = 1.0
		_probe("255.255.255.255")
		for n in nets():
			_probe(str(n.ip).get_basename() + ".255")
		for ip in rooms.keys():
			_probe(ip)
	_sweep_t -= delta
	if _sweep_t <= 0.0:
		_sweep_n += 1
		_sweep_t = 4.0 if _sweep_n < 4 else 10.0
		_sweep.clear()
		for n in nets():
			var base := str(n.ip).get_basename()
			for k in range(1, 255):
				var ip := "%s.%d" % [base, k]
				if ip != str(n.ip):
					_sweep.append(ip)
	for k in range(mini(12, _sweep.size())):
		_probe(_sweep.pop_back())
	while _find.get_available_packet_count() > 0:
		var raw := _find.get_packet()
		var ip := _find.get_packet_ip()
		if raw.size() > 600:
			continue
		var d: Variant = JSON.parse_string(raw.get_string_from_utf8())
		if d is Dictionary and int(d.get("cr", 0)) == 1:
			rooms[ip] = {"ip": ip, "v": int(d.get("v", 0)), "name": clean_name(d.get("name", "")), "n": clampi(int(d.get("n", 1)), 1, MAX), "m": clampi(int(d.get("m", 4)), 2, MAX), "busy": bool(d.get("busy", false)), "char": _good_char(str(d.get("char", ""))), "track": str(d.get("track", "")), "t": Time.get_ticks_msec()}
			rooms_changed.emit()
	for ip in rooms.keys():
		if Time.get_ticks_msec() - int(rooms[ip].t) > ROOM_TTL * 1000.0:
			rooms.erase(ip)
			rooms_changed.emit()


func _answer() -> void:
	while _find and _find.get_available_packet_count() > 0:
		var raw := _find.get_packet()
		var ip := _find.get_packet_ip()
		var port := _find.get_packet_port()
		if raw.size() > 40 or not raw.get_string_from_utf8().begins_with("CRAZYRUSH?"):
			continue
		var h: Dictionary = players.get(1, me)
		if _find.set_dest_address(ip, port) == OK:
			_find.put_packet(JSON.stringify({"cr": 1, "v": PROTO, "name": h.name, "char": h.char, "n": players.size(), "m": seats(), "busy": racing(), "track": opts.track}).to_utf8_buffer())


# ------------------------------------------------------------------ الدخول والخروج
func join(ip: String) -> bool:
	leave()
	var p := ENetMultiplayerPeer.new()
	if p.create_client(ip, PORT) != OK:
		return false
	multiplayer.multiplayer_peer = p
	phase = JOINING
	_join_t = JOIN_WAIT
	_fill_me()
	return true


func leave() -> void:
	search(false)
	if _find:
		_find.close()
		_find = null
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer or multiplayer.multiplayer_peer is RoomPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	phase = OFF
	hosting = false
	web = false
	code = ""
	players = {}
	cfg = {}
	_loaded.clear()
	_pings.clear()
	_kick_msg = ""


func _fail(why: String) -> void:
	if phase == OFF:
		return
	leave()
	closed.emit(why)


func _on_connected() -> void:
	_steady(1)
	_hello.rpc_id(1, PROTO, me)


func _on_peer(id: int) -> void:
	if hosting:
		_steady(id)


## من اختفى فجأة: أثناء السباق يُستبدل خلال ثوانٍ، وفي الغرفة نصبر عليه (قد يخرج ليشغّل نقطة الاتصال ثم يعود).
func _steady(id: int) -> void:
	if web or not multiplayer.get_peers().has(id):
		return
	var p := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
	if p:
		if phase == LOADING or phase == RACE:
			p.set_timeout(16, 5000, 9000)
		else:
			p.set_timeout(32, 20000, 30000)


func _steady_all() -> void:
	if hosting:
		for q in players:
			if q != 1:
				_steady(q)
	elif on():
		_steady(1)


func _on_peer_gone(id: int) -> void:
	if not hosting or not players.has(id):
		return
	var who: String = players[id].name
	players.erase(id)
	_loaded.erase(id)
	if phase == LOADING or phase == RACE:
		for i in range(cfg.slots.size()):
			if int(cfg.slots[i].peer) == id:
				_racer_gone.rpc(i, who)
	_share()
	_check_loaded()


@rpc("authority", "call_local", "reliable")
func _racer_gone(slot: int, who: String) -> void:
	if cfg.is_empty() or slot < 0 or slot >= cfg.slots.size():
		return
	cfg.slots[slot].peer = 1
	cfg.slots[slot].bot = true
	racer_left.emit(slot, who)


func _on_host_gone() -> void:
	var was := phase
	var msg := _kick_msg if _kick_msg != "" else "انقطع الاتصال بالإنترنت" if web and hosting else "غادر صاحب الغرفة"
	leave()
	if was == LOADING or was == RACE:
		host_lost.emit()
	else:
		closed.emit(msg)


# ------------------------------------------------------------------ الغرفة
@rpc("any_peer", "call_remote", "reliable")
func _hello(v: int, d: Dictionary) -> void:
	if not hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	var no := ""
	if v != PROTO:
		no = "حدّثا اللعبة إلى النسخة نفسها"
	elif racing():
		no = "الغرفة في سباق الآن، حاول بعد قليل"
	elif players.size() >= seats():
		no = "الغرفة ممتلئة"
	if no != "":
		_sorry.rpc_id(id, no)
		get_tree().create_timer(0.5).timeout.connect(func():
			if hosting and multiplayer.get_peers().has(id):
				multiplayer.multiplayer_peer.disconnect_peer(id))
		return
	players[id] = _clean(d, id)
	_share()


@rpc("authority", "call_remote", "reliable")
func _sorry(why: String) -> void:
	_kick_msg = why
	_fail(why)


static func _good_char(c: String) -> String:
	return c if Characters.is_playable(c) else Characters.DEFAULT


## بيانات اللاعب كما أرسلها جهازه بعد تصحيحها، بشخصية لا يشاركه فيها أحد.
func _clean(d: Dictionary, id: int) -> Dictionary:
	var c := _good_char(str(d.get("char", "")))
	var k := clampi(int(d.get("costume", 0)), 0, Rewards.COSTUMES_N)
	if owner_of(c, id) != 0:
		k = 0
		for q in Characters.ROSTER:
			if Characters.is_playable(q) and owner_of(q, id) == 0:
				c = q
				break
	return {"name": clean_name(d.get("name", "")), "char": c, "costume": k, "trail": clampi(int(d.get("trail", 0)), 0, Extras.TRAILS.size() - 1), "emote": clampi(int(d.get("emote", 0)), 0, Extras.EMOTES.size() - 1), "at": "pick" if d.get("at", "") == "pick" else "race" if d.get("at", "") == "race" else "room", "slow": bool(d.get("slow", false)), "lb": Leader.good_id(str(d.get("lb", "")))}


## من اختار هذه الشخصية غير الجهاز id (0 = لا أحد).
func owner_of(c: String, id := 0) -> int:
	for q in players:
		if q != id and players[q].char == c:
			return q
	return 0


func _share() -> void:
	if hosting:
		_room.rpc(players, opts)
		room_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _room(p: Dictionary, o: Dictionary) -> void:
	players = p
	opts = o
	var first := phase == JOINING
	if first:
		phase = ROOM
	var mine: Dictionary = players.get(multiplayer.get_unique_id(), {})
	if not mine.is_empty() and mine.char != me.char:      # أعطاه المضيف شخصية أخرى لأن شخصيته مأخوذة
		me.char = mine.char
		me.costume = Rewards.worn(mine.char)
		_me.rpc_id(1, me)
	if first:
		joined.emit()
	room_changed.emit()


## يغيّر بياناتي (شخصية، زي، مكان) ويبلّغ المضيف.
func update_me(d: Dictionary) -> void:
	me.merge(d, true)
	if not on():
		return
	if hosting:
		players[1] = _clean(me, 1)
		me.char = players[1].char
		_share()
	else:
		_me.rpc_id(1, me)


@rpc("any_peer", "call_remote", "reliable")
func _me(d: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and players.has(id):
		var was: String = players[id].char
		var n := _clean(d, id)
		if n.char != str(d.get("char", "")):      # سبقه غيره إليها: يبقى على شخصيته
			n.char = was
			n.costume = players[id].costume
		players[id] = n
		_share()


func seats() -> int:
	return clampi(int(opts.get("max", 4)), 2, MAX)


## كم متسابقًا سيكون في السباق.
func racers_n() -> int:
	return seats() if opts.bots else players.size()


func set_opt(k: String, v: Variant) -> void:
	if hosting and k == "max" and int(v) < players.size():
		return
	if hosting:
		opts[k] = v
		_share()


func racing() -> bool:
	if phase == LOADING or phase == RACE:
		return true
	for q in players:
		if players[q].at == "race":
			return true
	return false


## من لم يعد إلى الغرفة بعد (أسماء).
func away() -> Array:
	var out := []
	for q in players:
		if players[q].at != "room":
			out.append(players[q].name)
	return out


func can_start() -> bool:
	return hosting and phase == ROOM and away().is_empty() and (bool(opts.bots) or players.size() > (2 if opts.get("elim", false) else 1))


# ------------------------------------------------------------------ بدء السباق
func start() -> void:
	if not can_start():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var slots := []
	var used := []
	for q in players:
		var p: Dictionary = players[q]
		slots.append({"peer": q, "bot": false, "name": p.name, "char": p.char, "costume": p.costume, "trail": p.trail, "emote": p.emote})
		used.append(p.char)
	if opts.bots:
		var pool: Array = Characters.ROSTER.filter(func(c): return Characters.is_playable(c) and not used.has(c))
		while slots.size() < seats():
			var c: String = pool.pop_at(rng.randi() % pool.size())
			slots.append({"peer": 1, "bot": true, "name": "", "char": c, "costume": rng.randi_range(1, Rewards.COSTUMES_N) if rng.randf() < 0.35 else 0, "trail": 0, "emote": 0})
	for i in range(slots.size() - 1, 0, -1):      # خانات الانطلاق عشوائية
		var j := rng.randi_range(0, i)
		var tmp = slots[i]
		slots[i] = slots[j]
		slots[j] = tmp
	for q in players:
		players[q].at = "race"
	me.at = "race"
	_loaded.clear()
	_load_t = LOAD_WAIT
	_share()
	_begin.rpc({"seed": rng.randi() & 0x7fffffff, "gold": rng.randi() & 0xffff, "track": opts.track, "level": opts.level, "pace": opts.pace, "laps": opts.laps, "elim": bool(opts.get("elim", false)) and slots.size() > 2, "slots": slots})


@rpc("authority", "call_local", "reliable")
func _begin(c: Dictionary) -> void:
	cfg = c
	cfg["me"] = my_slot()
	me.at = "race"
	phase = LOADING
	if not hosting:      # رسالة «أنا في الغرفة» قد تصل المضيف بعد بدء السباق
		_me.rpc_id(1, me)
	_steady_all()
	Leader.meet(players)
	race_starting.emit(cfg)


func my_slot() -> int:
	for i in range(cfg.get("slots", []).size()):
		if int(cfg.slots[i].peer) == my_id() and not cfg.slots[i].bot:
			return i
	return 0


## هذا الجهاز جهّز الحلبة.
func loaded() -> void:
	if hosting:
		_loaded[1] = true
		_check_loaded()
	elif on():
		_ready_to_run.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _ready_to_run() -> void:
	if hosting:
		_loaded[multiplayer.get_remote_sender_id()] = true
		_check_loaded()


func _check_loaded() -> void:
	if not hosting or phase != LOADING:
		return
	for q in players:
		if not _loaded.has(q):
			return
	_go.rpc(clock() + LEAD)


@rpc("authority", "call_local", "reliable")
func _go(at: float) -> void:
	phase = RACE
	go.emit(at)


## العودة إلى الغرفة بعد السباق.
func back_to_room() -> void:
	if not on():
		return
	if hosting:
		_free_bots.rpc()
	phase = ROOM
	cfg = {}
	_steady_all()
	update_me({"at": "room"})


@rpc("authority", "call_remote", "reliable")
func _free_bots() -> void:
	bots_free.emit()


# ------------------------------------------------------------------ أثناء السباق
func send_ev(slot: int, ev: Array, to_slot := -1) -> void:
	if not on() or cfg.is_empty():
		return
	if to_slot < 0:
		_ev.rpc(slot, ev)
	else:
		var p := int(cfg.slots[to_slot].peer)
		if p != my_id():
			_ev.rpc_id(p, slot, ev)


@rpc("any_peer", "call_remote", "reliable", 1)
func _ev(slot: int, ev: Array) -> void:
	if _owns(multiplayer.get_remote_sender_id(), slot) and not ev.is_empty():
		race_ev.emit(slot, ev)


func send_state(slot: int, st: PackedFloat32Array) -> void:
	if on() and not cfg.is_empty():
		_st.rpc(slot, st)


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _st(slot: int, st: PackedFloat32Array) -> void:
	if _owns(multiplayer.get_remote_sender_id(), slot):
		race_state.emit(slot, st)


func _owns(peer: int, slot: int) -> bool:
	return not cfg.is_empty() and slot >= 0 and slot < cfg.slots.size() and int(cfg.slots[slot].peer) == peer


# ------------------------------------------------------------------ ساعة مشتركة
func clock() -> float:
	return _now() + _off


var fake_now := Callable()       # للتصوير فقط: ساعة تتبع إطارات الفيديو


func _now() -> float:
	return fake_now.call() if fake_now.is_valid() else Time.get_ticks_usec() / 1000000.0


@rpc("any_peer", "call_remote", "unreliable")
func _ping(t: float) -> void:
	if hosting:
		_pong.rpc_id(multiplayer.get_remote_sender_id(), t, clock())


@rpc("authority", "call_remote", "unreliable")
func _pong(t: float, host_t: float) -> void:
	var now := _now()
	var trip := now - t
	_pings.append([trip, host_t + trip * 0.5 - now])
	if _pings.size() > 24:
		_pings.pop_front()
	var best: Array = _pings[0]
	for p in _pings:      # أسرع رد هو أدقها
		if p[0] < best[0]:
			best = p
	rtt = lerpf(rtt, trip, 0.2) if rtt > 0.0 else trip
	_off_goal = best[1]
	if _pings.size() < 4 or absf(_off_goal - _off) > 0.5:
		_off = _off_goal


func _process(delta: float) -> void:
	if web:
		_watch_web()
	if hosting:
		_answer()
		if phase == LOADING:
			_load_t -= delta
			if _load_t <= 0.0:      # هاتف لا يجهز: يكمل الباقون بدونه
				_load_t = 5.0
				for q in players.keys():
					if not _loaded.has(q) and q != 1:
						multiplayer.multiplayer_peer.disconnect_peer(q)
	elif _finding and _find:
		_tick_search(delta)
	if phase == JOINING:
		_join_t -= delta
		if _join_t <= 0.0:
			_fail(WEB_FAIL if web else "تعذّر الاتصال بالغرفة")
	elif on() and not hosting:
		_off += clampf(_off_goal - _off, -0.02 * delta, 0.02 * delta)      # تصحيح لا يُلاحظ
		_ping_t -= delta
		if _ping_t <= 0.0:
			_ping_t = 0.12 if _pings.size() < 10 else 0.6 if not web else 15.0 if phase == ROOM else 1.0      # الغرفة تنام بين الرسائل
			_ping.rpc_id(1, _now())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		leave()
