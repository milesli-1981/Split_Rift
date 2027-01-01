extends SceneTree
## Run with -- --test --formations. Checks the standalone viewer, game input
## edges, real 3D piece constructors, and the exit to normal matchmaking.
const A=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
var app
var checks=0
var errors=0
func check(ok,label):
	checks+=1
	if not ok:
		printerr("FAIL ",label)
		errors+=1

func _initialize():run.call_deferred()

func advance(n:int):
	while n>0:
		var frames=mini(n,6)
		app._process(D.STEP*frames+.0000001)
		n-=frames

func tap(code):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.physical_keycode=code
		e.keycode=code
		e.pressed=down
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func run():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test") or not args.has("--formations"):
		quit(2)
		return
	app=A.instantiate()
	root.add_child(app)
	app.set_process(false)
	app.audio.mix(.0,.0,.0)
	check(app.quiet_test and app.screen=="battle" and app.sim.practice and app.sim.passive,"safe direct launch")
	check(not app.auto_fire and app.formation_preview==0 and app.sim.waves,"manual fire")
	advance(198)
	tap(KEY_C)
	advance(70)
	var p=app.sim.pilots[0]
	check(p.kills==8 and p.best_cascade==8 and p.sent==3 and p.score==2450 and app.sim.pilots[1].kills==0,"one C tap and a passive reference lane")
	tap(KEY_R)
	check(app.sim.tick==0 and app.formation_preview==0 and app.sim.pilots[0].kills==0,"restart")
	tap(KEY_PAGEUP)
	check(app.preview_wave()==15,"back wraps")
	tap(KEY_PAGEDOWN)
	check(app.preview_wave()==0,"forward wraps")
	for i in D.WAVES.size():
		advance(162)
		check(app.preview_wave()==i and app.sim.formation_start==i,"wave "+str(i+1))
		var visible=0
		for q in app.sim.pieces:
			if q.side!=0 or q.kind!=D.FOE or q.age<0. or q.pos.y>810.:continue
			var v=app.world.views.get(q.uid)
			check(v and v.soul and v.soul.body.mesh,"costume for style "+str(q.style))
			visible+=1
		check(visible>0,"visible foes")
		tap(KEY_PAGEDOWN)
		await process_frame
	advance(365)
	check(app.preview_wave()==1,"natural advance")
	tap(KEY_E)
	check(app.formation_preview==1 and app.left==1,"change hero on the current wave")
	advance(30)
	tap(KEY_R)
	check(app.formation_preview==1 and app.sim.tick==0,"retry the current wave")
	tap(KEY_P)
	var paused=app.sim
	tap(KEY_PAGEDOWN)
	advance(10)
	check(app.sim==paused and app.sim.tick==0,"no navigation through pause")
	tap(KEY_P)
	app.action("wave_next")
	check(app.preview_wave()==2,"click next")
	app.action("menu")
	check(app.screen=="menu" and app.formation_preview==-1 and app.auto_fire,"restore settings")
	app.mode=0
	app.action("start")
	check(not app.sim.practice and app.sim.formation_start==0 and not app.sim.death_sent and not app.sim.moon_sent,"ordinary game after preview")
	app.audio.silence()
	# Let the audio mixer release the final start cue before exiting a pack.
	var drain=Time.get_ticks_msec()+380
	while Time.get_ticks_msec()<drain:await process_frame
	app.queue_free()
	await process_frame
	await process_frame
	print("Formation viewer ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
