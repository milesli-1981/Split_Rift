extends SceneTree
## Demonstrate 1, 2, 3 in the real F3 practice arena. Use -- --test
## and optionally --tier 3 for the last take only.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
var frame=0
var unfolded=-1

func _initialize():go.call_deferred()

func track(kind,side,_where,info):
	if side!=0:return
	if kind==&"unfurl":
		unfolded=frame
		print("Opening ",frame," level ",info.level)
	if kind==&"cast":print("Cast ",frame," ",info.level)

func go():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):
		quit(2)
		return
	var m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	m.ui.cursor=Vector2(-220,-80)
	m.stage=1
	m._key(KEY_2)
	m._key(KEY_F3)
	await process_frame
	for lvl in range(1,4):
		if args.has("--tier") and int(args[args.find("--tier")+1])!=lvl:continue
		m._key(KEY_1+lvl-1)
		m.sim.cue.connect(track)
		unfolded=-1
		var max_heads=0
		var real_tips=0
		var guarded=0
		for f in 72*lvl+72+roundi(R.PARASOL_SECONDS[lvl]/D.STEP):
			m._process(D.STEP)
			for q in m.sim.pieces:
				if q.kind!=D.FAN:continue
				if q.step==1:guarded+=1
				max_heads=maxi(max_heads,q.salvo.size())
				if not m.world.views.has(q.uid):continue
				var mesh=m.world.views[q.uid].silk
				real_tips=maxi(real_tips,mesh.tips.size())
				if mesh.tips!=q.salvo:
					push_error("Silk tip out of sync at frame "+str(frame))
					quit(3)
					return
			await process_frame
			frame+=1
		var p=m.sim.pilots[0]
		print("Played ",lvl," from ",unfolded," strikes ",max_heads," ribbons ",real_tips," kills ",p.kills," guard ticks ",guarded)
		if guarded!=[0,180,240,300][lvl] or unfolded<0 or p.hero!=R.BRIDE or p.casts!=1 or max_heads!=[0,2,3,5][lvl] or max_heads!=real_tips:
			push_error("Incomplete parasol demonstration")
			quit(4)
			return
	print("Complete ",frame)
	m.audio.silence()
	await process_frame
	await process_frame
	m.free()
	await process_frame
	quit()
