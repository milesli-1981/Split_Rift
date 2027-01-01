extends SceneTree
## Two real training flights, one simulation tick per frame. Run with
## --resolution 1600x900 --fixed-fps 60 --write-movie build/moon.avi
## --script res://tools/rift/moon_reel.gd -- --test
const D=preload("res://rift/game/duel.gd")
const R=D.R
const STILL={"fire":false}
var game
var frame=0

func _initialize():run.call_deferred()

func arena(stage:int):
	game.left=R.SEAL if stage==1 else R.SWORD
	game.right=R.BEAST
	game.mode=0
	game.stage=stage
	game._start_match()
	game.screen="battle"
	game.fade=.0
	game.sim.waves=false
	game.sim.practice=true
	game.sim.passive=true
	game.sim.pilots[0].pos=Vector2(417.,661.)
	game.sim.pilots[1].pos=Vector2(406.,632.)
	for p in game.sim.pilots:p.energy=30
	game.sim.summon(game.sim.pilots[1])
	game.world.present(.0,true)

func flight(stage:int,start:int,end:int,near_from:int,near_to:int):
	arena(stage)
	var q=game.sim.pieces[0]
	var cam=game.world.stage.camera
	var base=cam.position
	var original=cam.size
	for i in range(1,end+1):
		cam.position=base
		cam.size=original
		var t=game.sim.time
		var pilot=game.sim.pilots[0]
		var target=Vector2(401.+117.*sin(1.64*t+.3),655.+54.*cos(1.57*t))
		var move=(target-pilot.pos).limit_length(37.)/37.
		var step=q.step
		game.sim.advance([{"fire":false,"move":move},STILL])
		if q.step!=step:print("Pounce ",q.step," tick ",i," frame ",frame)
		game.world.present(D.STEP)
		if i<start:continue
		game.audio.present(D.STEP,game)
		var close=i>=near_from and i<near_to
		game.ui.visible=not close
		if close:
			var p=game.world.views[q.uid].position
			cam.position=p+cam.basis.z*23.-cam.basis.y*.054
			cam.size=2.94-.22*smoothstep(near_from,near_to,i)
		game.ui.queue_redraw()
		frame+=1
		await process_frame

func run():
	if not OS.get_cmdline_user_args().has("--test") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	game=load("res://rift/Rift.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.audio.mix(.0,.88,.0)
	await flight(1,34,453,34,223)
	await flight(0,1,360,225,361)
	print("Movie frames ",frame)
	game.audio.silence()
	game.queue_free()
	await process_frame
	quit()
