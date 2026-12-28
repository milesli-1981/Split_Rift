extends SceneTree
## Slow orbit for the phone cut. Use the live geometry, the boss's pattern,
## normal release sounds and bolt_path. Only this camera and clock are special.
## --write-movie ...avi --fixed-fps 60 --script tools/rift/peak_reel.gd -- --test
const D=preload("res://rift/game/duel.gd")
const Item=preload("res://rift/presentation/piece.gd")
const Sound=preload("res://rift/presentation/sound.gd")
const Realm=preload("res://rift/stages/realm.gd")
const F=preload("res://rift/presentation/form.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const DRAW=108
const RELEASE=240
const END=432
var sim=D.new()
var q:D.Piece
var summit:Item
var live=[]
var camera:Camera3D
var screen:MeshInstance3D
var paper:ShaderMaterial
var sound:Sound
var breeze:AudioStreamPlayer

func _initialize():run.call_deferred()

func studio():
	root.msaa_3d=Viewport.MSAA_4X
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("18273b")
	env.glow_enabled=true
	env.glow_intensity=.32
	env.glow_hdr_threshold=1.55
	env.glow_hdr_scale=.69
	env.glow_hdr_luminance_cap=3.
	for i in 7:env.set_glow_level(i,[.35,.65,.28,.12,0.,0.,0.][i])
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.environment=env
	root.add_child(camera)
	paper=ShaderMaterial.new()
	paper.shader=preload("res://tools/rift/peak_studio.gdshader")
	var sky=Realm.BACKS[0].get_image()
	sky.generate_mipmaps()
	paper.set_shader_parameter("sky",ImageTexture.create_from_image(sky))
	screen=F.put(camera,F.primitive("quad"),paper,Vector3.FORWARD*27.)
	sim.summon(sim.pilots[0])
	q=sim.pieces[0]
	summit=Item.new(q)
	root.add_child(summit)
	sound=Sound.new()
	root.add_child(sound)
	sound.mix(.0,1.,.0)
	sound.follow(sim)
	breeze=AudioStreamPlayer.new()
	breeze.stream=preload("res://rift/music/score/ridge.ogg")
	breeze.volume_db=-10.
	breeze.bus="Foley"
	root.add_child(breeze)
	breeze.play()

func clock(i:int)->float:
	var lock=1.35-D.WINDUP
	if i<DRAW:return lerpf(.55,lock,float(i)/DRAW)
	if i<RELEASE:return lerpf(lock,1.35,float(i-DRAW)/(RELEASE-DRAW))
	var dt=float(i-RELEASE)
	return 1.35+dt*.00349+.1103*pow(dt/192.,2.)

func play(i:int):
	var t=clock(i)
	sim.time=t
	q.age=t
	sim._boss(q)
	summit.sync(q,t)
	if q.step>0 and live.is_empty():
		for bolt in sim.pieces:
			if bolt.kind!=D.BOLT:continue
			var piece=Item.new(bolt)
			live.append([bolt,piece])
			root.add_child(piece)
		print("Launch ",i,"   ",live.size()," swords")
	for pair in live:
		var o=pair[0]
		o.age=t-1.35
		o.pos=D.bolt_path(o.start,o.velocity,o.style,o.variant,o.age)
		pair[1].sync(o,t)
	# Look over the grip first. Swing level before the outer blades fan out.
	var level=smoothstep(-35.,210.,float(i))
	var settle=smoothstep(294.,466.,float(i))
	var angle=lerpf(-.386,.0,level)+.39*settle
	var tilt=-.231+.238*level-.18*settle
	var wide=smoothstep(.834,1.269,t)*(1.-smoothstep(1.788,2.165,t))
	var follow=smoothstep(1.046,1.299,t)*(1.-smoothstep(1.715,2.117,t))
	var shift=D._boss_at(1.35)-q.pos
	if not live.is_empty():shift=live[2][0].pos-q.pos
	var offset=Vector2(lerpf(-16.,.0,wide),lerpf(-3.,4.,wide))+Vector2(.87,.53)*shift*follow
	var focus=Realm.lane(q.side,q.pos+offset,.22)
	camera.basis=FACE*Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,tilt)
	camera.position=focus+camera.basis.z*12.
	camera.size=lerpf(3.087,4.308,wide)
	screen.scale=Vector3(camera.size*1.81,camera.size*1.012,1.)
	paper.set_shader_parameter("pan",Vector3(angle,wide,float(i)/END))

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	studio()
	play(0)
	await process_frame
	for i in END:
		play(i)
		await process_frame
	var ok=q.step==1 and live.size()==5 and q.salvo.is_empty()
	print("Complete ",END,"   ",ok)
	sound.silence()
	breeze.stop()
	await process_frame
	await process_frame
	for n in [summit,camera,breeze,sound]:n.free()
	for pair in live:pair[1].free()
	await process_frame
	quit(0 if ok else 1)
