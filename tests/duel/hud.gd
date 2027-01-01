extends SceneTree
## Render the combat UI over a transparent SubViewport. This tests the real
## alpha channel without depending on the changing colours of the arena.
const Game=preload("res://rift/Rift.tscn")
const UI=preload("res://rift/ui/interface.gd")
const D=preload("res://rift/game/duel.gd")
var checks=0
var failed=0
var m
var layer
var canvas

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",label)

func paint():
	m.ui.queue_redraw()
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return layer.get_texture().get_image()

func painted(image:Image,rect:Rect2i)->int:
	var count=0
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if image.get_pixel(x,y).a>.01:count+=1
	return count

func verify_clear(image:Image,timer:bool):
	for i in 2:
		var corner=Rect2i(0 if i==0 else 1274,0,326,64)
		var gap=Rect2i(326 if i==0 else 870,0,404,64)
		var sky=Rect2i(0 if i==0 else 822,64,778,173)
		check(painted(image,corner)>2000,"portrait, health and talismans")
		check(painted(image,gap)==0,"transparent above the centre of each lane")
		var count=painted(image,sky)
		if count>0:
			print("Side ",i," tick ",m.sim.tick," ink ",count," pixels in ",image.get_region(sky).get_used_rect())
		check(count==0,"no overlay over incoming lanes or former combo panels")
	# Ignore the thin seam shared by the two arenas.
	var time_ink=painted(image,Rect2i(730,0,48,54))+painted(image,Rect2i(822,0,48,54))
	check((time_ink>100) if timer else (time_ink==0),"clock only for timed matches")

func same_ink(image:Image,baseline:Image,box:Rect2i):
	return image.get_region(box).get_data()==baseline.get_region(box).get_data()

func verify_aspect_rings():
	var s=m.sim
	var faces=[Rect2i(3,1,64,62),Rect2i(1533,1,64,62)]
	var empty=await paint()
	s.pilots[0].aspect_points=1
	var marked=await paint()
	check(not same_ink(marked,empty,faces[0]),"one mark appears on its owner's portrait")
	check(same_ink(marked,empty,faces[1]),"no mark on the opponent")
	# Insert two active bodies without the temporary entrance cards.
	var bodies=[]
	for side in 2:
		var q=s.make(1-side,D.BOSS,Vector2(412,149))
		q.style=s.pilots[side].hero
		q.owner=side
		q.life=10.
		q.age=3.+side*2.
		bodies.append(q)
	var both=await paint()
	verify_clear(both,true)
	for side in 2:check(not same_ink(both,marked,faces[side]),"on-station clock "+str(side))
	bodies[0].age+=2.
	var later=await paint()
	check(not same_ink(later,both,faces[0]),"first clock moved")
	check(same_ink(later,both,faces[1]),"second clock stayed put")
	s.pieces.erase(bodies[0])
	var one=await paint()
	check(same_ink(one,marked,faces[0]),"first owner's earned mark returns")
	check(same_ink(one,later,faces[1]),"second clock survives first expiry")
	s.pieces.erase(bodies[1])
	s.pilots[0].aspect_points=0

func verify_charge():
	var players=m.sim.pilots
	var previous=[players[0].pos,players[1].pos]
	for i in 2:
		var p=players[i]
		p.pos=Vector2(400,520 if i==0 else 819)
		p.energy=30 if i==0 else 0
		p.charging=false
		p.charge=D.R.CHARGE[p.hero]*(1.5 if i==0 else .68)
		p.tier=1 if i==0 else 0
	# The status strip remains visible behind a pilot at the bottom edge.
	var baseline=await paint()
	for p in players:p.charging=true
	var image=await paint()
	for i in 2:
		var p=players[i]
		var x=int(p.pos.x)+800*i
		var y=int(p.pos.y)
		# Charging alone should never paint a circle around the hit core.
		check(same_ink(image,baseline,Rect2i(x-60,y-60,120,42)),"no charging arc above")
		check(same_ink(image,baseline,Rect2i(x-60,y+18,120,42)),"no charging arc below")
		for edge in [-52,52]:
			check(same_ink(image,baseline,Rect2i(x+edge-7,y-17,14,34)),"no charging arc beside")
		check(same_ink(image,baseline,Rect2i(x-14,y-14,28,28)),"no hit marker while charging")
		var bar=Rect2i(x-(67 if i==0 else 32),y+(72 if i==0 else -90),65,13)
		check(same_ink(image,baseline,bar),"no floating meter at either edge")
		var corner=Rect2i(66 if i==0 else 1389,35,145,20)
		check(not same_ink(image,baseline,corner),"top gauge tracks charge even at zero qi")
		check(same_ink(image,baseline,Rect2i(3 if i==0 else 1537,1,59,60)),"charge leaves the portrait rings alone")
		p.charging=false
		p.tier=0
		p.charge=0.
		p.pos=previous[i]
		p.energy=30
	image=await paint()
	check(painted(image,Rect2i(333,592,65,13))==0,"nothing drawn under the player on release")
	check(same_ink(image,baseline,Rect2i(66,35,145,20)),"original qi tint restored on release")
	var p=players[0]
	p.charging=true
	p.energy=30
	var before=image
	for stage in 3:
		p.tier=stage
		p.charge=D.R.CHARGE[p.hero]*(stage+.6)
		var in_progress=await paint()
		var zone=Rect2i(71+47*stage,36,44,17)
		check(not same_ink(in_progress,before,zone),"moving front in segment "+str(stage+1))
		p.tier=stage+1
		p.charge=D.R.CHARGE[p.hero]*(stage+1.)
		before=await paint()
		check(not same_ink(before,in_progress,zone),"completed pip in segment "+str(stage+1))
	p.tier=0
	p.charge=.0
	p.charging=false

func verify_flames():
	var sim=m.sim
	var prior=sim.pieces.duplicate()
	sim.pieces.clear()
	for rank in 4:
		for side in 2:
			var q=sim.make(side,D.ORB if rank==0 else D.RETURN,Vector2(116+rank*178,380))
			q.owner=1-side
			q.rally=rank
			q.radius=D.BASE_RADIUS+rank*D.RADIUS_GAIN
			q.scale_hp(3)
			q.hp=1 if side==0 else 3
			q.flash=.09
	var image=await paint()
	for q in sim.pieces:
		var left=int(q.pos.x)+800*q.side-82
		check(painted(image,Rect2i(left,290,164,180))==0,"clear flame, rank %d, hp %d"%[q.rally,q.hp])
		q.flight=.65
		q.transit=.19
		q.home=Vector2(-400 if q.side==1 else 1200,510)
		q.target=Vector2(q.pos.x,D.ENTRY_Y)
		q.fall_to=Vector2(q.pos.x+66,550)
		q.pos=q.cross(1.-q.transit/q.flight)
	sim.pieces[0].pos=Vector2(800,181)
	for rank in [1,2,3]:
		m.world._cue(&"reflect",0,Vector2(367,438),{"pursuit":false,"rally":rank})
	image=await paint()
	for side in 2:
		check(painted(image,Rect2i(30+side*800,84,710,456))==0,"no entry arrows, paths or rebound counters")
	check(image.get_pixel(796,181)==image.get_pixel(796,161),"no divider gem across a flame")
	sim.pieces.clear()
	var art=sim.make(1,D.EXTRA,Vector2(400,370))
	art.style=D.R.SEAL
	art.target=Vector2(400,D.ENTRY_Y)
	art.flight=.6
	art.transit=.3
	image=await paint()
	check(painted(image,Rect2i(1175,90,50,50))>25,"unblockable technique retains its warning")
	check(image.get_pixel(796,181)!=image.get_pixel(796,161),"divider returns when clear")
	art.style=D.R.SWORD
	art.target=Vector2(534.,702.)
	image=await paint()
	check(painted(image,Rect2i(1294,670,80,64))==0,"3D tear has no second HUD marker")
	art.pos=art.target
	art.start=art.target
	art.transit=0.
	art.target=Vector2(534.,310.)
	art.velocity=Vector2.UP*D.PURSUIT_SPEED
	art.step=1
	art.age=.22
	image=await paint()
	var trace=painted(image,Rect2i(1330,303,8,311))
	check(trace>165 and trace<=4*311,"fine upward jade warning at actual lock, %d pixels"%trace)
	var bright=.0
	for x in range(1330,1338):
		for y in range(303,614):bright=maxf(bright,image.get_pixel(x,y).a)
	check(bright>.12 and bright<.8,"jade hint remains translucent, alpha %.3f"%bright)
	check(painted(image,Rect2i(1304,303,25,311))==0 and painted(image,Rect2i(1339,303,25,311))==0,"no wide arrowhead")
	art.age=.42
	image=await paint()
	check(painted(image,Rect2i(1330,303,8,311))==0,"warning gone at release")
	sim.pieces.assign(prior)

func run():
	if not OS.get_cmdline_user_args().has("--test") or DisplayServer.get_name()=="headless":
		printerr("Run with a renderer and -- --test")
		quit(2)
		return
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	m.ui.cursor=Vector2(-300,-200)
	layer=SubViewport.new()
	layer.size=Vector2i(1600,900)
	layer.disable_3d=true
	layer.transparent_bg=true
	layer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(layer)
	canvas=UI.new(m)
	layer.add_child(canvas)
	m.mode=1
	m.left=0
	m.right=1
	m._start_match()
	m.action("skip")
	m.fade=0.
	m.sim.waves=false
	for p in m.sim.pilots:
		p.streak=1.35
		p.chain=12
		p.streak_depth=7
		p.streak_bonus=1025
		p.energy=30
		p.fever=7.
		p.hp=3
		p.score=24000
	var image=await paint()
	verify_clear(image,true)
	for p in m.sim.pilots:
		var centre=Vector2i(p.pos)+Vector2i(800*p.side,0)
		check(painted(image,Rect2i(centre-Vector2i(14,14),Vector2i(28,28)))==0,"no hit marker over pilot "+str(p.side))
	await verify_aspect_rings()
	await verify_charge()
	await verify_flames()
	for i in 2:
		check(painted(image,Rect2i(14 if i==0 else 1228,836,358,59))>950,"stats visible below field")
		var slot=m.ui._bomb_bounds(i)
		for x in [-24.,.0,24.]:
			check(m.ui.hit_at(slot.get_center()+Vector2(x,0))=="bomb"+str(i),"whole talisman group clickable")
		check(m.ui.hit_at(Vector2(slot.get_center().x,D.ENTRY_Y))=="","upper playfield takes no button input")
		m._press(i,slot.get_center(),true)
		m._press(i,slot.get_center(),false)
	m._process(D.STEP)
	for p in m.sim.pilots:check(p.guarded() and p.bombs==1,"click triggers exactly one bomb per player")
	# Once the artwork recedes, the guard timer lives on the portrait and pilot.
	for i in 145:m._process(D.STEP)
	image=await paint()
	verify_clear(image,true)
	m.menu()
	m.mode=0
	m._key(KEY_F4)
	m.fade=0.
	image=await paint()
	verify_clear(image,false)
	check(m.ui.hit_at(m.ui._bomb_bounds(1).get_center())=="","remote side cannot be triggered")
	m.action("menu")
	layer.free()
	m.audio.silence()
	# The mixer is on a real-time clock, even under a fixed-frame capture.
	var end=Time.get_ticks_msec()+408
	while Time.get_ticks_msec()<end:await process_frame
	m.free()
	await process_frame
	print("HUD ",checks," checks, ",failed," errors")
	quit(1 if failed else 0)
