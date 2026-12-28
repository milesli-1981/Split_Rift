extends SceneTree
## Two normal F4 rallies in opposite directions. Then demonstrate the
## choice exercise with the same stop-fire and movement inputs as a player.
## --flames keeps battle sounds, mutes music and appends the nine-ball serve.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
var frame=0
var reflects=[]
var converts=[]
var harm=[]
var has_chase=false
var served=0
const SWITCH=984
const FRAMES=SWITCH+442
func _initialize():go.call_deferred()

func _cue(kind,side,pt,info):
	if kind==&"send" and info.kind==D.ORB:served+=1
	if kind==&"reflect":
		reflects.append([side,info.rally,info.pursuit])
		if info.pursuit:converts.append([side,info.hero,info.target])
		print("Return ",frame," ",side," ",pt," rank ",info.rally," signature ",info.pursuit," hero ",info.hero)
	if kind==&"land":print("Landing ",frame," ",side," ",pt," ",info.kind)
	if kind==&"aim":
		has_chase=true
		print("Aim ",frame," ",side," ",info.to)
	if kind==&"hurt":
		harm.append([frame,side])
		print("Hit ",frame," ",side," ",info.amount)

func go():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	var m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	m.ui.cursor=Vector2(-220,-80)
	var flames=OS.get_cmdline_user_args().has("--flames")
	if flames:
		m.music=0
		m._apply_options()
		seed(14556)
	await process_frame
	m.mode=2
	m.left=0
	m.right=1
	m.stage=1
	m.level=2
	m.auto_fire=true
	m.touch_ui=false
	m.action("fire_drill")
	m.fade=.0
	m.sim.cue.connect(_cue)
	for k in FRAMES:
		frame=k
		if k==SWITCH:
			m._key(KEY_4)
			m.sim.cue.connect(_cue)
			Input.action_press("p1_shoot")
		if k==SWITCH+97:Input.action_press("p1_left")
		if k==SWITCH+113:Input.action_release("p1_left")
		if k==SWITCH+199:Input.action_press("p1_right")
		if k==SWITCH+215:
			Input.action_release("p1_right")
			Input.action_release("p1_shoot")
		m._process(D.STEP)
		await process_frame
	var expected=[[1,1,false],[0,2,false],[1,3,false],[0,3,true],[0,1,false],[1,2,false],[0,3,false],[1,3,true],[0,3,true]]
	var ok=reflects==expected and converts==[[0,0,1],[1,1,0],[0,0,1]] and has_chase
	for hit in harm:
		if hit[0]>=SWITCH and hit[1]==0:ok=false
	print("Complete ",FRAMES," signatures ",converts," verified ",ok)
	if flames:
		m._key(KEY_3)
		m.fade=.0
		m.sim.cue.connect(_cue)
		served=0
		for i in 262:
			frame=FRAMES+i
			m._process(D.STEP)
			await process_frame
		ok=ok and served==9
		print("Salvo ",served," total frames ",FRAMES+262," verified ",ok)
	m.audio.silence()
	var deadline=Time.get_ticks_msec()+290
	while (flames or DisplayServer.get_name()=="headless") and Time.get_ticks_msec()<deadline:await process_frame
	await process_frame
	await process_frame
	m.free()
	await process_frame
	quit(0 if ok else 1)
