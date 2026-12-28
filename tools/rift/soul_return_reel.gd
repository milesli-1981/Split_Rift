extends SceneTree
## A first-wave tap, the same input in slow motion, and F3 > 1 > X.
## The only camera override is in the second pass. Crop the field at
## x=0 in the two live views and x=400 in the central close-up.
const Entry=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Realm=preload("res://rift/stages/realm.gd")
var m
var folder=""
var n=0
var errors=0
var knocks=0
var first=[]
var arrivals=[]
var check_frames=[]
var captured=[]
func check(condition,what):
	if condition:return
	errors+=1
	if errors<10:printerr("FAIL ",what)
func _initialize():go.call_deferred()
func cue(kind,side,pos,_info):
	if side!=0:return
	if kind==&"soul_home":
		knocks+=1
		arrivals.append([m.sim.tick,pos])
	if kind in [&"soul_home",&"shoot",&"cast",&"bomb",&"unfurl",&"clear"]:
		print(n," / ",m.sim.tick," ",kind," ",pos)
func init_flight():
	m.sim.cue.connect(cue)
	m.stick=99
	m.stick_vec=Vector2.ZERO
	m.fade=.0
	m.world.local_clock=.0
	m.ui.visible=false
	knocks=0
	captured.clear()
func shot(title,tick):
	if folder!="" and (tick not in check_frames or tick in captured):return
	await process_frame
	if folder!="":
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.save_jpg(folder+"/"+title+("%03d"%tick)+".jpg",.985)
		captured.append(tick)
func inspect():
	var g=m.sim
	var p=g.pilots[0]
	var soul=m.world.souls[0]
	var a=m.world.actors[0]
	var box=a.chest
	if p.soul_start<0:
		check(not soul.visible and box.answer==.0,"idle or X")
		return
	var age=g.tick-p.soul_arrival
	if g.tick==p.soul_start:print(n," / ",g.tick," start ",p.soul_from," arrival ",p.soul_arrival," canopy ",p.soul_umbrella)
	if age<22:
		check(soul.visible and soul.tip.is_finite() and soul.destination.is_finite(),"valid curve")
		check(soul.tip.x>=-4. and soul.tip.x<=4.,"stays within own lane")
	check(box.gate==.0 and box.untie==.0 and not box.guests.visible,"wedding waits for X")
	if age==0:
		var target=a.transform*a.pivot.transform*box.mouth
		check((soul.transform*soul.tip).distance_to(target)<.0001 and box.intake>.99,"touch the moving aperture")
	if age==3:
		check(box.answer>.95 and box.rattle>.95,"first tap")
		var lamp=a.guide
		for q in g.pieces:
			if q.kind==D.FAN and q.side==0 and not q.fan_back():lamp=m.world.views[q.uid].guide
		if DisplayServer.get_name()!="headless":
			check(lamp.paper.get_instance_shader_parameter("ritual").z>.95,"live umbrella answers")
	if age==10:check(box.rattle>.25 and box.rattle<.45,"second tap")
	if age==35:check(absf(box.height-box.TRAILING)<.10 and box.answer==.0 and box.intake==.0,"trailing at rest")
func ordinary(near:bool):
	m.action("menu")
	seed(21780)
	m.left=R.BRIDE
	m.right=R.QIN
	m.stage=1
	m.action("practice")
	m.action("dummy")
	m.action("skip")
	init_flight()
	var p=m.sim.pilots[0]
	check_frames=[117,150,162,173,178,185,191,198,205,211,215,219,222,226,229,235,240,244,254,269]
	for i in 282:
		if i==142:m.pending_shot[0]=true
		m.stick_vec=Vector2.RIGHT if i>=171 and i<191 else Vector2.ZERO
		if i>=232 and i<252:m.stick_vec=Vector2.LEFT
		var repeats=2 if near and i>=136 else 1
		for sample in repeats:
			m._process(D.STEP/repeats)
			if sample==repeats-1:inspect()
			if near:
				if i<136:continue
				var camera=m.world.stage.camera
				var v=i+sample*.5
				var into=smoothstep(170.,222.,v)
				var centre=Vector2(350.,414.).lerp(Vector2(520.,704.),into)
				centre.x-=156.*smoothstep(232.,254.,v)+27.*sin(PI*into)
				camera.size=lerpf(4.02,2.55,smoothstep(179.,223.,v))+.81*smoothstep(236.,272.,v)
				camera.position=Realm.lane(0,centre,16.)
			await shot("detail" if near else "field",i)
			n+=1
	var state=[p.kills,p.score,p.sent,p.soul_from,p.soul_arrival]
	if near:check(state==first and arrivals[0]==arrivals[1],"same input, same landing in slow motion")
	else:first=state
	print(n," normal ",near," ",state)
	check(p.kills>0 and knocks==1,"one echo in a chain")
func procession():
	m.action("menu")
	m.left=R.BRIDE
	m.stage=1
	m.action("study")
	m._key(KEY_F3)
	seed(201881)
	m._key(KEY_1)
	init_flight()
	var p=m.sim.pilots[0]
	var contact=-1
	check_frames=[46,82,109,121,134,142,151,159,162,188,209,222,232,240,250,262,286,310,350]
	for i in 366:
		m.stick_vec=Vector2.RIGHT if i>=84 and i<106 else Vector2.ZERO
		if i>=160 and i<182:m.stick_vec=Vector2.LEFT
		if i==192:m._key(KEY_X)
		m._process(D.STEP)
		inspect()
		if p.cleared>0 and contact<0:contact=i
		await shot("wedding",i)
		n+=1
	check(knocks==1 and p.bombs_cast==1 and contact==192+D.CONTACT[R.BRIDE],"X with separate wedding timing")
	print(n," wedding at ",contact," cleared ",p.cleared)
func go():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):quit(2);return
	if args.has("--snaps"):
		folder=args[args.find("--out")+1]
		DirAccess.make_dir_recursive_absolute(folder)
	m=Entry.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	m.auto_fire=false
	m.touch_ui=false
	m.reduced=false
	m.ui.cursor=Vector2(-800.,-800.)
	await ordinary(false)
	await ordinary(true)
	await procession()
	m.audio.silence()
	for i in (22 if folder!="" else 6):await process_frame
	m.free()
	for i in 3:await process_frame
	print("Soul return ",n," frames, ",errors," failures")
	quit(0 if n==940 and not errors else 1)
