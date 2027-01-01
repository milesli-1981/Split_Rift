extends SceneTree
## Drive the actual phone scene with InputEventScreenTouch and ScreenDrag.
## Run with --script res://tests/duel/handset.gd -- --test, no real saves.
const MOBILE=preload("res://rift/mobile/Handset.tscn")
const D=preload("res://rift/game/duel.gd")
var device
var g
var page
var checks=0
var errors=0

func _initialize():
	test.call_deferred()

func expect(value,label):
	checks+=1
	if not value:
		errors+=1
		printerr("FAIL ",label," | ",g.screen," ",g.modal," ",page.size)

func draw():
	device._process(.0)
	g.ui.queue_redraw()
	page.queue_redraw()
	await process_frame
	await process_frame

func set_format(w:int,h:int,top=0,bottom=0,start=0,end=0):
	device.layout(Vector2i(w,h),Rect2(start,top,w-start-end,h-top-bottom))
	device.safe_check=3600.
	await draw()
	var view=Rect2(page.position,page.size*device.zoom)
	var safe=device.usable.grow(.1)
	expect(safe.encloses(view),"outside safe area")
	expect(device.upright==(h>w),"wrong orientation")
	expect(absf(page.scale.x-page.scale.y)<.0001,"aspect ratio")
	if device.upright:
		expect(page.lane.size==Vector2(800,900),"full lane")
		expect(page.inset.end.y<page.lane.position.y,"overlapping inset")
		expect(absf(page.inset.size.x*9.-page.inset.size.y*8.)<.01,"foe aspect ratio")
		for h_ in page.hits:expect(Rect2(Vector2.ZERO,page.size).grow(.1).encloses(h_[1]),"clipped "+h_[0])
	else:expect(page.size==Vector2(1600,900),"full landscape")
	for pt in [Vector2(31,117),page.size*.5,page.size-Vector2(7,4)]:
		expect(device.map_input(physical(pt)).distance_to(pt)<.001,"touch transform")

func physical(p):
	return p*device.zoom+page.position

func auto_controls():
	var keys=["cast","blast"]
	if device.two_local():keys.append_array(["right_cast","right_blast"])
	var areas=[]
	for hit in page.hits:
		if hit[0]=="pause" or hit[0] in ["bomb0","bomb1"]:continue
		expect(hit[0] in keys,"unexpected battle button "+hit[0])
		if hit[0] in keys:
			for other in areas:expect(not other.intersects(hit[1]),"separate touch targets")
			areas.append(hit[1])
	expect(areas.size()==keys.size(),"two skills per side")
	for key in keys:point(key)

func point(id):
	for layer in [page,g.ui]:
		for hit in layer.hits:
			if hit[0]!=id:continue
			var pos=hit[1].get_center()
			if id=="advance":pos=page.lane.get_center()
			var found=page.hit_at(pos)
			if found=="" and not device.upright:found=g.ui.hit_at(pos)
			expect(found==id,"obscured "+id+" by "+found)
			return pos
	expect(false,"missing target "+id)
	return Vector2(-20,-20)

func touch(idx,pos,down,cancelled=false):
	var e=InputEventScreenTouch.new()
	e.index=idx
	e.position=physical(pos)
	e.device=0
	e.pressed=down
	e.canceled=cancelled
	root.push_input(e,true)

func drag(idx,a,b):
	var e=InputEventScreenDrag.new()
	e.index=idx
	e.device=0
	e.position=physical(b)
	e.relative=(b-a)*device.zoom
	root.push_input(e,true)

func tap(id):
	var p=point(id)
	touch(8,p,true)
	touch(8,p,false)
	await draw()

func test():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):
		printerr("use -- --test to isolate saved data")
		quit(2)
		return
	device=MOBILE.instantiate()
	root.add_child(device)
	g=device.game
	page=device.sheet
	g.set_process(false)
	device.set_process(false)
	await set_format(1080,2340,96,61)
	expect(g.touch_ui and g.reduced and g.screen=="menu","mobile startup")
	for dims in [Vector2i(720,1280),Vector2i(1080,2340),Vector2i(2400,1080)]:
		await set_format(dims.x,dims.y)
		var tips=g.ui.menu_tips
		var practice=point("arts")
		var bomb=point("ultimate" if device.upright else "bomb_card")
		await tap("moves")
		expect(tips.show_notes(g) and g.screen=="menu","read notes without launching a demo")
		expect(point("arts")==practice and point("ultimate" if device.upright else "bomb_card")==bomb,"no hit target moves when showing notes")
		await tap("moves")
		expect(not tips.show_notes(g),"tap to hide notes")
		await tap("moves")
		g.clock+=5.1
		await draw()
		expect(not tips.show_notes(g),"notes expire")
		await tap("moves")
		await tap("pick1")
		expect(g.left==1 and not tips.show_notes(g),"change hero on first tap")
		await tap("moves")
		await tap("ultimate" if device.upright else "bomb_card")
		expect(g.showing_ultimate and g.sim and not tips.show_notes(g),"one tap to preview ultimate from notes")
		await tap("menu")
	await set_format(1080,2340,96,61)
	for hero in 6:
		await tap("pick"+str(hero))
		await tap("help")
		expect(g.modal=="help" and g.choice()==hero,"personal summoning hint "+str(hero))
		await tap("back")
	await tap("pick0")
	await tap("sword_focus")
	expect(g.sword_preview and g.sword_sequence and g.auto_tier==1,"mobile sword entry")
	await tap("auto3")
	expect(g.sword_preview and not g.sword_sequence and g.auto_tier==3,"choose one rank")
	await set_format(2300,1080,0,0,55)
	await tap("auto2")
	expect(g.auto_tier==2 and g.sword_preview,"landscape rank")
	await tap("menu")
	expect(g.screen=="menu" and not g.sword_preview,"exit mobile showcase")
	await set_format(1080,2340,96,61)
	await tap("pick1")
	expect(g.left==1 and g.world.hero==1,"select bride")
	await tap("settings")
	await tap("auto_fire")
	expect(not g.auto_fire,"manual fire")
	await tap("lowfx")
	expect(device.field.size==Vector2i(1600,900),"high quality")
	await tap("lowfx")
	expect(device.field.size==Vector2i(1280,720),"mobile quality")
	await tap("back")
	await tap("start")
	expect(g.screen=="intro","start")
	await tap("advance")
	expect(g.screen=="battle","skip")
	if not g.sim or g.screen!="battle":
		quit(1)
		return
	var fight=g.sim
	var world=g.world
	for dims in [Vector2i(720,1280),Vector2i(1080,2400),Vector2i(1200,2560),Vector2i(1520,2048),Vector2i(2340,1080)]:
		await set_format(dims.x,dims.y,47,48,33,32)
		for key in ["cast","blast","shoot","pause"]:
			var target=point(key)
			if device.upright and key!="pause":
				expect(target.y>page.lane.end.y,"button over field")
	await set_format(1080,2340,105,63)
	touch(3,page.inset.get_center(),true)
	expect(g.stick==-1,"inset intercepted joystick")
	touch(3,page.inset.get_center(),false)
	var p=page.lane.get_center()
	touch(1,p,true)
	drag(1,p,p+Vector2(100,0))
	expect(g.stick==1 and g.stick_vec.x>.95,"free movement")
	var at=point("cast")
	touch(2,at,true)
	touch(2,at,false)
	var cmd=g._player(0)
	expect(cmd.fire and not cmd.hold and cmd.move.x>.95,"single tap + movement")
	touch(2,at,true)
	var both=g._player(0)
	expect(both.hold and both.move.x>.95,"hold and drag simultaneously")
	g._step()
	var ticks=fight.tick
	await set_format(2400,1080,0,50,91,7)
	expect(g.sim==fight and g.world==world and fight.tick==ticks,"no restart on rotate")
	expect(g.stick==-1 and g.stick_vec==Vector2.ZERO,"discard previous stick")
	drag(1,p,Vector2(400,900))
	expect(g.stick==-1,"stale drag")
	expect(g._player(0).hold,"charge survives rotation")
	touch(2,Vector2(350,332),false)
	touch(1,p,false)
	expect(not g._player(0).hold,"release after rotate")
	await tap("blast")
	expect(g.pending_bomb==[true,false],"one dedicated bomb")
	g._step()
	expect(fight.pilots[0].guarded() and not g.pending_bomb[0],"bomb immunity")
	for t in 16:g._step()
	await tap("pause")
	expect(g.modal=="pause" and g.holds.is_empty(),"landscape pause")
	expect(device.still and device.field.render_target_update_mode!=SubViewport.UPDATE_ALWAYS,"pause caches the field")
	await set_format(900,1900)
	expect(g.modal=="pause","pause retained")
	await tap("settings")
	await tap("auto_fire")
	await tap("back")
	expect(g.modal=="pause" and g.auto_fire,"resume target")
	await tap("resume")
	expect(not device.still and device.field.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"resume redraws the field")
	for dims in [Vector2i(720,1280),Vector2i(1080,2340),Vector2i(2400,1080)]:
		await set_format(dims.x,dims.y,49,48)
		auto_controls()
		var old_pos=Vector2(1299,765)
		if device.upright:
			var room=page.size.y-page.deck-110.
			old_pos=Vector2(483,page.deck+89.+room*.5+minf(88.,room*.5-minf(62.,(room-10.)*.25)))
		expect(page.hit_at(old_pos)=="","no invisible trigger")
		touch(4,old_pos,true)
		expect(g._player(0).fire and not g.pending_bomb[0] and g.holds.is_empty(),"autofire stays on")
		touch(4,old_pos,false,true)
		expect(g._player(0).fire and g.triggers.is_empty(),"cancelled finger")
	await set_format(900,1900)
	fight.outcome=0
	g._complete()
	await draw()
	await tap("result1")
	expect(g.world.ending and not g.world.victorious and g.result_side==1,"touch losing portrait")
	await set_format(720,1280,28,32)
	await tap("result0")
	expect(g.world.ending and g.world.victorious and g.result_side==0,"touch winning portrait")
	await tap("review")
	expect(g.screen=="review","replay")
	if g.screen=="review":
		at=point("scrub")
		touch(0,at,true)
		drag(0,at,page.track.end)
		touch(0,page.track.end,false)
		expect(g.sim.tick==g.tape.length(),"scrub to end")
		await tap("review_done")
	await tap("menu")
	await tap("flight")
	expect(g.touring,"flight entry")
	if g.touring:
		g._process(.0167)
		var lens=g.world.stage.camera
		expect(is_equal_approx(lens.size,9.) and is_zero_approx(lens.position.x),"portrait tour camera")
		for x in [122.,678.]:
			var world_point=g.world.stage.lane(0,Vector2(x,520),.0)
			var projected=lens.unproject_position(world_point)
			expect(projected.x>75. and projected.x<725.,"tour edge remains visible")
		await set_format(2400,1080)
		g._process(.0167)
		expect(is_equal_approx(lens.size,4.34) and is_equal_approx(lens.position.x,-4.),"landscape tour camera")
		await set_format(900,1900)
		g._process(.0167)
		await tap("menu")
	await tap("study")
	if g.screen=="study":
		await tap("take3")
		await tap("parasol_lens")
		at=point("timeline")
		touch(0,at,true)
		drag(0,at,page.track.position+page.track.size*.75)
		touch(0,at,false)
		expect(not g.world.playing and absf(g.world.time/g.world.duration-.75)<.011,"study scrub")
		await tap("close_study")
	await tap("lanterns")
	expect(g.showing_ultimate and g.lantern_preview,"bride shortcut")
	await set_format(2400,1080,0,0,84)
	await tap("auto2")
	expect(g.showing_ultimate and not g.lantern_preview and g.auto_tier==2,"charge preview")
	await tap("pause")
	expect(g.modal=="pause","practice pause visible")
	await tap("menu")
	await set_format(900,1660,72,45)
	await tap("lesson")
	await tap("advance")
	expect(g.lesson and g.lesson.current==0,"touch tutorial")
	await tap("school_reset")
	if g.lesson:g.lesson.current=6
	await draw()
	await tap("school_duel")
	expect(not g.lesson and g.mode==0,"course completion")
	g.menu()
	await draw()
	await tap("mode1")
	await tap("start")
	await tap("start")
	expect(device.needs_landscape(),"portrait locks two-player intro")
	g._process(.1)
	expect(is_zero_approx(g.intro),"two-player protection")
	await set_format(2200,1080,12,12,81,21)
	expect(not device.needs_landscape(),"landscape resumes two players")
	g.action("skip")
	await draw()
	auto_controls()
	g.action("auto_fire")
	await draw()
	touch(6,point("shoot"),true)
	touch(7,point("right_shot"),true)
	expect(g._player(0).fire and g._player(1).fire,"manual triggers on both sides")
	g.action("auto_fire")
	await draw()
	auto_controls()
	expect(g.triggers.is_empty() and device.r_shoot.is_empty(),"mode switch clears touches")
	touch(6,Vector2.ZERO,false)
	touch(7,Vector2.ZERO,false)
	touch(1,Vector2(167,544),true)
	drag(1,Vector2(167,544),Vector2(55,541))
	touch(2,Vector2(883,341),true)
	drag(2,Vector2(883,341),Vector2(1002,341))
	touch(3,point("cast"),true)
	touch(4,point("right_cast"),true)
	var a=g._player(0)
	var b=g._player(1)
	expect(a.hold and b.hold and a.move.x<-.95 and b.move.x>.95,"local independent gestures")
	device._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	expect(g.stick<0 and device.r_stick<0 and g.holds.is_empty() and device.r_charge.is_empty(),"focus loss releases fingers")
	ticks=g.sim.tick
	await set_format(1080,2340)
	g._process(.1)
	expect(device.needs_landscape() and g.sim.tick==ticks,"two-player rotation protection")
	await tap("menu")
	expect(g.screen=="menu" and not device.needs_landscape(),"exit return")
	print("handset ",checks," checks, ",errors," errors")
	g.audio.silence()
	var until=Time.get_ticks_msec()+312
	while Time.get_ticks_msec()<until:await process_frame
	device.free()
	device=null
	g=null
	page=null
	await process_frame
	quit(1 if errors else 0)
