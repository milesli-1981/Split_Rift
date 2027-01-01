extends SceneTree
const D=preload("res://rift/game/duel.gd")
const Bot=preload("res://rift/game/opponent.gd")
var side=0
var stats=[0,0,0,0,0,0]
func listen(ev,lane,_pt,info):
	if lane!=side:return
	if ev==&"cast":stats[info.level-1]+=1
	if ev==&"resonate":stats[4 if info.mask==3 else 3]+=1
	if ev==&"shoot":stats[5]+=1
func _initialize():
	var a=OS.get_cmdline_user_args()
	if a.size()!=4 or int(a[3])<=0:
		printerr("Use -- <results.jsonl> <first seed> <stop seed> <stride>")
		quit(2)
		return
	var f=FileAccess.open(a[0],FileAccess.WRITE)
	var total=0
	for r in range(int(a[1]),int(a[2]),int(a[3])):
		for enemy in range(5):
			var ticket=13217+enemy*5000+r
			for j in 2:
				var game=D.new(5 if j==0 else enemy,enemy if j==0 else 5,1,30811+ticket)
				var bp=Bot.new(432+ticket*13,1)
				var er=Bot.new(801+ticket*17,1)
				var p=game.pilots[j]
				var o=game.pilots[1-j]
				stats=[0,0,0,0,0,0]
				side=j
				game.cue.connect(listen)
				while game.outcome<0 and game.tick<7201:
					var x=bp.command(game,p)
					var y=er.command(game,o)
					game.advance([x,y] if j==0 else [y,x])
				var outcome=0 if game.outcome==2 else (1 if game.outcome==j else -1)
				f.store_line(JSON.stringify([r,enemy,j,outcome,game.tick,p.hp,o.hp,p.score,o.score,p.kills,o.kills,p.returns,o.returns,p.casts,p.bosses,p.sent,p.ex_count]+stats))
				total+=1
		f.flush()
		print("seed ",r)
	f.close()
	print("Done ",total)
	quit()