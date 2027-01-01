extends SceneTree
## The drumbeat is a pose on the real salvo clock. No extra damage,
## collision or attack timer is attached to the wings and mallet.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Idol=preload("res://rift/presentation/effigy.gd")
const Lord=preload("res://rift/presentation/leigong.gd")
const Board=preload("res://rift/network/board.gd")
const STILL={"fire":false}
var checks=0
var errors=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<8:printerr("FAIL ",label)

func _initialize():run.call_deferred()

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	var s=D.new(R.SEAL,R.SWORD,1,858)
	s.waves=false
	s.practice=true
	s.passive=true
	var wind=[]
	var hits=[]
	var cue=func(kind,lane,_point,info):
		if lane!=1 or info.get("style",-1)!=R.SEAL:return
		if kind==&"prepare":wind.append(s.tick)
		if kind==&"volley":hits.append(s.tick)
	s.cue.connect(cue)
	s.summon(s.pilots[0])
	var q=s.pieces[0]
	var idol=Idol.new(q.style)
	root.add_child(idol)
	var lord=idol.thunder_lord
	var second=Lord.new()
	root.add_child(second)
	check(idol.zither==null and lord!=null and lord.seat.get_node("FiveDrums")!=null,"articulated thunder deity")
	check(lord.wings.size()==2 and lord.links.size()==11,"independent articulated parts")
	check(lord.hammer!=second.hammer and lord.hammer.mesh==second.hammer.mesh,"share geometry, not poses")
	var poses={}
	var high=false
	var step=0
	var raised=0
	var pronation=0.
	var releases=0
	for i in 610:
		s.advance([STILL,STILL])
		if q.dead:break
		var before=s.rng.state
		idol.watch(q,false)
		second.watch(q,true)
		var beat=q.thunder_beat()
		var packet=Board.snapshot(s,true)
		var items=packet.pieces.filter(func(data):return data[0]==q.uid)
		check(items.size()==1 and items[0].size()==8 and items[0][6][2]==R.SEAL,"one visible deity")
		if items.size()!=1:break
		var frame=items[0][7]
		check(frame==Board.volley_frame(q) and frame>=0 and frame<20,"matching LAN frame")
		poses[frame]=true
		check(before==s.rng.state and q.radius==53 and q.max_hp==0,"unchanged game state")
		check(lord.hammer.transform.is_equal_approx(second.hammer.transform),"identical contact in reduced FX")
		check(lord.upper.position.is_equal_approx(Lord.SHOULDER),"shoulder anchor")
		check((lord.upper.transform*Vector3.UP).is_equal_approx(lord.forearm.position),"elbow joined")
		check((lord.forearm.transform*Vector3.UP).is_equal_approx(lord.hammer.position),"closed hand at grip")
		check(lord.forks[0].visible==(beat.w<.172) and second.forks[1].visible==(beat.w<.079),"contact lightning duration")
		if beat.x>.99 and beat.y<.01:
			high=lord.hammer.position.y>.27
			pronation=lord.hammer.rotation.z
			raised+=1
		if q.step!=step:
			check(high and pronation>.66,"clear wind-up before every stroke")
			check(not hits.is_empty() and hits[-1]==s.tick and wind.size()==hits.size(),"same-frame salvo cue")
			check((lord.hammer.transform*Lord.FACE).distance_to(Lord.ANVIL)<.0005,"mallet touches the chisel")
			check(beat.z>.98 and lord.forks[0].visible and frame==15,"strike on both displays")
			var newborn=s.pieces.filter(func(x):return x.kind==D.THUNDERFALL and x.age==0. and x.style==R.SEAL)
			check(newborn.size()==4 and q.salvo.is_empty(),"four lightning strikes on contact")
			high=false
			step=q.step
			releases+=newborn.size()
		if i%90==0:await process_frame
	check(poses.size()==20 and raised>20,"all atlas cells used")
	check(hits==[81,128,235,282,389,436,542] and releases==4*hits.size() and wind.size()==hits.size(),"complete attack cadence")
	if hits.size()>=3:check(hits[1]-hits[0]<hits[2]-hits[1],"quick second stroke followed by longer rest")
	# A second summon during wind-up leaves the marked strike intact.
	var before=hits.size()
	s.summon(s.pilots[0])
	for i in 67:s.advance([STILL,STILL])
	check(wind.size()==before+1,"second summon lifted the hammer")
	s.summon(s.pilots[1])
	for i in 45:s.advance([STILL,STILL])
	check(hits.size()==before+1,"the hammer falls despite the second summon")
	s.cue.disconnect(cue)
	idol.free()
	second.free()
	await process_frame
	print("Thunder lord ",checks," checks, ",errors," failures. Salvos ",hits," poses ",poses.size())
	quit(int(errors>0))
