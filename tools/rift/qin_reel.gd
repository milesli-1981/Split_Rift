extends SceneTree
## Record the playable qin rig, followed by one normal release and F3.
## Godot --fixed-fps 60 --write-movie <file.avi> --script tools/rift/qin_reel.gd -- --test
## Add --proof --out <folder> for key frames instead of a movie.
## --pair captures the matching angles for the portrait split view.
## --hem follows the draped lap and rear panels with a square safe area.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=D.R
var m
var proof=false
var pair=false
var folder
var snap=0
var total=0

func _initialize():run.call_deferred()

func capture(keep):
	if not proof or keep:
		# Wait for this exact pose to reach the framebuffer. Advancing
		# on process_frame skips the first pose and ends on an empty stage.
		await RenderingServer.frame_post_draw
		if proof:
			var im=root.get_texture().get_image()
			im.save_png(folder+"/v%d.png"%snap)
			snap+=1
	total+=1

func studio():
	m.menu()
	m.stage=1
	m._pick(R.QIN)
	m._key(KEY_V)
	m.audio.rewind()
	m.ui.hide()
	m.world.clean=true
	return m.world

func shoot(s,take,frames,begin,lens):
	s.select(take)
	s.point(0)
	for i in frames:
		var u=i/float(frames)
		var age=begin+i*D.STEP
		var ramp=smoothstep(.0,1.,u)
		var yaw=.48
		var height=.255
		var target=Vector3(0.,1.25,.075)
		match lens:
			0:
				yaw=.36+.98*ramp
				height=.249-.166*ramp
				s.zoom=1.39+.061*ramp
				target.x=.045
			1:
				yaw=-.33+.47*ramp
				height=.55-.213*ramp
				s.zoom=2.86-.23*ramp
				target=Vector3(.079+.053*ramp,1.248,.275)
			2:
				yaw=.61-.311*ramp
				height=.239+.134*ramp
				s.zoom=1.46-.255*smoothstep(.43,.79,u)
				target=Vector3(.08,1.225,.109)
			3:
				yaw=-.531+.338*ramp
				height=.28
				s.zoom=1.25+.199*ramp
			4:
				yaw=-.65+.79*ramp
				height=.34-.106*ramp
				s.zoom=1.384+.116*ramp
				target=Vector3(.065,1.26,.11)
			5:
				yaw=.162+.904*ramp
				height=.385-.246*ramp
				s.zoom=2.424-.137*ramp
				target=Vector3(.02,.985,.157)
			6:
				yaw=1.46+1.66*ramp
				height=.142+.609*ramp
				s.zoom=2.18-.811*ramp
				target=Vector3(.0,.947+.311*ramp,-.061)
			7:
				yaw=.593-.301*ramp
				height=.264+.096*ramp
				s.zoom=1.436-.148*ramp
				target=Vector3(.07,1.264,.09)
		if pair:
			match lens:
				0:
					yaw=-.395+.49*ramp
					height=.73-.23*ramp
					s.zoom=3.67-.84*ramp
					target=Vector3(-.202+.173*ramp,1.246,.274)
				1:
					yaw=-.693+.338*ramp
					height=.347-.108*ramp
					s.zoom=1.274+.133*ramp
					target=Vector3(.067,1.249,.102)
				2:
					yaw=-.203+.254*ramp
					height=.49+.27*ramp
					s.zoom=2.39+.532*ramp
					target=Vector3(-.023,1.241,.335)
				3:
					yaw=-.123+.165*ramp
					height=.52-.178*ramp
					s.zoom=2.15-.345*ramp
					target=Vector3(.056,1.244,.269)
		s.zoom*=2.69/s.QIN_SCALE
		s.yaw=yaw
		s.seek(age)
		var line=Vector3(0,sin(height),cos(height))
		s.stage.camera.position=line*22.7
		s.stage.camera.rotation.x=-height
		s.stage.backdrop.position=-line*12.4
		s.stage.backdrop.rotation.x=PI*.5-height
		var a=s.actor
		# Frame around the seat, retaining all flight and cloth motion.
		var pivot=a.qin_player.ensemble.transform*target
		var shift=a.basis*(a.pivot.transform*pivot if lens>=4 else pivot)
		a.position=-shift
		if lens==2 and not pair:a.position.y+=.19
		if not proof:
			m.audio.preview_step(D.STEP)
			m.audio.study_frame(s,age-D.STEP)
			m.audio.present(D.STEP,m)
		var poses=[0,99,150,frames-1] if lens==0 else [0,88,137,frames-1]
		if lens==2:poses=[0,98,118,129,141,frames-1]
		if lens==3:poses=[0,78,frames-1]
		if lens>=4:poses=[0,roundi(frames*.333),roundi(frames*.667),frames-1]
		await capture(i in poses)

func run():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):
		quit(2)
		return
	proof=args.has("--proof")
	pair=args.has("--pair")
	if proof:
		folder=args[args.find("--out")+1]
		DirAccess.make_dir_recursive_absolute(folder)
	m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	m.music=0
	m.fx=8
	m._apply_options()
	m.ui.cursor=Vector2(-280,-160)
	seed(21514)
	var s=studio()
	if args.has("--hem"):
		await shoot(s,0,185,.0,4)
		await shoot(s,0,197,185*D.STEP,5)
		await shoot(s,1,244,.23,6)
		await shoot(s,0,191,5.69,7)
		finish()
		return
	await shoot(s,0,264,.0,0)
	await shoot(s,0,201,4.4,1)
	await shoot(s,2,192,.0,2)
	if pair:
		await shoot(s,5,173,.0,3)
		finish()
		return
	m.ui.show()
	m.menu()
	m.stage=1
	m.mode=1
	m.left=R.QIN
	m.right=R.SWORD
	m._start_match()
	m.action("skip")
	m.sim.waves=true
	m.fade=.0
	for i in 258:
		var t=i*D.STEP
		var drag=Vector2(.51*cos(3.04*t),.24*sin(4.37*t))
		m.sim.advance([{"move":drag,"fire":true,"hold":i>=41 and i<133},{"fire":true}])
		m.world.present(D.STEP)
		m.audio.present(D.STEP,m)
		m.ui.queue_redraw()
		await capture(i in [15,117,157,206])
	print("Live casts ",m.sim.pilots[0].casts)
	m.menu()
	m.mode=0
	m.stage=1
	m._pick(R.QIN)
	m._key(KEY_F3)
	for i in 247:
		if i==46:m._key(KEY_X)
		m._process(D.STEP)
		await capture(i in [13,65,85,86,102,167])
	print("Cleared ",m.sim.pilots[0].cleared)
	s=studio()
	await shoot(s,5,173,.0,3)
	finish()

func finish():
	print("Complete ",total)
	m.audio.silence()
	m.free()
	quit()
