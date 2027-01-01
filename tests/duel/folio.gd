extends SceneTree
## Hit geometry and continuity checks for the painted sheet, with no real saves.
const Game=preload("res://rift/Rift.tscn")
var m
var checks=0
var failures=0
func _initialize():run.call_deferred()
func check(value,label):
	checks+=1
	if value:return
	failures+=1
	printerr("FAIL ",label)

func draw_now():
	m.ui.queue_redraw()
	await process_frame
	await process_frame

func hit(id:String):
	for item in m.ui.hits:
		if item[0]==id:return item[1]
	return Rect2()

func usable(label:String):
	var ids={}
	for entry in m.ui.hits:
		var id=entry[0]
		var rect:Rect2=entry[1]
		check(not ids.has(id),label+" unique "+id)
		ids[id]=true
		check(Rect2(0,0,1600,900).encloses(rect),label+" in bounds "+id)
		if id=="turn":continue
		check(m.ui.hit_at(rect.get_center())==id,label+" reachable "+id)
	return ids

func touch(id:String):
	var r:Rect2=hit(id)
	check(r.has_area(),"found "+id)
	if r.has_area():
		m._press(7,r.get_center(),true)
		m._press(7,r.get_center(),false)

func menu_hints():
	var page=m.ui
	var tips=page.menu_tips
	var motion=InputEventMouseMotion.new()
	motion.position=hit("arts").get_center()
	m._input(motion)
	check(tips.visible_id(page)=="","no flash while passing over a button")
	m.clock+=.4
	check(tips.visible_id(page)=="arts","hover reveals charge hint")
	for i in 6:
		m.action("pick"+str(i))
		check(tips.content(m,"arts")[0]==page.R.DESC[i].trim_suffix("。"),"hero-specific hint "+str(i))
		check(tips.note(i,false)==page.R.ART_HINT[i],"compact touch hint "+str(i))
	m.action("pick0")
	await draw_now()
	var r:Rect2=hit("bomb_card")
	motion.position=r.get_center()
	m._input(motion)
	check(tips.visible_id(page)=="","moving on clears the previous hint")
	m.clock+=.4
	await draw_now()
	check(tips.visible_id(page)=="bomb_card" and "按 X" in tips.content(m,"bomb_card")[0],"combat X and preview F3 are distinct")
	check(page.hit_at(r.get_center())=="bomb_card" and page.hit_at(hit("arts").get_center())=="arts","tips never take clicks")
	m._key(KEY_TAB)
	check(tips.visible_id(page)=="mode0","Tab shows hints without waiting")
	tips.pad=true
	check(tips.content(m,"demo")[1]=="X" and tips.content(m,"study")[1]=="LB","pad shortcuts")
	var key=InputEventKey.new()
	key.keycode=KEY_TAB
	key.pressed=true
	m._input(key)
	check(not tips.pad and tips.content(m,"study")[1]=="V","restore keyboard hints")
	motion.position=hit("turn").get_center()
	m._input(motion)
	check(tips.visible_id(page)=="" and page.keyboard=="","pointer takes over")
	m.clock+=.8
	check(tips.visible_id(page)=="turn","delayed drag tip")
	m.clock+=2.
	check(tips.visible_id(page)=="","drag tip self-dismisses")
	touch("settings")
	await draw_now()
	check(tips.target=="" and not tips.show_notes(m),"modal clears hints")
	touch("back")
	await draw_now()
	page.cursor=Vector2(-10,-10)

func sweep():
	var room=m.world
	var a=room.actor
	var cam=room.stage.camera
	var center=room.spin
	var width=m.get_viewport().get_visible_rect().size.x
	var points=[preload("res://rift/presentation/jian.gd").TIP,preload("res://rift/presentation/jian.gd").END]
	var lo=1600.
	var hi=.0
	var bottom=.0
	for i in 72:
		room.spin=i*TAU/72.
		room.spin_time=4.
		room.update_pose(1./60.)
		for point in points:
			var at=cam.unproject_position(a.mount.to_global(point))*1600./width
			lo=minf(lo,at.x)
			hi=maxf(hi,at.x)
			bottom=maxf(bottom,at.y)
			check(at.x>354. and at.x<1020. and at.y<769.,"sword at "+str(i)+" "+str(at))
	print("Sword orbit X ",lo," to ",hi,", Y max ",bottom)
	room.spin=center
	room.update_pose(.0)

func run():
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--test"):
		printerr("pass -- --test to isolate save data")
		quit(2)
		return
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.fade=0.
	var page=m.ui
	await draw_now()
	var ids=usable("selection")
	check(ids.has("watch") and ids.has("turn") and ids.has("demo"),"view, drag, test")
	check(ids.has("bomb_card") and not ids.has("ultimate"),"single ultimate preview")
	await menu_hints()
	check(m.world.stage.sheet,"paper backdrop")
	check(page.PLUM.get_width()>=1600 and page.PLUM.get_height()>=900,"paper resolution")
	check(page.CALLIG.has_char("隙".unicode_at(0)) and page.CALLIG.has_char("剑".unicode_at(0)),"brush glyphs")
	for i in 6:
		var id="pick"+str(i)
		var b:Rect2=hit(id)
		var p=b.get_center()
		check(b.size.x>=128.,"touch target "+id)
		for v in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			check(page.hit_at(p+v*.453*b.size.x)==id,"tip of "+id)
		for vec in [Vector2.ONE,-Vector2.ONE,Vector2(-1,1),Vector2(1,-1)]:
			check(page.hit_at(p+vec*.38*b.size.x)!=id,"open corner of "+id)
		touch(id)
		await draw_now()
		check(m.left==i and m.world.hero==i,"picked "+id)
	# Do not reconstruct the 3D actor or cancel a demonstration on Q/E.
	touch("pick0")
	await draw_now()
	sweep()
	touch("demo")
	for k in 27:m._process(1./60.)
	m._press(9,Vector2(687,467),true)
	m._drag(9,Vector2(777,467),Vector2(90,0))
	m._press(9,Vector2(777,467),false)
	check(page.menu_tips.turned,"no more drag hints after rotating")
	var actor=m.world.actor
	var yaw=m.world.spin
	var age=m.world.demo_age
	var stage=m.stage
	for i in 4:
		if i%2==0:touch("stage+")
		else:m._key(KEY_E)
		await draw_now()
		check(m.stage==(stage+1+i)%4,"arena preview")
		check(actor==m.world.actor and yaw==m.world.spin and age==m.world.demo_age,"preserved pose")
	var focused={}
	for k in range(ids.size()-1):
		m._key(KEY_TAB)
		check(page.keyboard!="" and page.keyboard!="turn","focus skips drag surface")
		focused[page.keyboard]=true
	check(focused.size()==ids.size()-1,"keyboard visits all buttons exactly once")
	page.keyboard=""
	for key in ["settings","help","quit"]:
		touch(key)
		await draw_now()
		ids=usable(key)
		check(ids.has("back") and not ids.has("start"),"modal captures input "+key)
		if key=="help":check(ids.has("lesson") and ids.has("showcase") and ids.has("fire_drill"),"help shortcuts")
		if key=="settings":
			touch("lowfx")
			await draw_now()
			check(m.reduced and m.world.actor.reduced,"no decorative motion")
		touch("back")
		await draw_now()
	touch("mode1")
	await draw_now()
	ids=usable("duo")
	check(not ids.has("level0") and not ids.has("enemy+") and not ids.has("watch"),"manual opponents")
	touch("start")
	await draw_now()
	touch("pick4")
	await draw_now()
	check(m.left==0 and m.right==4 and m.selecting==1,"second player")
	check("按 O" in page.menu_tips.content(m,"bomb_card")[0] and "IJKL" in page.menu_tips.content(m,"start")[0],"second-player hints")
	m._key(KEY_ESCAPE)
	await draw_now()
	check(m.selecting==0 and m.modal=="","back to first player")
	touch("mode2")
	m.checkpoint=2
	m.progress=[2,1,2,0,2,8760]
	m.clears=[2,2,2,1,1,0]
	await draw_now()
	ids=usable("trial")
	check(ids.has("load") and ids.has("level2"),"continue with seal")
	touch("mode3")
	await draw_now()
	ids=usable("practice")
	check(not ids.has("load") and not ids.has("watch"),"practice choices")
	touch("start")
	await draw_now()
	check(not m.world.stage.sheet,"gameplay arena")
	if m.screen=="intro":m.action("skip")
	await draw_now()
	ids=usable("battle")
	check(ids.has("pause"),"pause button")
	touch("pause")
	await draw_now()
	ids=usable("pause")
	check(ids.has("menu") and ids.has("resume"),"pause menu")
	touch("menu")
	await draw_now()
	print("Folio: ",checks," checks; ",failures," failed")
	m.audio.silence()
	OS.delay_msec(270)
	m.free()
	await process_frame
	quit(0 if failures==0 else 1)
