extends SceneTree
## Frame-exact motion source for tools/rift/bake_studio.py. The transforms
## stay in actor space so camera angle and character-selection scale are
## never baked in. The mesh skeleton owns the deformation at each sample.
const Studio=preload("res://rift/presentation/study.gd")
const Duel=preload("res://rift/game/duel.gd")
var output:FileAccess

func _initialize():go.call_deferred()
func write_transform(t:Transform3D):
	output.store_buffer(PackedVector3Array([t.basis.x,t.basis.y,t.basis.z,t.origin]).to_byte_array())

func go():
	var cache="res://.rift-work/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(cache))
	for hero in 2:
		if hero==0 and OS.get_cmdline_user_args().has("--bride"):continue
		if hero==1 and OS.get_cmdline_user_args().has("--jian"):continue
		var sheets=[]
		var s=Studio.new(hero,hero,false,true,false)
		root.add_child(s)
		var a=s.actor
		var skeleton=a.rig
		var names=[]
		for i in skeleton.get_bone_count():names.append(skeleton.get_bone_name(i))
		var clips=[]
		var cursor=1
		for take in s.ACTIONS.size():
			s.select(take)
			var count=ceili(s.duration*60.)
			clips.append({"take":take,"name":s.ACTIONS[take],"start":cursor,"end":cursor+count-1,"moment":cursor+roundi(s.marker*60.) if s.marker>=0 else -1})
			if hero==Studio.R.BRIDE:
				# Match the first frame showing the canopy back in hand.
				# The viewer stretches only the free flight of the prop.
				if take==2:
					clips[-1]["catch_frame"]=cursor+ceili((s.marker+Studio.Actor.Grip.STUDIO_CATCH+Studio.Actor.Grip.LINGER)*60.)
				if take==3:
					clips[-1]["sweep_frame"]=clips[-1].moment+Duel.CONTACT[hero]
			cursor+=count
		var id="jian" if hero==0 else "bride"
		output=FileAccess.open(cache+id+"-studio.bin",FileAccess.WRITE)
		output.store_pascal_string(JSON.stringify({"hero":id,"bones":names,"clips":clips,"fps":60,"layout":2}))
		for i in names.size():write_transform(skeleton.get_bone_global_rest(i))
		for c in clips:
			s.select(c.take)
			if hero==1:
				sheets.append(PackedVector3Array())
				sheets.append(PackedVector3Array())
			for number in range(c.start,c.end+1):
				s.seek((number-c.start)/60.)
				skeleton.force_update_all_bone_transforms()
				if hero==1:
					for i in 2:sheets[2*c.take+i].append_array(a.sleeves[i].p)
				var base=a.global_transform.affine_inverse()
				write_transform(base*skeleton.global_transform)
				var prop=a.mount if hero==0 else (a.prop if a.prop.visible else s.effect.fan)
				write_transform(base*prop.global_transform)
				var amount=0.
				if hero==1 and a.prop.visible:amount=a.canopy.get_blend_shape_value(0)
				output.store_float(amount)
				output.store_float(a.blink)
				var plum=a.repose.plume
				var visible=plum and plum.visible and plum.scale.x>.0001
				output.store_float(1. if visible else 0.)
				write_transform(base*plum.global_transform if visible else Transform3D.IDENTITY)
				for i in names.size():write_transform(skeleton.get_bone_global_pose(i))
		output.close()
		if hero==1:
			var bank=Resource.new()
			bank.set_meta("hero",hero)
			bank.set_meta("sheets",sheets)
			var err=ResourceSaver.save(bank,Studio.SILK_TRACKS,ResourceSaver.FLAG_COMPRESS)
			if err!=OK:
				printerr("Cannot write sleeve tracks ",err)
				quit(2)
				return
		print("Exported ",id," frames ",cursor-1," bones ",names.size(),", markers ",clips)
		s.free()
	quit()
