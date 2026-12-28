extends SceneTree
## F3's actual encounter and shot timing, captured with Godot MovieWriter.
## Use --fixed-fps 60 --write-movie <path.avi> --script tools/rift/bomb_reel.gd
## -- --test [--hero 0] [--manual] [--silent-score].
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const ARENAS=[0,1,2,2,3,0]
const TAKE=252
var m
var frame_no=0
var spent=0

func _initialize():run.call_deferred()

func cue(kind,side,_pt,detail):
	if kind==&"sweep" and side==0:
		spent+=1
		print("Frame ",frame_no," ",R.BOMBS[detail.hero]," / ",detail.cleared)

func run():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):
		quit(2)
		return
	m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	m.ui.cursor=Vector2(-210,-64)
	if args.has("--silent-score"):
		m.music=0
		m._apply_options()
	await process_frame
	var heroes=range(6)
	if args.has("--hero"):heroes=[int(args[args.find("--hero")+1])]
	for role in heroes:
		m.menu()
		m.stage=ARENAS[role]
		m.right=R.SWORD if role==R.BRIDE else R.BRIDE
		m._key(KEY_1+role)
		m._key(KEY_F3)
		if not m.bomb_pattern or m.sim.pilots[0].hero!=role or m.live_stage!=ARENAS[role]:
			push_error("Incorrect F3 lineup")
			quit(3)
			return
		spent=0
		m.sim.cue.connect(cue)
		for i in TAKE:
			if i==40 and args.has("--manual"):m._key(KEY_X)
			m._process(D.STEP)
			await process_frame
			frame_no+=1
		var p=m.sim.pilots[0]
		if spent!=1 or p.cleared!=27 or p.guarded() or p.casts!=0:
			push_error("Unexpected cast count, clear or timer on hero %s"%role)
			quit(4)
			return
	print("Complete ",frame_no)
	m.audio.silence()
	await process_frame
	await process_frame
	m.free()
	await process_frame
	quit()
