extends RefCounted
## Single guest session over an injected ordered text transport. No scene,
## platform identity or game rules are required by the session.
signal joined
signal left
signal packet(data: Dictionary)

const WIRE = 1
const Transport = preload("res://addons/duet/transport.gd")
const TIMEOUT_MS = 4500
const MAX_BYTES = 1024
const MAX_PER_SECOND = 120

var pin := ""
var online := false
var _transport: Transport
var _game: String
var _peer := -1
var _last_seen := 0
var _window := 0
var _count := 0
var _failures := 0
var _blocked_until := 0

func host(provider: Transport, game_id: String) -> Error:
	close()
	_transport = provider
	_game = game_id
	var error: Error = _transport.open()
	if error != OK:
		close()
		return error
	var nonce := Crypto.new().generate_random_bytes(4)
	pin = "%06d" % (nonce.decode_u32(0) % 1000000)
	_failures = 0
	_blocked_until = 0
	return OK

func poll() -> void:
	if not _transport:
		return
	var now := Time.get_ticks_msec()
	for event in _transport.poll():
		if not _transport:
			return
		var id: int = event[0]
		if event[1] == null:
			if id == _peer:
				_forget()
		else:
			_receive(id, event[1], now)
	if online and now - _last_seen >= TIMEOUT_MS:
		_transport.drop(_peer)
		_forget()

func _reject(id: int, reason: String) -> void:
	_transport.send_text(id, JSON.stringify({"op":"reject", "reason":reason}), false)
	_transport.drop(id)

func _receive(id: int, text: String, now: int) -> void:
	if text.to_utf8_buffer().size() > MAX_BYTES:
		_transport.drop(id)
		if id == _peer:
			_forget()
		return
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("op")) != TYPE_STRING:
		return
	if id != _peer:
		if online:
			_reject(id, "full")
			return
		if data.op != "join" or data.get("v") != WIRE or data.get("game") != _game:
			_reject(id, "version")
			return
		if now < _blocked_until:
			_reject(id, "wait")
			return
		if data.get("pin") != pin:
			_failures += 1
			if _failures >= 6:
				_blocked_until = now + 10000
				_failures = 0
			_reject(id, "pin")
			return
		_failures = 0
		_window = now
		_count = 0
		_peer = id
		online = true
		_last_seen = now
		send({"op":"welcome", "v":WIRE})
		joined.emit()
		return
	if now - _window >= 1000:
		_window = now
		_count = 0
	_count += 1
	if _count > MAX_PER_SECOND:
		_transport.drop(id)
		_forget()
		return
	_last_seen = now
	match data.op:
		"ping":
			send({"op":"pong"})
		"leave":
			_transport.drop(id)
			_forget()
		"join", "welcome", "reject", "pong":
			pass
		_:
			packet.emit(data)

func send(data: Dictionary, discardable := false) -> bool:
	if not online:
		return false
	return _transport.send_text(_peer, JSON.stringify(data, "", false), discardable)

func _forget() -> void:
	_peer = -1
	online = false
	left.emit()

func close() -> void:
	if _transport:
		if online:
			send({"op":"closed"})
		_transport.close()
	_transport = null
	_peer = -1
	online = false
	pin = ""
