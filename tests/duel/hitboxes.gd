extends SceneTree
const D=preload("res://rift/game/duel.gd")
var fails=0
func _initialize():run.call_deferred()

func check(value,label):
	if not value:
		fails+=1
		printerr(label)

func run():
	if not OS.get_cmdline_user_args().has("--hitboxes"):
		quit(2)
		return
	var host=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(host)
	var app=host.game if host.get("game")!=null else host
	host.set_process(false)
	app.set_process(false)
	app.set_process_input(false)
	check(app.hitboxes and app.quiet_test and app.screen=="battle","launch")
	check(D.MOVE_RECT.get_area()==482856.,"area")
	for hero in 6:
		var duel=D.new(hero,0)
		var p=duel.pilots[0]
		for corner in [Vector2(46,143),Vector2(754,143),Vector2(46,825),Vector2(754,825)]:
			var dir=(corner-D.MOVE_RECT.get_center()).normalized()
			p.pos=corner-dir
			duel._pilot(p,{"move":dir})
			check(p.pos.is_equal_approx(corner),"movement")
		var orb=D.Piece.new(1,0,D.ORB,p.pos+Vector2(39,0))
		orb.radius=27.
		check(not D.contact(p,orb),"tangent")
		orb.pos.x-=.1
		check(D.contact(p,orb),"overlap")
	for i in 310:
		app._process(D.STEP)
		if i<150:continue
		var fire=false
		for piece in app.sim.pieces:
			if piece.kind in [D.ORB,D.RETURN] and piece.transit<=0 and piece.pos.y>225:fire=true
		if fire:break
	app._key(KEY_F6)
	var t=app.sim.tick
	for i in 4:app._process(D.STEP)
	check(app.sim.tick==t and app.inspect_hold,"freeze")
	app._key(KEY_PERIOD)
	app._process(.1)
	app._process(.1)
	check(app.sim.tick==t+1,"single step")
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture-hits"):
		await process_frame
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		check(image.save_png(ProjectSettings.globalize_path("res://.rift-work/hitbox38/preview.png"))==OK,"capture")
	app._key(KEY_F10)
	check(not app.hitboxes and not app.inspect_hold,"hide")
	app._process(D.STEP)
	check(app.sim.tick>t+1,"resume")
	print("Hitbox tests, area ",D.MOVE_RECT.get_area(),", tick ",t,", failures ",fails)
	app.audio.silence()
	var end=Time.get_ticks_msec()+320
	while Time.get_ticks_msec()<end:await process_frame
	host.queue_free()
	await process_frame
	await process_frame
	quit(1 if fails else 0)
