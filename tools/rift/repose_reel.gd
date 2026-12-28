extends SceneTree
## Capture the actual portrait rigs, with a camera push-in for the hands.
## Use -- --test [--proof] <absolute-output-dir> and 1600x900.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const SAMPLES=[18,64,112,144,184,208,252,293,340,402,483,548,633,697,737,820,907,1012,1048,1102,1164,1211,1278,1329,1391,1431,1487,1538,1581,1680,1755,1819,1873,1913,1953,1986,2078,2165,2225]
var target:String
var game
var proof:bool
var count:=0

func _initialize():go.call_deferred()

func frame():
	if not proof or count in SAMPLES:
		await process_frame
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		if im.get_size()!=Vector2i(1600,900):
			push_error(str(im.get_size()))
			quit(6)
			return
		var err=im.save_png(target+"/u%04d.png"%count) if proof else im.save_jpg(target+"/u%04d.jpg"%count,.98)
		if err!=OK:
			push_error("Frame "+str(count))
			quit(3)
			return
	if count%300==0:print("Portrait ",count)
	count+=1

func compose(near:float,at:Vector3,span:float,fade:float,lift_angle=.0):
	var w=game.world
	var cam:Camera3D=w.stage.camera
	var focus=w.stage.origin+Vector3(-1.08,.0,.0)+at
	cam.position=cam.position.lerp(focus,near)
	cam.size=lerpf(cam.size,span,near)
	var old=cam.basis.z
	cam.rotation.x+=lift_angle
	cam.position+=22.79*(cam.basis.z-old)
	var page=w.stage.backdrop
	page.rotation.x=PI*.5+cam.rotation.x
	page.position=cam.position-34.7*cam.basis.z
	page.scale=Vector3(16.15*cam.size/9.,1.,9.12*cam.size/9.)
	w.stage.paper.set_shader_parameter("center",6.92+.72*near)
	var off=w.stage.paper.get_shader_parameter("wake_offset")
	off=Vector2.ZERO if w.hero==1 else off
	w.stage.paper.set_shader_parameter("wake_offset",off+Vector2(0.,4.9)*near)
	game.ui.modulate.a=1.-fade

func go():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):quit(2);return
	target=args[-1]
	proof=args.has("--proof")
	DirAccess.make_dir_recursive_absolute(target)
	game=Game.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.ui.cursor=Vector2(-17,-17)
	await process_frame
	game.fade=.0
	game.action("pick1")
	var w=game.world
	w.clock=.0
	for k in 1290:
		var t=k/60.
		w.stage.camera.rotation.x=-.27
		if k==960:game.action("demo")
		game._process(D.STEP)
		# Start in the playable page. Look in as she raises her wrist.
		var in_=smoothstep(.62,2.24,t)
		var close=in_*(1.-smoothstep(5.26,7.73,t))
		var wide=smoothstep(6.1,7.84,t)*(1.-smoothstep(18.81,20.95,t))
		var cloud=smoothstep(12.41,13.98,t)*(1.-smoothstep(14.57,16.21,t))
		var spell=smoothstep(15.63,16.76,t)*(1.-smoothstep(18.73,20.53,t))
		var zoom=close+wide*(1.-close)
		var center=Vector3(.04+.257*smoothstep(7.36,10.26,t)-.46*spell,.23+1.225*close-1.99*cloud+.173*spell,.0)
		compose(zoom,center,6.81-3.95*close-3.92*cloud+.56*spell,smoothstep(.41,1.01,t)*(1.-smoothstep(20.62,21.19,t)),.148*close+.092*wide)
		await frame()
	game.action("pick0")
	w.clock=.0
	for k in 960:
		var t=k/60.
		w.stage.camera.rotation.x=-.27
		game._process(D.STEP)
		var hand=smoothstep(.64,1.95,t)*(1.-smoothstep(4.06,5.91,t))
		var petal=smoothstep(6.75,8.38,t)*(1.-smoothstep(12.19,14.55,t))
		var wide=smoothstep(4.18,5.41,t)*(1.-smoothstep(12.96,14.68,t))
		var zoom=1.-(1.-hand)*(1.-petal)*(1.-wide)
		var center=Vector3(.03+.24*petal,-.14+1.86*hand+2.12*petal,0.)
		compose(zoom,center,8.27-5.48*hand-5.26*petal,smoothstep(.37,.99,t)*(1.-smoothstep(14.42,15.24,t)),.119*hand+.121*petal)
		await frame()
	print("Idle film ",count)
	game.audio.silence()
	OS.delay_msec(266)
	game.free()
	await process_frame
	quit(0 if count==2250 else 4)
