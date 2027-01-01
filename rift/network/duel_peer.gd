extends RefCounted
## Split Rift's protocol. An ordered provider can be swapped without modifying
## the fixed-step simulation, the replay recorder or the input rules below.
const Room = preload("res://addons/duet/room.gd")
const R = preload("res://rift/game/roster.gd")
const Board = preload("res://rift/network/board.gd")
const GAME := "split-rift/1"
const STALL_MS := 180
const INPUT_TIMEOUT_MS := 1500

var room := Room.new()
var hero := 1
var ready := false
var away := false
var pause_reason := ""
var epoch := 0
var phase := "lobby"
var _seq := -1
var _move := Vector2.ZERO
var _hold := false
var _bomb := false
var _shake := false
var _last_input := 0
var _due := 0.0
var _pause_requested := false
var _info: Dictionary

func _init(host_hero: int, guest_hero: int, stage: int):
	hero = guest_hero
	var colors := []
	for c in R.COLORS:
		colors.append("#" + c.to_html(false))
	var rites := []
	for i in R.NAMES.size():rites.append(R.aspect_hint(i))
	_info = {"op":"roster", "names":R.NAMES,"salute":R.AFTER_WIN,"farewell":R.AFTER_LOSS,"timeLoss":R.AFTER_TIME, "skills":R.SKILLS, "bombs":R.BOMBS, "rites":rites,
		"desc":R.DESC, "palette":colors, "stage":stage, "arena":R.STAGES[stage],
		"host":host_hero, "size":[800, 900]}
	room.joined.connect(_joined)
	room.left.connect(_left)
	room.packet.connect(_receive)

func host(provider) -> Error:
	return room.host(provider, GAME)

func _joined() -> void:
	away = false
	if phase == "pause":
		pause_reason = "手机已重连"
	_reset()
	room.send(_info)

func _left() -> void:
	if phase == "lobby":
		ready = false
	elif phase in ["intro", "battle"]:
		_pause_requested = true
	_reset()

func available() -> bool:
	return room.online and not away

func stalled() -> bool:
	return phase == "battle" and Time.get_ticks_msec() - _last_input >= STALL_MS

func can_advance() -> bool:
	# The intro, pause and rematch all change epoch. Give both players the
	# same first live tick, and never simulate a long gap using an old stick.
	return phase == "battle" and _seq >= 0 and available() and not stalled()

func _reset() -> void:
	epoch += 1
	_seq = -1
	_last_input = Time.get_ticks_msec()
	_move = Vector2.ZERO
	_hold = false
	_bomb = false
	_shake = false
	_due = 0

static func _integer(n, low: int, high: int) -> bool:
	return typeof(n) in [TYPE_FLOAT, TYPE_INT] and n >= low and n <= high and n == floor(n)

func _receive(data: Dictionary) -> void:
	if data.op == "away" and typeof(data.get("hidden")) == TYPE_BOOL:
		away = data.hidden
		if away:
			_pause_requested = true
			_reset()
		elif phase == "pause":
			pause_reason = "手机已返回"
		return
	if not _integer(data.get("epoch"), 0, 2147483647) or data.epoch != epoch:
		return
	if data.op == "select" and phase == "lobby":
		if _integer(data.get("hero"), 0, R.NAMES.size() - 1) and typeof(data.get("ready")) == TYPE_BOOL:
			hero = int(data.hero)
			ready = data.ready
			_due = 0
		return
	if data.op == "pause":
		_pause_requested = true
		return
	if data.op != "input" or phase != "battle" or away:
		return
	if not _integer(data.get("seq"), 0, 2147483647) or data.seq <= _seq:
		return
	if not _integer(data.get("x"), -1000, 1000) or not _integer(data.get("y"), -1000, 1000):
		return
	for flag in ["hold", "bomb", "shake"]:
		if typeof(data.get(flag)) != TYPE_BOOL:
			return
	_seq = int(data.seq)
	_last_input = Time.get_ticks_msec()
	_move = (Vector2(data.x, data.y) / 1000.).limit_length()
	_hold = data.hold
	# Preserve an edge even if a newer neutral packet arrived before the next tick.
	_bomb = _bomb or data.bomb
	_shake = _shake or data.shake

func command() -> Dictionary:
	var input := {"move":_move, "hold":_hold, "fire":true, "bomb":_bomb, "shake":_shake}
	_bomb = false
	_shake = false
	return input

func poll() -> bool:
	room.poll()
	var requested := _pause_requested
	_pause_requested = false
	if phase == "pause":
		return not available()
	pause_reason = ""
	if not room.online:
		pause_reason = "断开连接"
	elif away:
		pause_reason = "手机切到后台"
	elif requested:
		pause_reason = "手机请求暂停"
	elif phase == "battle" and Time.get_ticks_msec() - _last_input > INPUT_TIMEOUT_MS:
		pause_reason = "操作传输超时"
	return not pause_reason.is_empty()

func publish(next: String, sim, intro: float, dt: float) -> void:
	if phase != next:
		phase = next
		_reset()
	if not room.online:
		return
	_due -= dt
	if _due > .00001:
		return
	var live := phase in ["intro", "battle"]
	var interval := 1.0 / 30.0 if live else .33
	# Keep the fractional remainder on displays whose refresh rate is not a
	# multiple of 30, but never queue a backlog of stale frames after a stall.
	_due = fposmod(_due, interval) if _due < -.00001 else interval
	var msg := {"op":"state", "epoch":epoch, "phase":phase, "hero":hero, "ready":ready, "seq":_seq}
	if sim:
		msg.merge(Board.snapshot(sim, live or phase == "pause"))
	if phase == "intro":
		msg["count"] = ceili(maxf(0, 2.1 - intro))
	if phase == "pause":
		msg["reason"] = pause_reason
	if stalled():
		msg["waiting"] = true
	room.send(msg, live)

func close() -> void:
	room.close()
