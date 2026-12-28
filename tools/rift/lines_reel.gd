extends SceneTree
## Three successive F3 rehearsals of the same X action. The subtitles
## and calls are the ones selected by the game. No added audio track.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
func _initialize():go.call_deferred()

func go():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	var m=Game.instantiate()
	root.add_child(m)
	m.set_process_input(false)
	m.set_process(false)
	m.ui.cursor=Vector2(-200,-200)
	m._key(KEY_1)
	await process_frame
	for j in 3:
		m._key(KEY_F3)
		for f in 252:
			if f==40:m._key(KEY_X)
			m._process(D.STEP)
			if f==43:
				if m.audio.heard!=j or m.audio.lines[1].stream!=m.audio.CALLS[j]:
					push_error("Wrong voice on F3")
					quit(3)
					return
				print("Sword call ",j," at ",j*252+40)
			await process_frame
		if m.sim.pilots[0].cleared!=27 or m.sim.pilots[0].bombs_cast!=1:
			quit(4)
			return
	print("Complete 756")
	m.audio.silence()
	await process_frame
	await process_frame
	m.free()
	await process_frame
	quit()
