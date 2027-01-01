extends SceneTree
## Launch with -- --test --red-thread. No synthetic fire, time scale or
## camera changes. Use --write-movie ... --fixed-fps 60 for a clean take.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
var m
var frame:int
var contacts=[]
var land=-1
var hit=-1
var hits=0
var released=-1
var frames=0
var failures=0

func _initialize():go.call_deferred()

func check(ok,label):
	if ok:return
	failures+=1
	if failures<8:printerr("FAIL ",frame," ",label)

func cue(kind,lane,_pos,info):
	if kind==&"reflect":
		contacts.append([frame,lane,info.rally,info.pursuit])
		if info.pursuit:check(info.hero==R.BRIDE and info.target==1,"owner")
	elif kind==&"land" and info.kind==D.EXTRA:land=frame
	elif kind==&"hurt":
		hit=frame
		hits+=1
		check(lane==1 and info.amount==3,"one hit to the opponent")

func go():
	var args=OS.get_cmdline_user_args()
	if not (args.has("--test") and args.has("--red-thread")):
		quit(2)
		return
	var movie=args.has("--film")
	var out=args[args.find("--out")+1] if args.has("--out") else ""
	if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
	var low=args.has("--low")
	m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	m.ui.cursor=Vector2(-1200.,-80.)
	m.music=0
	m.reduced=low
	m._apply_options()
	m.world.reduced=low
	m.fade=.0
	m.sim.cue.connect(cue)
	m.sim.extra_release.connect(func(side,hero):
		check(released<0 and side==0 and hero==R.BRIDE,"one launch on the breaker's side")
		released=frame)
	check(m.quiet_test and m.left==R.BRIDE and m.right==R.SWORD and m.fire_drill==1,"no-save F4 shortcut")
	await process_frame
	for k in 486:
		frame=k
		m._process(D.STEP)
		if frame>=357 and frame<=470:
			var heads=[]
			for q in m.sim.pieces:
				if q.kind!=D.EXTRA:continue
				check(q.twin_flower(),"stolen fire")
				var view=m.world.views.get(q.uid)
				if not view or not view.lily:continue
				var pos=q.pos+Vector2(800.*q.side,0.)
				heads.append(pos)
				check(view.lily.is_visible_in_tree() and view.lily.petals.visible,"no missing frames")
			if hit<0:check(heads.size()==2,"two live flowers in flight")
			if not heads.is_empty():
				var a=heads.front()
				var b=heads.back()
				var mid=(a+b)*.5
				print("PETAL ",frame," ",roundi(mid.x)," ",roundi(mid.y)," ",roundi(a.x)," ",roundi(a.y)," ",roundi(b.x)," ",roundi(b.y))
				if a.x>800. and land<0:land=frame
				if k==357:check(a==b and a.x<800.,"share one impact")
				if k==386:check(a.x<800. and b.x<800. and a.distance_to(b)>108.,"open on the left")
		if not movie and not out.is_empty() and k in [348,356,357,359,360,362,365,368,370,372,376,380,384,386,389,393,396,399,402,405,409,414,417,420,423,426,428,430,432,434,436,438,440,442,444,447,450,464,476]:
			m.ui.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(out+"/"+str(k)+".png")==OK,"write frame")
			frames+=1
		elif movie or k%72==0:await process_frame
	check(contacts==[[128,1,1,false],[214,0,2,false],[291,1,3,false],[357,0,3,true]],"three rallies and a conversion")
	check(released==389 and land>released and hit>land and hits==1,"bloom, release, divide, one hit")
	print("Red thread ",contacts," launch ",released," divide ",land," hit ",hit," captures ",frames," errors ",failures)
	m.audio.silence()
	var until=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<until:await process_frame
	m.free()
	await process_frame
	quit(int(failures>0))
