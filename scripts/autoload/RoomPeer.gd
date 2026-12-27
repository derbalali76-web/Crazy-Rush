class_name RoomPeer
extends MultiplayerPeerExtension
## ناقل غرف الإنترنت: وصلة WebSocket إلى الغرفة (tools/rooms-server) تحمل رسائل Net نفسها.
## كل ما يُرسل في إطار واحد يُجمع في رسالة واحدة: الخطة المجانية تُحاسب على عدد الرسائل.

signal ready_code(code: String)
signal refused(why: String)          # none | full | net

const URL := "wss://crazy-rush-rooms.derbalali76.workers.dev"
static var url := URL                 # الاختبار المحلي يغيّره

var heard := {}                       # رقم الجهاز -> آخر لحظة وصل منه شيء (ثوانٍ)
var _ws := WebSocketPeer.new()
var _status := CONNECTION_CONNECTING
var _id := 0
var _host := false
var _peers := {}
var _in: Array = []                   # [مرسل، بيانات]
var _out: Array = []                  # [أهداف (فارغ = الكل)، بيانات]
var _target := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _channel := 0
var _refuse := false


func open(path: String, host: bool) -> bool:
	_host = host
	_ws.inbound_buffer_size = 1 << 18
	_ws.outbound_buffer_size = 1 << 17
	_ws.max_queued_packets = 4096
	return _ws.connect_to_url(url + path) == OK


func send_pending() -> void:
	if _out.is_empty() or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var b := PackedByteArray()
	for e in _out:
		var to: Array = e[0]
		var all: bool = to.size() >= _peers.size()
		b.append(0 if all else to.size())
		if not all:
			for t in to:
				b.append(int(t))
		var d: PackedByteArray = e[1]
		b.append(d.size() & 255)
		b.append(d.size() >> 8)
		b.append_array(d)
	_out.clear()
	_ws.send(b)


func _poll() -> void:
	if _status == CONNECTION_DISCONNECTED:
		return
	send_pending()
	_ws.poll()
	while _ws.get_available_packet_count() > 0:
		var p := _ws.get_packet()
		if _ws.was_string_packet():
			_control(p.get_string_from_utf8())
		else:
			_unpack(p)
		if _status == CONNECTION_DISCONNECTED:
			return
	if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_lost(_ws.get_close_reason() if _ws.get_close_code() == 4000 else "net")      # الرسالة الأخيرة قد تضيع مع الإغلاق، وسببه لا يضيع


func _lost(why: String) -> void:
	var was := _status
	_status = CONNECTION_DISCONNECTED
	if was == CONNECTION_CONNECTING:
		refused.emit(why)
		return
	var left := _peers.keys()
	_peers.clear()
	for q in left:
		peer_disconnected.emit(q)


func _control(t: String) -> void:
	var d: Variant = JSON.parse_string(t)
	if not d is Dictionary:
		return
	match str(d.get("t", "")):
		"hi":
			_id = clampi(int(d.get("id", 0)), 1, 255)
			_status = CONNECTION_CONNECTED
			if _host:
				ready_code.emit(str(d.get("code", "")))
			var others: Array = d.get("peers", [])
			others.sort()
			for q in others:
				_enter(int(q))
		"in":
			_enter(int(d.get("id", 0)))
		"out":
			_leave_peer(int(d.get("id", 0)))
		"no":
			_lost(str(d.get("why", "net")))
		"end":
			_lost("end")


func _enter(q: int) -> void:
	if q > 0 and q != _id and not _peers.has(q):
		_peers[q] = true
		heard[q] = _now()
		peer_connected.emit(q)


func _leave_peer(q: int) -> void:
	if _peers.erase(q):
		heard.erase(q)
		peer_disconnected.emit(q)


func _unpack(p: PackedByteArray) -> void:
	if p.size() < 4 or not _peers.has(p[0]):
		return
	heard[int(p[0])] = _now()
	var at := 1
	while at + 2 <= p.size():
		var n := p[at] | (p[at + 1] << 8)
		if at + 2 + n > p.size():
			return
		_in.append([int(p[0]), p.slice(at + 2, at + 2 + n)])
		at += 2 + n


## أول خمسة أرقام متتالية وحدها في نص منسوخ (رسالة الصديق كاملة تكفي).
static func code_in(t: String) -> String:
	var run := ""
	for ch in t.left(400) + " ":
		if ch >= "0" and ch <= "9":
			run += ch
		else:
			if run.length() == 5:
				return run
			run = ""
	return ""


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# ---------------------------------------------------------------- واجهة المحرك
func _put_packet_script(d: PackedByteArray) -> Error:
	if _status != CONNECTION_CONNECTED or d.size() > 8000:
		return ERR_UNAVAILABLE
	var to: Array = [_target] if _target > 0 else _peers.keys().filter(func(q): return q != -_target)
	if to.is_empty():
		return OK
	if not _out.is_empty() and _target > 0:      # المحرك يكرر الرسالة نفسها لكل لاعب: تُدمج
		var last: Array = _out[-1]
		if not last[0].has(_target) and last[1] == d:
			last[0].append(_target)
			return OK
	_out.append([to, d])
	return OK


func _get_packet_script() -> PackedByteArray:
	return PackedByteArray() if _in.is_empty() else _in.pop_front()[1]


func _get_available_packet_count() -> int:
	return _in.size()


func _get_packet_peer() -> int:
	return 0 if _in.is_empty() else _in[0][0]


func _get_packet_mode() -> TransferMode:
	return MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _get_packet_channel() -> int:
	return 0


func _get_max_packet_size() -> int:
	return 8000


func _get_connection_status() -> ConnectionStatus:
	return _status


func _get_unique_id() -> int:
	return _id


func _is_server() -> bool:
	return _id == 1


func _is_server_relay_supported() -> bool:
	return false


func _set_target_peer(p: int) -> void:
	_target = p


func _set_transfer_mode(m: TransferMode) -> void:
	_mode = m


func _get_transfer_mode() -> TransferMode:
	return _mode


func _set_transfer_channel(c: int) -> void:
	_channel = c


func _get_transfer_channel() -> int:
	return _channel


func _set_refuse_new_connections(v: bool) -> void:
	_refuse = v


func _is_refusing_new_connections() -> bool:
	return _refuse


func _disconnect_peer(q: int, _force: bool) -> void:
	if _host and _peers.has(q):
		send_pending()
		_ws.send_text(JSON.stringify({"t": "kick", "id": q}))
		_leave_peer(q)


func _close() -> void:
	if _status == CONNECTION_CONNECTED and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		send_pending()
		_ws.send_text("{\"t\":\"bye\"}")
		_ws.close(1000)
		_ws.poll()
	_status = CONNECTION_DISCONNECTED
	_peers.clear()
	_in.clear()
