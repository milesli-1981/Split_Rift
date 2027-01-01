extends SceneTree
## Two fixed 60 Hz simulation ticks per recorded frame at 30 fps.
## Pass -- --test --qin-duet [--normal] after the engine options.
## A stationary close shot keeps the whole entrance and exit in frame.
const A=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
var app
func _initialize():run.call_deferred()
func run():
	var options=OS.get_cmdline_user_args()
	var notes=options.has("--qin-notes")
	if not options.has("--test") or not (options.has("--qin-duet") or notes):
		push_error("Use -- --test --qin-duet [--normal] or --test --qin-notes")
		quit(1)
		return
	app=A.instantiate()
	root.add_child(app)
	root.unresizable=true
	app.set_process(false)
	app.set_process_input(false)
	app.audio.mix(.55 if options.has("--normal") else .0,.91,.0)
	var begin=app.sim
	var release=app.arts.release
	var close=not options.has("--normal") and not notes
	if close:app.ui.hide()
	var last=-1
	var attacks=[]
	var notes_heard=[]
	app.sim.cue.connect(func(kind,side,_where,info):
		if side==0 and kind==&"shoot":attacks.append(info)
		if side==0 and kind==&"resonate" and info.mask==3:notes_heard.append(info.note))
	for j in (257 if notes else 450):
		for k in 2:app._process(D.STEP+.000000000001)
		if close:
			var cam=app.world.stage.camera
			cam.position=app.world.stage.origin+cam.basis.x*2.59+cam.basis.y*2.97
			cam.size=2.88
		if j%44==0:print("video ",j," game tick ",app.sim.tick," release ",release," size ",root.size)
		for p in app.sim.pieces:
			if p.kind==D.BOSS and p.style==D.R.QIN and p.step!=last:
				last=p.step
				print("video ",j," tick ",app.sim.tick," qin age ",p.age," step ",last)
		await process_frame
		if app.sim!=begin or app.sim.tick>=release+632:break
	if notes:
		if attacks.size()!=16 or notes_heard!=[0,1,2] or begin.pilots[0].kills!=5:
			push_error("Incomplete phrase")
			quit(1)
			return
		print("Five tones, ",attacks.size()," releases, ",notes_heard," and ",begin.pilots[0].kills," hits")
	elif last!=7:
		push_error("Incomplete performance")
		quit(1)
		return
	app._close_game()
