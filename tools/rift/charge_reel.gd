extends SceneTree
## --script res://tools/rift/charge_reel.gd -- --test
## Real 60 Hz holds, live sounds only. No save access or substituted FX.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
var first=[]
var cast=[]
var frame=0
var app

func _initialize():run.call_deferred()

func watch(kind,lane,_pos,info):
	if lane!=0:return
	if kind==&"tier" and info.level==1:first.append(frame)
	if kind==&"cast":cast.append([frame,info.level])

func ready_duel():
	app.left=R.SWORD
	app.right=R.BRIDE
	app.mode=1
	app.stage=1
	app._start_match()
	app.action("skip")
	app.fade=0.
	app.sim.waves=false
	app.sim.pilots[0].energy=30
	app.sim.pilots[0].pos=Vector2(400.,577.)
	app.sim.pilots[1].pos=Vector2(400.,573.)
	app.sim.cue.connect(watch)

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	app=Game.instantiate()
	root.add_child(app)
	app.set_process_input(false)
	app.set_process(false)
	app.ui.cursor=Vector2(-1000,-1000)
	app.music=0
	app.fx=8
	app._apply_options()
	app.auto_fire=false
	app.touch_ui=false
	seed(91751)
	ready_duel()
	for f in 692:
		frame=f
		if f==20 or f==433:app.holds[7]=true
		if f==139 or f==611:app.holds.erase(7)
		if f==206:
			app.menu()
			app._pick(R.SWORD)
			app.action("study")
			app.world.select(2)
			app.world.clean=true
			app.fade=0.
		if f==408:
			app.menu()
			ready_duel()
		if f==454:Input.action_press("p1_left")
		if f==472:Input.action_release("p1_left")
		if f==491:Input.action_press("p1_right")
		if f==525:Input.action_release("p1_right")
		if f==539:Input.action_press("p1_left")
		if f==555:Input.action_release("p1_left")
		if f==516:Input.action_press("p2_fire")
		if f==603:Input.action_release("p2_fire")
		app._process(D.STEP)
		await process_frame
	var ok=first==[97,510] and cast.size()==2 and cast[0][1]==1 and cast[1][1]==2 and app.sim.pilots[1].casts==1
	print("Charge reel ",ok," tiers ",first," release ",cast)
	app.audio.silence()
	for i in 12:await process_frame
	app.free()
	await process_frame
	quit(int(not ok))
