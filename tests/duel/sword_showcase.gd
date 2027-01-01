extends SceneTree
const D=preload("res://rift/game/duel.gd")
var errors=0
var checks=0
var track=[]
func _initialize():go.call_deferred()
func expect(ok,tag):
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL ",tag)
func go():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	var entry=ProjectSettings.get_setting("application/run/main_scene")
	var host=load(entry).instantiate()
	root.add_child(host)
	var phone=entry.ends_with("Handset.tscn")
	var app=host.game if phone else host
	app.set_process(false)
	app.set_process_input(false)
	if phone:
		host.set_process(false)
		host.layout(Vector2i(1080,2240),Rect2(0,86,1080,2110))
		host.safe_check=3600.
		expect(host.upright,"upright rehearsal")
	if not OS.get_cmdline_user_args().has("--sword-focus"):
		expect(app.screen=="menu" and not app.sword_preview,"default entry stays at the menu")
		app._pick(D.R.SWORD)
		if phone:
			host._process(.0)
			host.sheet.queue_redraw()
		app.ui.queue_redraw()
		await process_frame
		await process_frame
		var panel=host.sheet if phone else app.ui
		var entry_point=Vector2(-1,-1)
		for hit in panel.hits:
			if hit[0]=="sword_focus":entry_point=hit[1].get_center()
		expect(panel.hit_at(entry_point)=="sword_focus","reachable sword button")
		app.action("sword_focus")
	expect(app.quiet_test and app.left==D.R.SWORD and app.sword_preview and app.auto_tier==1,"first rank")
	for frame in 1005:
		app._process(D.STEP)
		var p=app.sim.pilots[0]
		if app.auto_tier and app.sim.tick==1:expect(app.sim.pieces.is_empty(),"no target feedback")
		if p.cast_level and p.cast_age==.0:
			track.append(p.cast_level)
			expect(app.ui._shown_tier()==p.cast_level,"control reflects release level")
		if app.auto_tier and app.sim.tick==app.sword_release+10:
			var n={}
			for item in app.sim.pieces:n[item.kind]=n.get(item.kind,0)+1
			expect(n.get(D.SWORD,0)==3 and n.get(D.EXTRA,0)==(0 if app.auto_tier==1 else 2),"launch "+str(n))
			expect(n.get(D.ORB,0)==(2 if app.auto_tier==2 else 0) and n.get(D.BOSS,0)==(1 if app.auto_tier==3 else 0),"arrival "+str(n))
		if phone and frame in [115,430,848]:
			host.layout(Vector2i(2130,1030),Rect2(0,0,2130,1030))
			expect(not host.upright,"rotate to landscape")
			host.layout(Vector2i(1080,2240),Rect2(0,86,1080,2110))
			expect(host.upright and p.tier==app.auto_tier,"preserve on rotation")
		if frame%62==0:
			await process_frame
	expect(track==[1,2,3] and app.auto_tier==0,"three real casts")
	for n in [3,1,2]:
		app.action("auto"+str(n))
		expect(app.auto_tier==n and not app.sword_sequence,"rank shortcut")
		for j in app.sword_release-1:app._step()
		expect(app.sim.pilots[0].tier==n and app.ui._shown_tier()==n,"paid rank")
		app._step()
		app._step()
		expect(app.sim.pilots[0].cast_level==n,"release on cycle")
		await process_frame
	app.action("auto3")
	app.holds[77]=true
	app._step()
	expect(app.auto_tier==0 and app.sim.pilots[0].charging,"touch or hold takes over")
	app.holds.clear()
	app._step()
	expect(app.sim.pilots[0].casts==0,"short cancel")
	app.action("auto2")
	app.action("ultimate")
	expect(app.bomb_pattern!=null and app.auto_tier==0,"bomb practice separate")
	app.action("menu")
	expect(app.screen=="menu" and app.auto_tier==0 and not app.sword_preview,"restore main menu")
	app._pick(D.R.SWORD)
	app.action("ultimate")
	app.action("auto3")
	expect(not app.sword_preview and app.auto_tier==3 and app.sim.pieces.size()==9,"F3 still includes practice targets")
	app.action("menu")
	app._pick(D.R.BRIDE)
	app.action("lanterns")
	expect(app.left==D.R.BRIDE and not app.sword_preview and app.auto_tier==1,"bride still has a separate action")
	app.action("menu")
	app._pick(D.R.SWORD)
	app.action("start")
	app.action("skip")
	expect(app.screen=="battle" and not app.sim.practice and not app.sword_preview and app.auto_tier==0,"normal combat")
	expect(app.tape!=null and app.sim.waves,"normal spawns and replays")
	app.action("menu")
	app.audio.silence()
	var until=Time.get_ticks_msec()+310
	while Time.get_ticks_msec()<until:await process_frame
	host.free()
	host=null
	app=null
	await process_frame
	print("Sword showcase ",entry," ",track," ",checks," checks, ",errors," errors")
	quit(int(errors>0))
