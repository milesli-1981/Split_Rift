extends SceneTree
## A second, game-independent app and a real loopback transport exercise the same API.
const Room = preload("res://addons/duet/room.gd")
const Browser = preload("res://addons/duet/browser_link.gd")
const QR = preload("res://addons/duet/qr.gd")
var count := 0
var failures := 0
var events := []

class MemoryLink:
	extends "res://addons/duet/transport.gd"
	var input := []
	var output := []
	var dropped := []
	func open() -> Error: return OK
	func poll() -> Array:
		var batch := input
		input = []
		return batch
	func send_text(id: int, content: String, _discardable: bool) -> bool:
		output.append([id, JSON.parse_string(content)])
		return true
	func drop(id: int) -> void: dropped.append(id)
	func close() -> void: input.clear()

func check(condition, label):
	count += 1
	if not condition:
		failures += 1
		printerr("FAIL ", label)

func _initialize():
	run.call_deferred()

func run():
	var room := Room.new()
	var link := MemoryLink.new()
	room.joined.connect(func(): events.append("join"))
	room.left.connect(func(): events.append("leave"))
	room.packet.connect(func(p): events.append(p.op))
	check(room.host(link, "board-test") == OK and room.pin.length() == 6, "open memory room")
	var invite := {"op":"join", "game":"board-test", "v":1, "pin":room.pin}
	link.input = [[12, "{}"], [13, JSON.stringify({"op":"move"})], [21, JSON.stringify(invite)]]
	room.poll()
	check(room.online and events == ["join"], "admission")
	link.input = [[31, JSON.stringify(invite)], [31, null], [21, '{"op":"turn"}']]
	room.poll()
	check(link.dropped.has(31) and events == ["join", "turn"], "exclusive seat")
	room.send({"op":"win"})
	check(link.output.back()[0] == 21 and link.output.back()[1].op == "win", "delivery")
	link.input = [[21, null]]
	room.poll()
	check(not room.online and events.back() == "leave", "disconnect")
	room.close()
	var provider := Browser.new("127.0.0.1", 19870, {"/":["text/plain", "test".to_utf8_buffer()]})
	check(room.host(provider, "board-test") == OK, "open loopback")
	invite.pin = room.pin
	var client := WebSocketPeer.new()
	check(client.connect_to_url("ws://127.0.0.1:19871/") == OK, "connect")
	var sent := false
	var reply := ""
	for n in 250:
		room.poll()
		client.poll()
		if not sent and client.get_ready_state() == WebSocketPeer.STATE_OPEN:
			client.send_text(JSON.stringify(invite))
			sent = true
		if client.get_available_packet_count():
			reply = client.get_packet().get_string_from_utf8()
			break
		await process_frame
	check(room.online and reply.contains("welcome"), "websocket paired")
	client.close()
	for n in 80:
		client.poll()
		room.poll()
		if not room.online: break
		await process_frame
	check(not room.online, "close websocket")
	room.close()
	check(provider.open() == OK, "ports released")
	provider.close()
	var qr := QR.image("http://192.168.100.234:8787/#012345")
	check(qr.get_size() == Vector2i(370, 370), "QR with quiet zone")
	if OS.get_cmdline_user_args().has("--qr"):
		qr.save_png("res://.rift-work/duet-code.png")
	print("Duet ", count - failures, "/", count, " · interfaces ", Browser.addresses())
	quit(int(failures > 0))
