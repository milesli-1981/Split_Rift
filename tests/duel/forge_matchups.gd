extends SceneTree
## Paired side swaps, same controller seeds per opponent. Run with -- 40 0.
## Add -- --damage to measure one charge and follow-up fire with a stationary
## target, then isolated formations. Each wave gets eight matching seeds.
## The move-only bot starts at the warning. With start=84 it already held
## enough to release 1.4 s later. With start=252 it starts cold.
const D=preload("res://rift/game/duel.gd")
const Bot=preload("res://rift/game/opponent.gd")
const R=D.R
const OFF={"fire":false}

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.has("--damage"):
		damage_report()
		quit()
		return
	var runs=int(args[0]) if not args.is_empty() else 40
	var offsets=int(args[1]) if args.size()>1 else 0
	var totals=[0,0,0,0,0,0,0,0,0,0,0]
	for other in [0,1,2,3,5]:
		var wins=0
		for n in runs:
			for mirror in 2:
				var ticket=42123+(n+offsets)*103+other
				var s=D.new(other if mirror else R.FORGE,R.FORGE if mirror else other,1,ticket)
				var left=Bot.new(116+ticket*(41 if mirror else 72))
				var right=Bot.new(116+ticket*(72 if mirror else 41))
				var p=s.pilots[mirror]
				while s.outcome<0 and s.tick<7201:
					s.advance([left.command(s,s.pilots[0]),right.command(s,s.pilots[1])])
				var w=int(s.outcome==mirror)
				wins+=w
				var vals=[w,1,p.kills,p.returns,p.casts,p.bosses,p.ex_count,p.hp,s.pilots[1-mirror].hp,s.tick,p.conversions]
				for j in vals.size():totals[j]+=vals[j]
		print("vs ",R.KEYS[other]," ",wins,"/",runs*2)
	print("Win / games / kills / returns / casts / bosses / ex / HP / opp HP / ticks / conversions")
	print(totals)
	quit()

func arena(seed_):
	var sim=D.new(R.FORGE,R.FORGE,1,seed_)
	sim.waves=false
	sim.practice=true
	sim.passive=true
	sim.pilots[0].energy=30
	return sim

func dummy(s,y,r):
	var o=s.make(0,D.FOE,Vector2(400,y))
	o.scale_hp(10000)
	o.radius=r
	o.life=60.
	return o
func window(rank:int):
	var s=arena(414)
	var o=dummy(s,355,24.)
	var shots=[0,0]
	s.cue.connect(func(k,side,_x,_d):
		if side!=0:return
		if k==&"shoot":shots[0]+=1
		if k==&"temper":shots[1]+=1)
	for i in 552:
		var held=i<roundi(R.CHARGE[R.FORGE]/D.STEP)*rank
		s.advance([{"hold":held,"fire":not held},OFF])
	var by_time=o.max_hp-o.hp
	for i in 90:s.advance([OFF,OFF])
	return [o.max_hp-o.hp,by_time,shots[0],shots[1]]

func one_wave(index, seed_, rank, start):
	var s=arena(seed_)
	var p=s.pilots[0]
	var b=Bot.new(seed_)
	b.until_cast=990.
	var timer=roundi(R.CHARGE[R.FORGE]/D.STEP)*rank
	var early=maxi(0,timer-start)
	for i in early:s.advance([{"hold":true,"fire":false},OFF])
	s.formation_start=index
	s.next_wave=0.
	s._schedule()
	var count=0
	for o in s.pieces:
		if o.kind==D.FOE and o.side==0:count+=1
	var st=[0,0]
	s.cue.connect(func(k,side,_v,_info):
		if side!=0:return
		if k==&"shoot":st[0]+=1
		elif k==&"temper":st[1]+=1)
	var times=[0,0,0,0]
	for i in 668:
		var cmd=b.command(s,p)
		cmd.bomb=false
		cmd.fire=true
		cmd.hold=i+early<timer
		s.advance([cmd,OFF])
		if i==119:times[0]=p.kills
		if i==179:times[1]=p.kills
		if i==239:times[2]=p.kills
		if i==299:times[3]=p.kills
		if i>=300 and i%15==0:
			var left=false
			for o in s.pieces:
				if o.kind==D.FOE and o.side==0:
					left=true
					break
			if not left:break
	assert(p.casts==int(rank>0))
	return [count]+times+[p.kills,p.score,st[0],st[1]]

func damage_report():
	var slots=[]
	for rank in 4:slots.append(window(rank))
	print("Fixed target [total damage, at 9.2s, shots, tempered], normal, L1, L2, L3 ",slots)
	for start in [84,252]:
		for rank in ([0,1,2,3] if start==84 else [2,3]):
			var counters=[0,0,0,0,0,0,0,0,0]
			for idx in D.WAVES.size():
				for j in 8:
					var vals=one_wave(idx,5847+idx*37+j*1019,rank,start)
					for k in vals.size():counters[k]+=vals[k]
			print("t=",start," rank=",rank," count @2/3/4/5/end, score, shots, hot ",counters)
