extends SceneTree
## Exercise the real ten-second invocation, LAN marks, replay and timed departure.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Idol=preload("res://rift/presentation/effigy.gd")
const Lamp=preload("res://rift/presentation/mourning.gd")
const Board=preload("res://rift/network/board.gd")
const Game=preload("res://rift/Rift.tscn")
const STILL={"fire":false}
var checks=0
var errors=0

func check(ok:bool,label:String):
	checks+=1
	if ok:return
	errors+=1
	if errors<10:printerr("FAIL ",label)

func _initialize():run.call_deferred()

func flight():
	var sim=D.new(R.BRIDE,R.BEAST,1,733)
	sim.waves=false
	sim.practice=true
	sim.passive=true
	sim.summon(sim.pilots[0])
	var q=sim.pieces[0]
	var idol=Idol.new(R.BRIDE)
	var zither=Idol.new(R.QIN)
	var quiet=Lamp.new()
	root.add_child(idol)
	root.add_child(quiet)
	var lamp=idol.lantern
	check(lamp and not idol.zither and lamp.seat==idol.seat,"no generic halo behind the lamp")
	check(zither.zither and zither.zither.moon.mesh and not zither.lantern,"distinct guqin and lantern")
	zither.free()
	check(lamp.shade.mesh==Lamp.CAGE and lamp.shade!=quiet.shade,"shared mesh with separate poses")
	check(Lamp.MASKS.get_size()==Vector2(1024,512),"paper masks")
	var data=lamp.shade.mesh.surface_get_arrays(0)
	var tags={}
	for uv in data[Mesh.ARRAY_TEX_UV2]:tags[roundi(uv.x)]=true
	for k in [1,2,3,4,5,6]:check(tags.has(k),"paper, frame, ties and tassel %d"%k)
	var frames={}
	var locked=[]
	var seen=0
	var total=0
	var pressed=false
	var cooled=false
	var first_touch=0
	var old_side=.0
	var pulses=0
	var was_lit=false
	for i in 610:
		if q.dead:break
		var state=sim.rng.state
		idol.basis=Basis.from_euler(Vector3(.03,.08,-.13)*sin(.032*i))*Idol.FACE
		idol.watch(q,false)
		quiet.watch(q,true)
		check(quiet.seat.rotation.is_equal_approx(lamp.seat.rotation) and quiet.candle==lamp.candle,"same hand and timing in low effects")
		var recoil=lamp.seat.scale.x-quiet.seat.scale.x
		check(absf(recoil-.048*lamp.candle.w*(1.-quiet.light.z))<.00001,"only the recoil is softened")
		check(not quiet.ash.visible and not quiet.flames[0].visible and lamp.ash.visible and lamp.flames[1].visible,"decorative light is optional")
		check(quiet.light.z<.5 and lamp.light.z==1.,"reduced flash strength")
		check(sim.rng.state==state and q.radius==53 and q.max_hp==0 and q.hp==0,"unchanged hit volume and simulation")
		var aligned=Idol.FACE.inverse()*idol.basis*lamp.wake.basis
		check(aligned.is_equal_approx(Basis.from_scale(Vector3(3.58,3.07,1.))),"smoke stays in screen plane")
		var entries=Board.snapshot(sim,true).pieces.filter(func(item):return item[0]==q.uid)
		check(entries.size()==1 and entries[0].size()==8 and entries[0][6][2]==R.BRIDE,"one lamp on LAN")
		if entries.size()!=1:break
		var frame=entries[0][7]
		check(frame>=0 and frame<100 and absf(q.age-frame*.1)<=.101,"LAN pose follows the flight")
		frames[frame]=true
		if not q.salvo.is_empty():
			if locked.is_empty():
				first_touch=i
				locked=q.salvo.duplicate(true)
				check(lamp.guest.y!=old_side,"hands alternate")
				old_side=lamp.guest.y
				for j in locked.size():
					var mark=entries[0][6][3+j]
					var shot=locked[j]
					check(mark.size()==7,"curved LAN warning")
					for n in 3:
						var pt=D.bolt_path(shot[0],shot[1],q.style,shot[2],.129*(n+1))
						check(mark[4+n]==roundi(pt.x),"LAN warning uses locked trajectory")
			check(locked==q.salvo and entries[0][6].size()==10,"seven stable marks")
			check(frame*.1<q.next_hit,"no early release on LAN")
			if lamp.candle.y>.99 and lamp.light.w<.01:pressed=true
			if lamp.candle.z>.98:cooled=true
		if q.step!=seen:
			var born=sim.pieces.filter(func(p):return p.kind==D.BOLT and p.age==.0 and p.style==R.BRIDE)
			check(born.size()==7 and locked.size()==7,"seven projectiles on release")
			check(absf((i-first_touch)*D.STEP-D.WINDUP)<=D.STEP,"existing warning window")
			check(pressed and cooled and lamp.candle.y>.99 and lamp.light.w==.0,"hand stays on the silk through release")
			check(lamp.guest.y==old_side,"same hand at impact")
			for j in mini(born.size(),locked.size()):
				check(born[j].pos==locked[j][0] and born[j].velocity==locked[j][1] and born[j].variant==locked[j][2],"same shot and curve")
			total+=born.size()
			locked.clear()
			seen=q.step
			pressed=false
			cooled=false
		var lit=lamp.candle.w>.96
		if lit and not was_lit:pulses+=1
		was_lit=lit
		if q.since_volley()>.55 and q.salvo.is_empty():
			check(lamp.light.w>.99 and lamp.candle.y<.01,"stamp returns at rest")
		if i%90==0:
			var fresh=Lamp.new()
			fresh.watch(q,false)
			check(fresh.candle==lamp.candle and fresh.guest==lamp.guest and fresh.light==lamp.light,"seek is deterministic")
			fresh.free()
		sim.advance([STILL,STILL])
	check(frames.size()==100 and seen==7 and pulses==7 and total==49,"complete flight, seven cold flashes")
	quiet.free()
	idol.free()

func rehearsal():
	var m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	if not OS.get_cmdline_user_args().has("--mourning"):
		m._key(KEY_2)
		m._key(KEY_F3)
		m._key(KEY_3)
	check(m.quiet_test and m.left==R.BRIDE and m.sim.practice and m.auto_tier==3,"no-save third-tier preview")
	for i in 284:m._process(D.STEP)
	var lamps=m.sim.pieces.filter(func(p):return p.kind==D.BOSS and p.style==R.BRIDE)
	check(lamps.size()==1 and lamps[0].side==1 and not lamps[0].salvo.is_empty(),"normal cast and wind-up")
	m.sim.summon(m.sim.pilots[1])
	m._process(D.STEP)
	check(not lamps[0].dead and not m.world.last_guest[1],"no early departure")
	lamps[0].age=lamps[0].life-D.STEP
	m._process(D.STEP)
	var ghost=m.world.last_guest[1]
	check(ghost and ghost.visible,"smoke at timeout")
	for i in 38:m._process(D.STEP)
	check(ghost and not ghost.visible,"no permanent target")
	m.sim.summon(m.sim.pilots[0])
	var second=m.sim.manifestation(0)
	second.age=second.life-D.STEP
	m._process(D.STEP)
	check(ghost==m.world.last_guest[1] and ghost.visible,"reuse the effect")
	m.world.jump_to(.0)
	check(not ghost.visible,"no ghost left on replay seek")
	m.audio.silence()
	var end=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end:await process_frame
	m.free()
	await process_frame

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	flight()
	await rehearsal()
	print("Mourning light ",checks," checks, ",errors," failures")
	quit(int(errors>0))
