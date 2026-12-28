extends SceneTree
## Also works with the exported Windows executable. Use --script with
## this file's absolute path, then -- --test --tug --study. Do not force
## --quit-after on a normal run, since the sound mixer drains on wall time.
const Entry=preload("res://rift/Rift.tscn")
const R=preload("res://rift/game/roster.gd")
const D=preload("res://rift/game/duel.gd")
var m
var checks=0
var faults=0
func check(ok,label):
	checks+=1
	if not ok:
		faults+=1
		if faults<9:printerr("FAIL ",label)
func _initialize():go.call_deferred()
func go():
	var args=OS.get_cmdline_user_args()
	if not args.has("--test"):quit(2);return
	m=Entry.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	if m.screen=="menu":
		m.left=R.BRIDE
		m.action("study")
		m.world.select(0)
	if m.screen!="study" or m.world.hero!=R.BRIDE:quit(3);return
	var s=m.world
	var a=s.actor
	var dress=a.face.material_override
	check(dress.get_shader_parameter("cloth").get_width()==4096,"silk atlas")
	check(a.canopy.material_override.get_shader_parameter("cloth").get_width()==4096,"paper atlas")
	check(dress.get_shader_parameter("stitchwork").get_height()==1312,"projected embroidery")
	check(s.tracks.size()==12 and a.rig.get_bone_count()==252,"baked sleeves and independent veil")
	check(a.index.has("VeilRow3_4") and a.jewels.ears.size()==2,"hem and pendants")
	m._key(KEY_Q)
	check(s.view==s.VEIL and s.take==0,"Q reaches portrait")
	s.seek(1.59)
	var glance=a.rig.get_bone_global_pose(a.index.VeilRow3_4)
	var glint=a.jewels.strands.transform
	check(a.chest.prod>.9 and a.chest.gate==0. and a.tow.free>.9,"idle knock with free parasol")
	s.seek(4.25)
	check(not glance.is_equal_approx(a.rig.get_bone_global_pose(a.index.VeilRow3_4)),"moving hem")
	check(not glint.is_equal_approx(a.jewels.strands.transform),"moving ornament")
	s.seek(1.59)
	check(glance.is_equal_approx(a.rig.get_bone_global_pose(a.index.VeilRow3_4)),"backwards scrub")
	m._key(KEY_Q)
	m.action("take3")
	check(s.view==s.HANDS and s.take==3,"hands at the clasp")
	var hinge_mark=a.chest.HINGE
	var contact=D.CONTACT[R.BRIDE]*D.STEP
	for step in range(118):
		s.seek(s.marker+step*D.STEP)
		var box=a.chest
		check((box.cover.transform*hinge_mark).distance_to(box.case_.transform*hinge_mark)<.0001,"fixed hinge")
		if step==7:check(box.gate==0.,"first knock precedes opening")
		if step==21:check(box.untie>.98 and box.gate>.1,"clasp opens before lid")
		if step==47:check(box.gate>.999 and box.guests.count>0 and box.cord.visible,"first attendants at the mouth")
		if step==88:check(box.gate==0. and box.untie==0.,"seal")
		if step==117:check(box.float_out==.0 and not box.guests.visible,"return to waist")
		if step%22==0:await process_frame
	s.point(0)
	s.seek(s.marker+contact+.35)
	check(s.procession.count>=20 and s.procession.seats.size()==4,"full wedding party")
	for i in 4:
		var hold=Vector3(-.184*(1. if i%2 else -1.),.856,.003)
		check((s.procession.bearers[i].transform*hold).distance_to(s.procession.seats[i])<.0001,"poles resting on shoulders")
	m._key(KEY_F3)
	if not m.showing_ultimate:quit(4);return
	var p=m.sim.pilots[0]
	var cast=-1
	var hit=-1
	for k in 181:
		m._process(D.STEP)
		if p.bombs_cast>0 and cast<0:cast=k
		if p.cleared>0 and hit<0:hit=k
		if k in [42,65,79,86,88,94,108,128,164]:await process_frame
	check(cast>=0 and hit-cast==D.CONTACT[R.BRIDE] and p.cleared==27 and p.hp==5,"one accurate sweep")
	m._key(KEY_ESCAPE)
	check(m.screen=="menu" and m.left==R.BRIDE,"return to character select")
	print("Hundred Spirits ",checks," checks, ",faults," failures. Sweep ",hit-cast," cleared ",p.cleared)
	if faults:
		m.audio.silence()
		quit(1)
		return
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	if not m.quitting:quit(5)
