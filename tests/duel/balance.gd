extends SceneTree
const Duel=preload("res://rift/game/duel.gd")
const Bot=preload("res://rift/game/opponent.gd")
func _initialize():
	var args=OS.get_cmdline_user_args()
	var n=12 if args.is_empty() else int(args[0])
	var sec=0.0
	var tally=[0,0,0]
	var avg=[0,0,0,0,0,0]
	var wins=[0,0,0,0,0,0]
	var total=[0,0,0,0,0,0]
	for i in n:
		var sim=Duel.new(i%6,(i+1+i/6%5)%6,1,402+i)
		var a=Bot.new(i*9+11)
		var b=Bot.new(i*9+12)
		while sim.outcome<0 and sim.tick<=7200:
			sim.advance([a.command(sim,sim.pilots[0]),b.command(sim,sim.pilots[1])])
		if sim.outcome<0:
			quit(2)
			return
		tally[sim.outcome]+=1
		sec+=sim.time
		for p in sim.pilots:
			total[p.hero]+=1
			if p.side==sim.outcome:wins[p.hero]+=1
			var stats=[p.kills,p.casts,p.sent,p.returns,p.ex_count,p.bosses]
			for j in 6:avg[j]+=stats[j]
		if i<8: print("match ", i, " winner ",sim.outcome," time ",snappedf(sim.time,0.1)," kills ",sim.pilots[0].kills,"/",sim.pilots[1].kills," reason ",sim.ended_by)
	print("games=",n," results=",tally," seconds=",sec/n," totals kills,casts,sent,returns,ex,boss=",avg," wins=",wins," played=",total)
	quit()
