extends SceneTree
## -- --test --paper-bride, the same charge and presentation as the shortcut.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Sound=preload("res://rift/presentation/sound.gd")
var m
var faults=0
var bells=[]
var poses=0
var captures=0
var frame=0
func _initialize():go.call_deferred()
func check(ok,label):
	if ok:return
	faults+=1
	if faults<7:printerr("FAIL ",frame," ",label)

func go():
	var args=OS.get_cmdline_user_args()
	if not (args.has("--test") and args.has("--paper-bride")):
		quit(2)
		return
	var film=args.has("--film")
	var dodge=args.has("--dodge")
	var out=args[args.find("--out")+1] if args.has("--out") else ""
	if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
	m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	m.ui.cursor=Vector2(-1000.,-65.)
	if not args.has("--mix"):m.music=0
	m.reduced=args.has("--low")
	m._apply_options()
	m.world.reduced=m.reduced
	m.fade=.0
	check(m.quiet_test and m.auto_tier==2 and m.left==R.BRIDE and m.lantern_preview,"no save, normal two-tier release")
	await process_frame
	for k in 298:
		frame=k
		if dodge:
			# Use the ordinary joystick path. The first stack should remain
			# over the canal as she arcs right, then back across the lane.
			m.stick=0
			m.stick_vec=Vector2.ZERO
			if k>=75 and k<113:
				var u=(k-75)/38.
				m.stick_vec=Vector2(.89,-.32+.21*u)*sin(PI*u)
			if k>=146 and k<210:
				var u=(k-146)/64.
				m.stick_vec=Vector2(-.87,.39-.46*u)*sin(PI*u)
		var head=m.audio.head
		m._process(D.STEP)
		while head!=m.audio.head:
			var voice=m.audio.voices[head]
			if voice.stream==Sound.BANK.soul_bell:
				bells.append([m.sim.tick,voice.bus])
				print("BELL ",frame," tick ",m.sim.tick," dB ",voice.volume_db," pitch ",voice.pitch_scale)
			head=(head+1)%m.audio.voices.size()
		var p=m.sim.pilots[0]
		var flock=m.world.paper_wind[0]
		check(flock.visible==p.has_paper(m.sim.tick) and flock.visible==m.world.close_paper.visible,"both views share the same fall after release")
		var guide=m.world.guides[0]
		check(guide.visible and m.world.close_guide.visible and m.world.close_guide.pose==guide.pose,"same attendant in both views")
		if k in [18,53,125]:
			for pair in [[guide,flock],[m.world.close_guide,m.world.close_paper]]:
				var source=pair[0].pin
				var pins=pair[1].pins
				check(Vector2(source.x,source.y).distance_to(Vector2(pins.x,pins.y))<.0001,"paper leaves attendant")
		if k in [71,143]:check(is_equal_approx(flock.state.z,D.PAPER_LEAD*D.STEP),"burst coincides with the bell")
		if k==185:check(flock.visible and not p.charging and p.cast_level==0,"paper settles behind the departing parasol")
		if dodge and k==110:check(p.pos.x>560 and flock.state.x< -1.6,"she leaves the first stack behind")
		if dodge and k==189:check(p.pos.x<390 and flock.state.x>1.7,"she passes the second stack")
		if k==245:check(not flock.visible,"no lingering particle pool")
		if k>=D.Guide.PICKUP-1 and k<144:
			check(flock.is_visible_in_tree() and flock.multimesh.visible_instance_count>=20,"live paper particles")
			poses+=1
		if not film and not out.is_empty() and k in [0,4,7,12,15,17,18,20,24,32,45,49,52,53,54,61,67,70,71,73,77,80,84,90,100,110,116,122,124,125,126,131,136,142,143,145,148,151,154,156,161,169,177,189,203,214,227,245,266,287]:
			m.ui.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(out+"/"+str(k)+".png")==OK,"capture")
			captures+=1
		elif film or k%72==0:await process_frame
	check(bells==[[72,&"Lane0"],[144,&"Lane0"]],"one audible chime at each threshold")
	check(poses==126 and m.sim.pilots[0].casts==1,"one real cast")
	print("Paper charge ",bells," poses ",poses," captures ",captures," errors ",faults)
	m.audio.silence()
	var until=Time.get_ticks_msec()+280
	while Time.get_ticks_msec()<until:await process_frame
	m.free()
	await process_frame
	quit(int(faults>0))
