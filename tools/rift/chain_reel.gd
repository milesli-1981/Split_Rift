extends SceneTree
## Two runs of the normal first wave. Same hero and stationary opponent.
## Record the live game at 60 Hz with --write-movie ... -- --test.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const SHOT_TICK=198
const LENGTH=288
const SLOW_START=188
const SLOW_END=251
var frames=0
var shots=0
var layers=[]
var fails=0
var m

func _initialize():run.call_deferred()

func note(kind,lane,_pos,info):
	if lane!=0:return
	if kind==&"shoot":shots+=1
	if kind==&"pop":
		layers.append(info.depth)
		print("Pop ",frames," step ",m.sim.tick," depth ",info.depth," force ",info.damage," bonus ",info.bonus," score ",m.sim.pilots[0].score)

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	m.ui.cursor=Vector2(-200,-200)
	m.action("pick0")
	m.action("settings")
	m.action("shot_trails")
	m.action("back")
	var slow=OS.get_cmdline_user_args().has("--slow")
	await process_frame
	for manual in [false,true]:
		if manual:
			m.action("menu")
			m.action("settings")
			m.action("auto_fire")
			m.action("back")
		# In the two-panel edit, keep one score and both sets of effects.
		if slow:
			m.music=6 if manual else 0
			m._apply_options()
		m.action("practice")
		m.action("dummy")
		m.action("skip")
		m.fade=0.
		m.sim.cue.connect(note)
		var p=m.sim.pilots[0]
		shots=0
		layers.clear()
		for i in LENGTH:
			if manual and i==SHOT_TICK:Input.action_press("p1_shoot")
			var samples=4 if slow and i>=SLOW_START and i<SLOW_END else 1
			for j in samples:
				m._process(D.STEP/samples)
				await process_frame
				frames+=1
			if manual and i==SHOT_TICK:Input.action_release("p1_shoot")
		if slow:
			for j in 105:
				m._process(0.)
				await process_frame
				frames+=1
		var observed=[p.kills,p.best_depth,p.bonus_score,p.score,p.sent,p.hp]
		print("Manual ",manual," Shots ",shots," layers ",layers," observed ",observed)
		var wanted=[8,5,800,2300,3,5] if manual else [8,2,50,1550,3,5]
		if observed!=wanted or (manual and shots!=1) or (not manual and shots<8):
			fails+=1
			push_error("Unexpected first wave")
	print("Complete ",frames," errors ",fails)
	m.audio.silence()
	if DisplayServer.get_name()=="headless":await create_timer(.27).timeout
	await process_frame
	await process_frame
	m.free()
	await process_frame
	quit(1 if fails else 0)
