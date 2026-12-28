extends SceneTree
## Deterministic two-lane flight study. Commands use normal movement, including
## turn reversals. Height and speed are automatic. --coast leaves both axes neutral.
## -- --test [--stage 1] [--snaps] [--low] [--match] [--pilot]
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const PERIOD=540
var args=OS.get_cmdline_user_args()
var out="res://.rift-work/flight"
var m
var count=0

func _initialize():go.call_deferred()

func steer(i:int,t:float,scene:int)->Vector2:
	# Slightly different timing on the two banks. Keep long, clean glides
	# between sweeps so the displaced foliage has time to settle.
	var q=t if i==0 else t+.37
	var mirror=1. if i==0 else -1.
	var path=[
		Vector2(400,704),Vector2(397,647),Vector2(452,549),Vector2(380,469),
		Vector2(250,472),Vector2(164,572),Vector2(311,677),Vector2(540,609),
		Vector2(618,451),Vector2(496,424),Vector2(335,543),Vector2(406,657),Vector2(451,693)]
	if scene==2 or scene==3:
		path=[Vector2(400,710),Vector2(264,655),Vector2(157,495),Vector2(211,370),
			Vector2(398,486),Vector2(625,577),Vector2(682,691),Vector2(548,568),
			Vector2(308,452),Vector2(118,411),Vector2(152,532),Vector2(380,638),Vector2(528,691)]
	var k=clampf(q*1.33,.0,path.size()-1.001)
	var j=floori(k)
	var target=path[j].lerp(path[j+1],smoothstep(.0,1.,k-j))
	target.x=400.+(target.x-400.)*mirror
	var p=m.sim.pilots[i]
	return ((target-p.pos)*9./R.SPEED[p.hero]).limit_length()

func _axis(v:Vector2):
	var names=["p1_left","p1_right","p1_up","p1_down"]
	# Reinsert the stick's dead zone before the real input mapper reads it.
	var mapped=v.normalized()*(.5+.5*minf(v.length(),1.))
	var levels=[-mapped.x,mapped.x,-mapped.y,mapped.y]
	for i in 4:
		if levels[i]>.0:Input.action_press(names[i],levels[i])
		else:Input.action_release(names[i])

func _pilot(f:int,scene:int):
	if args.has("--coast"):
		_axis(Vector2.ZERO)
		return
	var u=f/60.
	# First hold still: demonstrate a full low pass with no sticks held.
	var times=[.0,2.18,2.54,2.94,3.39,3.95,4.43,5.1,5.47,6.15,6.59,7.6,9.5]
	var keys=[Vector2.ZERO,Vector2.ZERO,Vector2(-.95,-.08),Vector2(-.85,.09),
		Vector2(.0,.0),Vector2(.48,.0),Vector2(.93,-.05),Vector2(.86,.0),
		Vector2(.0,.0),Vector2(-.92,.04),Vector2(-.19,.0),Vector2.ZERO,Vector2.ZERO]
	var mvt=Vector2.ZERO
	for j in range(1,times.size()):
		if u<times[j]:
			mvt=keys[j-1].lerp(keys[j],smoothstep(times[j-1],times[j],u))
			break
	if scene==2:mvt.x*=-1.
	_axis(mvt)

func _save(name:String):
	await process_frame
	await RenderingServer.frame_post_draw
	var err=root.get_texture().get_image().save_png(out+"/"+name+".png")
	assert(err==OK)

func go():
	if not args.has("--test"):
		quit(2)
		return
	if args.has("--out"):out=args[args.find("--out")+1]
	var snaps=args.has("--snaps")
	var solo=args.has("--pilot")
	if snaps:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var stages=[1,2,0,3]
	if args.has("--stage"):stages=[int(args[args.find("--stage")+1])]
	var frames=PERIOD
	if args.has("--frames"):frames=int(args[args.find("--frames")+1])
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	m.ui.cursor=Vector2(-220,-100)
	m.reduced=args.has("--low")
	await process_frame
	if snaps and solo:
		for k in 30:m._process(D.STEP)
		await _save("menu")
	for scene in stages:
		# Seed the actual match creation. Flight, steering and the game use
		# their normal runtime logic for both neutral and scripted captures.
		seed(int(args[args.find("--key")+1]) if args.has("--key") else (1437+int(scene)))
		if solo:
			if m.touring:m._key(KEY_ESCAPE)
			var id=[0,0,1,2][scene]
			if args.has("--hero"):id=int(args[args.find("--hero")+1])
			m._key(KEY_1+id)
			m.stage=scene
			m._key(KEY_F5)
			if not m.touring or m.live_stage!=scene or m.sim.pilots[0].hero!=id:
				push_error("Flight key handler failed")
				quit(1)
				return
			if not snaps:m._key(KEY_H)
			print("Solo ",scene," role ",id," frame ",count)
			var gust=.0
			var angle=.0
			var drops=0
			var leaves=0
			for f in frames:
				_pilot(f,scene)
				m._process(D.STEP)
				var course=m.world.stage.courses[0]
				var wash=m.world.stage.wakes[0]
				gust=maxf(gust,course.activity.z)
				drops=maxi(drops,wash.water_count)
				leaves=maxi(leaves,wash.leaf_count)
				if scene==1:
					for j in 4:angle=maxf(angle,absf(m.world.stage.foreground.swings[j]))
				if not snaps:await process_frame
				elif f in [20,58,88,111,129,153,170,187,201,229,268,316,349,378,431,477,526]:
					await _save("s%d_%03d"%[scene,f])
					if f==20:m._key(KEY_H)
				count+=1
			print("Response gust=",gust," swing=",angle," spray=",drops," leaves=",leaves)
			_axis(Vector2.ZERO)
			continue
		m.mode=1
		m.left=R.SWORD
		m.right=R.BRIDE
		m.stage=scene
		m._start_match()
		m.action("skip")
		m.sim.waves=args.has("--match")
		m.fade=.0
		print("Stage ",scene," frame ",count)
		for f in frames:
			var input=[]
			for i in 2:input.append({"move":steer(i,f*D.STEP,scene),"fire":m.sim.waves})
			m.sim.advance(input)
			m.world.present(D.STEP)
			if not snaps:
				m.audio.present(D.STEP,m)
				m.ui.queue_redraw()
				await process_frame
			elif f in [15,46,78,105,132,155,180,203,233,269,293,330,357,390,435,468,506,533]:
				m.ui.queue_redraw()
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out+"/s%d_%03d.png"%[scene,f])
			count+=1
	print("Complete ",count)
	m.audio.silence()
	if snaps or DisplayServer.get_name()=="headless":
		# Snapshots simulate several seconds between draws. Wait for the real mixer.
		var deadline=Time.get_ticks_msec()+290
		while Time.get_ticks_msec()<deadline:await process_frame
	await process_frame
	await process_frame
	m.free()
	await process_frame
	quit()
