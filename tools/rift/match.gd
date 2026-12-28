extends SceneTree
## Deterministic watch-mode capture. The match itself is advanced by the
## regular fixed-rate controller, with no changes to energy, timing or damage.
const Game=preload("res://rift/Rift.tscn")
func _initialize():go.call_deferred()
func go():
	var m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.stage=1
	m.left=0
	m.right=1
	m.level=1
	m.music=8
	m.fx=7
	m.replay_ticket=3
	m.action("watch")
	var frames=0
	while m.screen!="result" and frames<3860:
		m._process(1./30)
		await process_frame
		frames+=1
	print("WATCH ",m.sim.tick," ",m.sim.outcome," ",m.sim.pilots[0].hp," ",m.sim.pilots[1].hp," frames ",frames)
	# Leave the uncut match intact, then use the real result button to
	# review the last three seconds at half speed with both event tracks.
	for j in 78:
		m._process(1./30)
		await process_frame
	m.action("review")
	m._seek_review(maxi(m.tape.length()-180,0))
	m.tape.speed=1
	var replay_frames=0
	while m.tape.playing and replay_frames<200:
		m._process(1./30)
		await process_frame
		replay_frames+=1
	print("REPLAY ",m.sim.tick," ",m.sim.outcome," frames ",replay_frames)
	for j in 20:await process_frame
	m.action("review_done")
	for j in 109:
		m._process(1./30)
		if j>70:
			m.fade=clampf((j-70)/30.,0.,1.)
			m.audio.mix(.8*(1.-m.fade),.5)
		await process_frame
	m.audio.silence()
	for i in 6:await process_frame
	quit()
