extends SceneTree
## Run this script against the Windows EXE's embedded resources as well
## as the source. -- --lanterns is the exact no-save desktop shortcut.
const Main=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
var faults=0
var checks=0
var app
var dest=""

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	checks+=1
	if ok:return
	if faults<8:printerr("FAIL ",label)
	faults+=1

func snap(tag:String):
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	check(frame.save_jpg(dest+"/"+tag+".jpg",.987)==OK,"capture "+tag)

func run():
	var args=OS.get_cmdline_user_args()
	if not args.has("--lanterns"):quit(2);return
	if args.has("--snaps") and args.has("--out"):
		dest=args[args.find("--out")+1]
		DirAccess.make_dir_recursive_absolute(dest)
	app=Main.instantiate()
	root.add_child(app)
	app.set_process(false)
	app.set_process_input(false)
	check(app.quiet_test and app.showing_ultimate and app.lantern_preview,"no profile writes")
	check(app.left==R.BRIDE and app.stage==1 and app.auto_tier==1,"open on first charge")
	print("Entry ",app.get_window().title," | ",app.screen)
	var previous=null
	var scenes=[]
	var frames=0
	var received=false
	var sent=false
	for k in 635:
		app._process(D.STEP)
		if previous!=app.sim:
			previous=app.sim
			scenes.append(app.bomb_pattern!=null)
		if k%12==0:await process_frame
		var p=app.sim.pilots[0]
		var box=app.world.actors[0].chest
		if box.intake>.83 and box.home_age<=0.:
			check(box.height>box.LOCKED*1.75 and box.height<.62 and box.soul_light>.0 and box.case_.is_visible_in_tree(),"open pendant lights up for the incoming wisp")
			if not received:await snap("receive")
			received=true
		if box.gate>.94 and p.bombs_cast>0:
			if not sent:await snap("release")
			sent=true
		for q in app.sim.pieces:
			if q.side==0 and q.kind==D.FAN and q.step==1:frames+=1
		if k in [12,142,188,236,291,421,457,489]:await snap("phase%03d"%k)
	check(received and sent,"both lid motions in one loop")
	check(frames==180,"three full seconds of the one-tier guard")
	check(scenes==[false,true,false],"charge, procession, repeat")
	app.stick=21
	app.stick_vec=Vector2.RIGHT
	app._process(D.STEP)
	check(not app.lantern_preview and app.sim==previous,"steering keeps the current duel")
	app.stick=-1
	app._key(KEY_ESCAPE)
	check(app.screen=="menu" and not app.lantern_preview,"back to the character menu")
	app._key(KEY_2)
	app._key(KEY_F3)
	app._key(KEY_1)
	check(app.left==R.BRIDE and app.auto_tier==1 and not app.lantern_preview,"manual 2 F3 1")
	for i in 360:app._process(D.STEP)
	check(app.sim.tick==360 and not app.bomb_pattern,"manual rehearsal does not loop")
	app._key(KEY_ESCAPE)
	app._key(KEY_2)
	app._key(KEY_V)
	app._key(KEY_P)
	check(app.screen=="study" and app.world.view==app.world.RELIC,"manual 2 V P")
	app.world.seek(2.84)
	app.fade=.0
	await snap("parasol")
	app.audio.silence()
	for i in 16:await process_frame
	app.free()
	await process_frame
	print("Lantern preview ",checks," checks, ",faults," failures. Ward ",frames,", scenes ",scenes)
	quit(1 if faults else 0)
