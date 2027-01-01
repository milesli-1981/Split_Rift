extends SceneTree
const D=preload("res://rift/game/duel.gd")
const Bot=preload("res://rift/game/opponent.gd")
const R=preload("res://rift/game/roster.gd")
var buckets=[]
var appeared=[-1,-1]
func _initialize():
	var args=OS.get_cmdline_user_args()
	var n=10 if args.is_empty() else int(args[0])
	for i in 6:buckets.append([0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0])
	var results=[0,0,0]
	var offset=0 if args.size()<2 else int(args[1])
	var mirror=args.has("--mirror")
	for a in 6:
		for i in 5:
			for q in n:
				var b=(a+i+1)%6
				var ticket=(a*5+i)*n+q+offset
				var s=D.new(b if mirror else a,a if mirror else b,1,30811+ticket)
				var left_seed=432+ticket*13
				var right_seed=801+ticket*17
				var l=Bot.new(right_seed if mirror else left_seed)
				var r=Bot.new(left_seed if mirror else right_seed)
				appeared=[-1,-1]
				s.cue.connect(sample.bind(s))
				while s.outcome<0 and s.tick<7201:
					s.advance([l.command(s,s.pilots[0]),r.command(s,s.pilots[1])])
				s.cue.disconnect(sample.bind(s))
				results[s.outcome]+=1
				for p in s.pilots:
					var row=buckets[p.hero]
					row[0]+=int(p.side==s.outcome)
					row[1]+=p.kills
					row[2]+=p.returns
					row[3]+=p.casts
					row[4]+=p.bosses
					row[5]+=p.ex_count
					row[10]+=p.passive_summons
					row[11]+=int(p.passive_summons>0)
					row[12]+=p.aspect_points
					row[13]+=roundi(s.time)
					if appeared[p.side]>=0:row[14]+=s.tick-appeared[p.side]
		print("Pair block ",a)
	print("W, kills, returns, casts, boss, ex, hero EX hits, received FOE, ORB, BOSS, passive summons, games with passive, remaining marks, seconds, active frames, duplicate tier 3")
	for i in 6:print(R.KEYS[i]," ",buckets[i])
	print("played/hero ",n*10," results ",results)
	quit()

func sample(kind,side,point,info,sim):
	if kind==&"summon":
		appeared[1-side]=sim.tick
	elif kind==&"depart":
		buckets[sim.pilots[1-side].hero][14]+=sim.tick-appeared[1-side]
		appeared[1-side]=-1
	elif kind==&"cast" and info.level==3 and appeared[side]>=0:
		buckets[sim.pilots[side].hero][15]+=1
	if kind!=&"hurt":return
	var p=sim.pilots[side]
	match p.ko_by:
		D.EXTRA:buckets[sim.pilots[1-side].hero][6]+=1
		D.FOE:buckets[p.hero][7]+=1
		D.ORB,D.RETURN:buckets[p.hero][8]+=1
		D.BOSS,D.BOLT:buckets[p.hero][9]+=1
