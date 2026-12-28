extends SceneTree
## Isolated camera check for the swordsman's past self. MovieWriter at
## 60 fps. Real time, then 240 / 300 poses per second without the trail.
const Actor=preload("res://rift/presentation/prime_actor.gd")
const FULL=102
const SLOW=270
const DETAIL=246
const HOLD=18
const PAPER=Color("12232d")
var actor:Actor
var fade:TextureRect

func _initialize():run.call_deferred()

func studio():
	root.msaa_3d=Viewport.MSAA_4X
	actor=Actor.new()
	root.add_child(actor)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=PAPER
	actor.camera.environment=env
	# In play the upper body vanishes into clouds below the sash.
	var ramp=GradientTexture2D.new()
	ramp.fill_from=Vector2(.5,0.)
	ramp.fill_to=Vector2(.5,1.)
	ramp.gradient=Gradient.new()
	ramp.gradient.colors=PackedColorArray([Color(PAPER,0.),PAPER,PAPER])
	ramp.gradient.offsets=PackedFloat32Array([0.,.53,1.])
	fade=TextureRect.new()
	fade.texture=ramp
	fade.position=Vector2(0.,620.)
	fade.size=Vector2(1600.,280.)
	root.add_child(fade)

func frame_at(i:int):
	var close=i>=FULL+SLOW
	var t=.1+i/60.
	if close:
		var k=i-FULL-SLOW
		t=.578+(k-clampi(k-150,0,HOLD))/300.
	elif i>=FULL:
		t=.425+(i-FULL)/240.
	actor.pose(t,false)
	actor.wake.mesh.hide()
	fade.visible=not close
	if close:
		# Track translation only. A fixed viewing direction keeps all
		# rotation in the actual actor, including the hold at 1.078 s.
		var elbow:Vector3=actor.right.get_shader_parameter("elbow")
		var focus=actor.hand.origin.lerp(elbow,.22)
		actor.camera.fov=10.6
		actor.camera.look_at_from_position(focus+Vector3(-420.,560.,1320.),focus)

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	studio()
	await process_frame
	var count=FULL+SLOW+DETAIL+HOLD
	for i in count:
		frame_at(i)
		await process_frame
	print("Complete ",count)
	await process_frame
	actor.free()
	fade.free()
	await process_frame
	quit()
