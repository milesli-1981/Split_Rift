extends SceneTree
## Menu and real-time practice integration, including optional renderer captures.
const D=preload("res://rift/game/duel.gd")
const R=D.R
var errors=0
var checks=0
var host
var app
var phone=false
var shots=false
var folder=""
var portrait=Vector2i(1080,2240)

func check(ok,label):
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func _initialize():run.call_deferred()

func draw_page(name_=""):
	app.ui.queue_redraw()
	if phone:
		host._process(.0)
		host.sheet.queue_redraw()
	await process_frame
	await process_frame
	if shots and name_!="":
		await RenderingServer.frame_post_draw
		var frame=root.get_texture().get_image()
		check(frame.save_png(folder.path_join(name_+".png"))==OK,"capture "+name_)

func until(at):
	while app.sim.tick<at and app.arts:
		var before=app.sim.tick
		app._process(D.STEP*mini(6,at-before)+.00000001)
		if app.sim.tick<=before:
			check(false,"simulation stopped")
			return

func run():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--shots="):
			folder=arg.trim_prefix("--shots=")
			shots=DisplayServer.get_name()!="headless" and DirAccess.dir_exists_absolute(folder)
			check(shots,"renderer and output directory")
	var entry=ProjectSettings.get_setting("application/run/main_scene")
	host=load(entry).instantiate()
	root.add_child(host)
	phone=entry.ends_with("Handset.tscn")
	app=host.game if phone else host
	app.set_process(false)
	app.set_process_input(false)
	if phone:
		host.set_process(false)
		if shots and root.size.y>root.size.x:portrait=root.size
		host.layout(portrait,Rect2(0,portrait.y*.0384,portrait.x,portrait.y*.942))
		host.safe_check=3600.
	if args.has("--six-arts"):
		check(app.arts and app.left==R.SWORD and app.arts.rank==2,"launch shortcut")
		app.action("menu")
	app._pick(R.SWORD)
	for j in 4:app._process(.1)
	await draw_page("selection")
	var panel=host.sheet if phone else app.ui
	var at=Vector2(-1,-1)
	for hit in panel.hits:
		if hit[0]=="arts":at=hit[1].get_center()
	check(panel.hit_at(at)=="arts","selectable practice")
	if phone:app.action("arts")
	else:app._key(KEY_F7,false)
	check(app.showing_ultimate and app.arts and app.sim.practice and app.sim.passive,"isolation")
	if not app.arts:
		quit(1)
		return
	for hero in 6:
		check(app.arts.running and app.arts.rank==2 and app.left==hero,"cycle "+R.KEYS[hero])
		var leave=app.arts.release
		until(leave)
		check(app.sim.pilots[0].tier==2 and app.ui._shown_tier()==2,"real charge")
		await draw_page(R.KEYS[hero]+"-aim")
		until(leave+[19,102,31,31,38,29][hero])
		check(app.sim.pilots[0].casts==1,"real release")
		await draw_page(R.KEYS[hero]+"-cast")
		if shots:
			until(leave+[79,94,140,94,89,94][hero])
			await draw_page(R.KEYS[hero]+"-answer")
		if phone and hero==2:
			host.layout(Vector2i(2130,1030),Rect2(0,0,2130,1030))
			await draw_page()
			check(not host.upright and app.arts.running,"landscape")
			host.layout(portrait,Rect2(0,portrait.y*.0384,portrait.x,portrait.y*.942))
			check(host.upright and app.arts.running,"portrait")
		until(leave+168)
		check(app.sim.pilots[1].pos.distance_to(Vector2(400.,710.))>160.,"partner demonstrates dodge")
		until(leave+304)
		app._process(D.STEP)
		await process_frame
	check(app.left==R.SWORD,"six-cycle return")
	app.action("prev")
	check(app.left==R.QIN and app.arts.rank==2,"previous")
	app.action("auto3")
	check(app.arts.rank==3 and not app.sword_preview,"rank three")
	app.action("next")
	check(app.left==R.SWORD and app.arts.rank==3,"preserve rank")
	app.action("auto1")
	app.holds[66]=true
	app._step()
	check(not app.arts.running and app.sim.pilots[0].charging and app.auto_tier==0,"manual takeover")
	app.holds.clear()
	app._step()
	check(app.sim.pilots[0].casts==0,"manual release")
	app.action("ultimate")
	check(app.bomb_pattern and not app.arts,"independent bomb demo")
	app.action("menu")
	check(not app.arts and app.mode!=3 and app.screen=="menu" and app.left==R.SWORD,"restore menu")
	app.action("start")
	app.action("skip")
	check(not app.arts and app.sim.waves and app.tape,"normal match")
	app.audio.silence()
	# Allow the final audio tails and deferred actor teardown to drain.
	var until_ms=Time.get_ticks_msec()+350
	while Time.get_ticks_msec()<until_ms:await process_frame
	host.queue_free()
	await process_frame
	await process_frame
	print("Art practice ",entry," ",checks," checks, ",errors," failures")
	quit(int(errors>0))
