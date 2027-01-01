extends SceneTree
## Run with --headless --script res://tests/duel/phone.gd -- --test --lan-local
const Main = preload("res://rift/Rift.tscn")
const D = preload("res://rift/game/duel.gd")
const Peer = preload("res://rift/network/duel_peer.gd")
var m
var phone: WebSocketPeer
var state := {}
var seen := []
var count := 0
var errors := 0
var seq := 0

func check(test, label):
	count += 1
	if not test:
		errors += 1
		printerr("FAIL ", label)

func _initialize():
	run.call_deferred()

func tick(n := 1, dt := D.STEP):
	for j in n:
		m._process(dt)
		if phone:
			phone.poll()
			while phone.get_available_packet_count() > 0:
				var msg = JSON.parse_string(phone.get_packet().get_string_from_utf8())
				if msg.op == "state":
					state = msg
				else:
					seen.append(msg.op)
		await process_frame

func join_room():
	phone = WebSocketPeer.new()
	var url: String = m.direct.url
	var port := int(url.get_slice(":", 2).trim_suffix("/")) + 1
	check(phone.connect_to_url("ws://127.0.0.1:%d/" % port) == OK, "open client")
	var admitted := false
	seen.clear()
	state.clear()
	for n in 180:
		await tick()
		if not admitted and phone.get_ready_state() == WebSocketPeer.STATE_OPEN:
			phone.send_text(JSON.stringify({"op":"join", "game":Peer.GAME, "v":1, "pin":m.direct.room.pin}))
			admitted = true
		if not state.is_empty(): break
	check("welcome" in seen and "roster" in seen and state.has("epoch"), "welcome, roster and state delivered")

func send(data):
	phone.send_text(JSON.stringify(data))

func drive(x:=0, y:=0, hold:=false, bomb:=false):
	seq += 1
	send({"op":"input","epoch":state.epoch,"seq":seq,"x":x,"y":y,"hold":hold,"bomb":bomb,"shake":false})

func run():
	if not OS.get_cmdline_user_args().has("--lan-local"):
		printerr("Use -- --test --lan-local")
		quit(2)
		return
	m = Main.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.fade = 0
	m.action("mode2")
	m.action("pick2")
	m.action("stage+")
	var old := [m.mode, m.left, m.right, m.stage]
	await tick(3)
	check(m.ui.hit_at(Vector2(1183,55)) == "lan", "phone menu target")
	m._key(KEY_F6)
	await tick(3)
	check(m.modal == "lan" and m.direct.qr and m.direct.url.begins_with("http://127.0.0.1:"), "offline QR")
	m._key(KEY_ENTER)
	check(m.sim == null, "no solo launch")
	await join_room()
	if state.is_empty():
		m.menu()
		quit(1)
		return
	check(state.phase == "lobby" and not state.ready, "initial lobby")
	send({"op":"select","epoch":state.epoch,"hero":9,"ready":true})
	await tick(4)
	check(not m.direct.ready, "invalid hero ignored")
	send({"op":"select","epoch":state.epoch,"hero":1,"ready":true})
	await tick(5)
	check(m.direct.ready and state.ready and state.hero == 1, "selection acknowledged")
	check(m.ui.hit_at(Vector2(976,705)) == "lan_start", "start button enabled")
	m._key(KEY_ENTER)
	await tick(3)
	check(m.screen == "intro" and m.mode == 1 and not m.bot and state.phase == "intro", "two human players")
	m._write_profile()
	check(m.saved.get_value("local","mode") == old[0] and m.saved.get_value("local","right") == old[2], "saved choices unchanged")
	m.action("skip")
	await tick(5)
	check(state.phase == "battle" and state.me.id == 1 and state.foe.id == 2, "actual lane, character IDs")
	check(m.sim.tick == 0, "wait for first mobile input")
	check(m.ui.hit_at(Vector2(1325,32)) != "bomb1", "no local P2 click")
	var p = m.sim.pilots[1]
	m._key(KEY_O)
	drive(-1000, -1000, true)
	await tick(6)
	check(p.pos.x < 400 and p.pos.y < 710 and p.move.length() < 1.001 and p.charging and p.bombs == 2, "normalized steering, hold and local input exclusion")
	var before = p.pos
	drive(0, 0, true)
	await tick(4)
	check(p.pos.distance_to(before) < 16., "stop stick")
	var held_tick = m.sim.tick
	for j in 8:
		drive(0,0,true)
		await tick(10)
	check(p.tier == 1 and m.sim.tick >= held_tick + 80, "first charge tier")
	drive()
	await tick(16)
	check(p.casts == 1 and not p.charging, "release once")
	drive(0,0,false,true)
	var bomb_seq := seq
	# A phone with an older cached page cannot disable automatic shots.
	seq+=1
	send({"op":"input","epoch":state.epoch,"seq":seq,"x":0,"y":0,"hold":false,"bomb":false,"stop":true,"shake":false})
	await tick(4)
	check(p.bombs == 1 and p.bombs_cast == 1 and (m.tape.flags[-1] & 128)!=0, "bomb edge preserved and automatic shots recorded")
	var saved_pos = p.pos
	send({"op":"input","epoch":state.epoch,"seq":bomb_seq,"x":900,"y":0,"hold":false,"bomb":true,"stop":false,"shake":false})
	send({"op":"input","epoch":state.epoch,"seq":999,"x":90000,"y":0,"hold":false,"bomb":true,"stop":false,"shake":false})
	send({"op":"input","epoch":state.epoch,"seq":999,"x":{},"y":0,"hold":true,"bomb":true,"stop":false,"shake":false})
	send({"op":"win","hp":500,"outcome":1})
	await tick(7)
	check(p.pos == saved_pos and p.hp <= 5 and m.sim.outcome < 0 and state.seq == seq, "reject invalid movement, old sequence and forged outcome")
	check(state.me.bombs == 1 and state.me.casts == 1 and state.me.guard > 0, "snapshot reflects authority")
	var epoch = state.epoch
	send({"op":"away", "hidden":true})
	await tick(4)
	var frozen = m.sim.tick
	m.action("resume")
	await tick(4)
	check(m.modal == "pause" and state.phase == "pause" and m.sim.tick == frozen, "background freezes both lanes")
	send({"op":"away","hidden":false})
	await tick(4)
	m.action("resume")
	await tick(5)
	check(m.sim.tick == frozen, "resume awaits new input batch")
	drive()
	await tick(5)
	check(m.sim.tick > frozen and state.epoch != epoch, "return requires host resume")
	send({"op":"input","epoch":epoch,"seq":999,"x":900,"y":0,"hold":true,"bomb":true,"stop":false,"shake":false})
	await tick(3)
	check(p.pos == saved_pos and not p.charging, "stale packet cannot leak after resume")
	drive(1000)
	await tick(5)
	phone.close()
	await tick(8)
	check(m.modal == "pause" and not m.direct.available(), "socket loss pauses")
	var detached = m.sim.tick
	await join_room()
	check(state.phase == "pause" and m.sim.tick == detached, "reattach to frozen match")
	m.action("resume")
	await tick(6)
	drive()
	await tick(6)
	check(p.move == Vector2.ZERO and p.bombs_cast == 1, "no stuck movement or bomb on reconnect")
	var interrupted = m.sim.tick
	m.direct._last_input -= 350
	await tick(7)
	check(m.modal == "" and m.sim.tick == interrupted and state.get("waiting",false), "short jitter freezes both pilots")
	drive()
	await tick(6)
	check(m.sim.tick > interrupted and not state.get("waiting",false), "fresh input resumes automatically")
	m.direct._last_input -= 1800
	await tick(4)
	check(m.modal == "pause" and state.phase == "pause", "input watchdog")
	m.action("resume")
	await tick(5)
	drive()
	await tick(4)
	var copy = D.new(m.left,m.right,m.level,m.sim.sim_seed)
	m.tape.seek(copy, m.sim.tick)
	check(copy.pilots[1].pos == p.pos and copy.pilots[1].casts == p.casts and copy.pilots[1].bombs == p.bombs, "replay preserves phone input")
	# End quickly with an ordinary collision. No special message can set a result.
	p.immune = 0.
	p.blast_age = 10.
	p.hp = 1
	m.sim.make(1,D.FOE,p.pos)
	await tick(6)
	await tick(13,.1)
	check(m.screen == "result" and state.phase == "result" and state.winner == 0 and state.me.hp == 0, "result sent")
	m.action("review")
	await tick(3)
	check(state.phase == "review" and state.winner == 0, "review does not overwrite verdict")
	m.action("review_done")
	await tick(3)
	m.action("again")
	await tick(4)
	check(m.screen == "intro" and state.me.bombs == 2 and state.me.hp == 5 and state.tick == 0, "fresh rematch")
	m.action("menu")
	await tick(5)
	check(m.direct == null and [m.mode,m.left,m.right,m.stage] == old, "leave restores local setup")
	check(phone.get_ready_state() != WebSocketPeer.STATE_OPEN or "closed" in seen, "guest disconnected on close")
	m.action("lan")
	await tick(3)
	m._key(KEY_ESCAPE)
	check(not m.direct and m.modal == "", "cancel waiting room")
	m.audio.silence()
	await create_timer(.25).timeout
	m.queue_free()
	await process_frame
	print("Phone ",count-errors,"/",count)
	quit(int(errors>0))
