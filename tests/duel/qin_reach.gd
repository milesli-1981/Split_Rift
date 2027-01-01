extends SceneTree
## Standstill target measurements, in normal 60 Hz physics ticks.
const D=preload("res://rift/game/duel.gd")
const IDLE={"fire":false}
var tick=0
var row={}
func mark(name_,side,_at,info):
	if side!=0:return
	if name_==&"shoot":row.shots.append(tick)
	if name_==&"resonate":
		if info.mask==3:row.both.append(tick)
		else:row.first.append(tick)
func measure(mode:String):
	var sim=D.new(D.R.QIN,D.R.BRIDE,1,571)
	sim.waves=false
	var p=sim.pilots[0]
	p.pos=Vector2(400,700)
	var targets=[]
	for x in range(50,751,10):
		var q=sim.make(0,D.FOE,Vector2(x,200))
		q.scale_hp(100)
		q.velocity=Vector2.ZERO
		q.radius=20.
		targets.append(q)
	for i in (39 if mode=="one" else 78):sim.advance([{"hold":true,"fire":false},IDLE])
	while p.qin_ringing.is_empty() and sim.tick<100:sim.advance([IDLE,IDLE])
	if mode=="miss":p.pos.x=94.
	sim.cue.connect(mark)
	row={"shots":[],"first":[],"both":[],"damage":[]}
	for step in range(1,241):
		tick=step
		var shoot=mode in ["rest","miss","one"] or (mode=="three" and step in [1,33,65])
		sim.advance([{"fire":shoot},IDLE])
	row.damage=targets.map(func(q):return 100-q.hp)
	sim.cue.disconnect(mark)
	return row
func _initialize():
	var args=OS.get_cmdline_user_args()
	var data={}
	for mode in ["rest","miss","silent","three","one"]:data[mode]=measure(mode)
	if args.size()==1:
		var out=FileAccess.open(args[0],FileAccess.WRITE)
		out.store_string(JSON.stringify(data))
		out.close()
	for key in data:print(key," ",data[key].shots.size()," ",data[key].first," ",data[key].both," coverage ",data[key].damage.count(6))
	var ok=data.silent.shots.is_empty() and data.silent.damage.count(0)==71 and data.miss.first.is_empty()
	ok=ok and data.rest.both.size()==3 and data.one.first.size()==3 and data.one.both.is_empty() and data.three.damage.max()==6
	quit(0 if ok else 1)
