extends SceneTree
## Capture the two in-engine close-ups. Use --fixed-fps 60 --write-movie <file.avi>
## --script tools/rift/companions_reel.gd -- --test, or --test --proof --out <dir>.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=D.R
var proof
var dest
var frame=0
var count=0
var m

func _initialize():run.call_deferred()

func display(snapshot):
	if not proof or snapshot:
		await RenderingServer.frame_post_draw
		if proof:
			root.get_texture().get_image().save_png(dest+"/v%d.png"%count)
			count+=1
	frame+=1

func session(role):
	m.menu()
	m.stage=1
	m._pick(role)
	m._key(KEY_V)
	m.audio.rewind()
	m.ui.hide()
	m.world.clean=true
	return m.world

func scene(s,lens:int,take:int,length:int,start:float,speed:float=1.):
	s.select(take)
	s.point(0)
	var a=s.actor
	for i in length:
		var u=i/float(length-1)
		var k=smoothstep(.0,1.,u)
		var clock=start+i*D.STEP*speed
		var yaw=.0
		var pitch=.0
		match lens:
			0:
				yaw=.24-.59*k
				pitch=.136+.032*k
			1:
				yaw=-.81+1.09*k
				pitch=.144-.091*k
			2:
				yaw=1.035-1.42*k
				pitch=.148+.11*k
			3:
				yaw=.61+.56*k
				pitch=.146+.101*k
			4:
				yaw=-.542+1.974*k
				pitch=.21-.169*k
			5:
				yaw=.659+.136*k
				pitch=.217-.082*k
			6:
				yaw=.402-.24*k
				pitch=.139+.099*k
		var line=Vector3(0,sin(pitch),cos(pitch))
		s.stage.origin=line*22.7
		s.stage.camera.position=s.stage.origin
		s.stage.camera.rotation.x=-pitch
		s.stage.backdrop.position=-line*12.4
		s.stage.backdrop.rotation.x=PI*.5-pitch
		s.yaw=yaw
		s.seek(clock)
		var scale_=.0
		var target=Vector3.ZERO
		match lens:
			0:
				scale_=2.18+.954*k
				target=Vector3(.412,1.29+.47*k,.212)
			1:
				scale_=10.04+.547*k
				var ball=a.prop.transform*(a.keeper.chime.transform*a.keeper.CENTER)
				target=a.prop.position.lerp(ball,.534)
			2:
				scale_=5.415+.521*k
				target=a.pet.transform*Vector3(.0,.142,-.202)
			3:
				scale_=3.352+.457*k
				target=Vector3(-.196,1.209,.283)
			4:
				scale_=12.08+1.02*k
				target=a.prop.position
			5:
				scale_=5.16-1.91*smoothstep(.47,.77,u)
				target=Vector3(-.324,1.323,.494)
			6:
				scale_=3.49-1.29*k
				target=Vector3(.455,1.843-.53*k,.178)
		if lens in [4,5]:
			# Isolate the writing hand in the two detail shots.
			for paper in a.satellites:paper.visible=false
		a.scale=Vector3.ONE*scale_
		a.position=-(a.basis*(a.pivot.transform*target))
		m.audio.preview_step(D.STEP)
		m.audio.study_frame(s,clock-speed*D.STEP)
		m.audio.present(D.STEP,m)
		await display(i in [0,length/4,length/2,3*length/4,length-1])

func run():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):
		quit(2)
		return
	proof=args.has("--proof")
	if proof:
		dest=args[args.find("--out")+1]
		DirAccess.make_dir_recursive_absolute(dest)
	m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	m.music=0
	m.fx=8
	m._apply_options()
	m.ui.cursor=Vector2(-280,-160)
	seed(2004)
	var s=session(R.BEAST)
	await scene(s,0,0,217,.15)
	await scene(s,1,0,168,6.55)
	await scene(s,2,0,218,2.94)
	s=session(R.SEAL)
	await scene(s,3,0,155,.13)
	await scene(s,4,0,141,3.45)
	await scene(s,5,2,208,.0,.849)
	s=session(R.BEAST)
	await scene(s,6,0,157,5.52)
	print("Finished ",frame," frames, ",count," stills.")
	m.audio.silence()
	# Let the audio mixer release any active one-shot on its own thread.
	var end=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end:await process_frame
	m.free()
	await process_frame
	quit()
