extends SceneTree
## Pose sampler for tools/rift/bake_qin.py. Evaluates just the seated musician,
## without regenerating other actors' caches or changing camera placement.
const Study=preload("res://rift/presentation/study.gd")
const R=Study.R
const D=preload("res://rift/game/duel.gd")
var file:FileAccess

func _initialize():sample.call_deferred()

func frame(x:Transform3D):
	file.store_buffer(PackedVector3Array([x.basis.x,x.basis.y,x.basis.z,x.origin]).to_byte_array())

func sample():
	# Bake from the live solver even if the previous take is installed.
	var s=Study.new(1,R.QIN,false,true,false)
	var sheets=[]
	root.add_child(s)
	var a=s.actor
	var rig=a.rig
	var folder=ProjectSettings.globalize_path("res://.rift-work/qin-study")
	DirAccess.make_dir_recursive_absolute(folder)
	file=FileAccess.open(folder+"/qin-studio.bin",FileAccess.WRITE)
	if not file:
		quit(2)
		return
	var names=[]
	for i in rig.get_bone_count():names.append(rig.get_bone_name(i))
	var clips=[]
	var cursor=1
	for k in s.ACTIONS.size():
		s.select(k)
		var n=ceili(s.duration/D.STEP)
		var events={}
		if k==0:
			events={"挑弦":99,"听音":382}
		if k==2:
			for j in 3:events["第%d叠"%(j+1)]=roundi((s.marker+j*D.QIN_INTERVAL)/D.STEP)
		if k==3:events={"起手":roundi(s.marker/D.STEP),"横扫清场":roundi(s.marker/D.STEP)+D.CONTACT[R.QIN]}
		clips.append({"take":k,"name":s.ACTIONS[k],"start":cursor,"end":cursor+n-1,"events":events})
		cursor+=n
	file.store_pascal_string(JSON.stringify({"bones":names,"clips":clips,"fps":60}))
	for i in names.size():frame(rig.get_bone_global_rest(i))
	for c in clips:
		s.select(c.take)
		for side in 2:sheets.append(PackedVector3Array())
		for i in range(c.start,c.end+1):
			s.seek((i-c.start)*D.STEP)
			for side in 2:sheets[2*c.take+side].append_array(a.sleeves[side].p)
			var base=a.global_transform.affine_inverse()
			frame(base*rig.global_transform)
			frame(base*a.prop.global_transform)
			var mat=a.qin_player.lacquer
			var silk=mat.get_shader_parameter("silk")
			var stop=mat.get_shader_parameter("stop_at")
			var note=mat.get_shader_parameter("note")
			file.store_buffer(PackedFloat32Array([silk.x,silk.y,stop.x,stop.y,stop.z,note.x,note.y,note.z,note.w]).to_byte_array())
			for j in names.size():frame(rig.get_bone_global_pose(j))
	file.close()
	var bank=Resource.new()
	bank.set_meta("hero",R.QIN)
	bank.set_meta("sheets",sheets)
	var err=ResourceSaver.save(bank,Study.QIN_TRACKS,ResourceSaver.FLAG_COMPRESS)
	if err!=OK:
		printerr("Cannot write qin sleeve tracks ",err)
		quit(2)
		return
	print("Qin: ",cursor-1," samples, ",names.size()," bones, ",clips)
	s.free()
	quit()
