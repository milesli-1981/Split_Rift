extends SceneTree
## Studio thumbnails rendered from the same articulated models used in game.
const Fighter=preload("res://rift/presentation/fighter.gd")
const R=preload("res://rift/game/roster.gd")
func _initialize():go.call_deferred()
func go():
	var v=SubViewport.new()
	v.transparent_bg=true
	v.size=Vector2i(480,480)
	v.own_world_3d=true
	v.msaa_3d=Viewport.MSAA_4X
	v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	v.add_child(camera)
	for i in 6:
		var actor=Fighter.new(i)
		v.add_child(actor)
		actor.rotation.y=[.41,-.36,.23,.28,.27,.37][i]
		actor.pose(.72)
		var center=actor.rig.get_bone_global_pose(actor.index["bone_5" if i==0 else "Head"]).origin
		center=actor.rig.to_global(center)
		camera.size=[.644,.61,.957,.961,.964,.68][i]
		camera.position=center+Vector3(0,.55+camera.size*.006,5)
		camera.rotation.x=-.11
		if i==0: camera.position.x+=.022
		if i==3:actor.pet.hide()
		camera.position.y+=[.02,-.032,.004,.015,.025,.067][i]
		if i in [1,2]:actor.prop.hide()
		for item in actor.satellites:item.hide()
		await process_frame
		await RenderingServer.frame_post_draw
		var image=v.get_texture().get_image()
		image.resize(240,240,Image.INTERPOLATE_LANCZOS)
		image.fix_alpha_edges()
		image.save_png("res://rift/ui/%s.png"%R.KEYS[i])
		actor.free()
	quit()
