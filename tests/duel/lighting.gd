extends SceneTree
## Sample real light and occlusion in the still frame. Requires a 3D renderer.
const Room=preload("res://rift/presentation/lobby.gd")
var failed:=0
var checks:=0
func _initialize():run.call_deferred()

func snapshot():
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func compare(first:Image,second:Image,threshold:int):
	var count=0
	var sum=.0
	var width=first.get_width()
	var height=first.get_height()
	for y in range(height/9,9*height/10):
		for x in range(width/4,2*width/3):
			var a=first.get_pixel(x,y)
			var b=second.get_pixel(x,y)
			var delta=(b.r+b.g+b.b-a.r-a.g-a.b)*85.
			if delta>threshold:
				count+=1
				sum+=delta
	return [count,sum/maxi(1,count)]

func run():
	if DisplayServer.get_name()=="headless":
		printerr("Lighting requires a renderer.")
		quit(2)
		return
	var room=Room.new(0,0)
	root.add_child(room)
	var sun:DirectionalLight3D
	for key in room.stage.find_children("*","DirectionalLight3D",true,false):
		if key.shadow_enabled and key.light_cull_mask==256:sun=key
	if not sun:quit(3);return
	var args=OS.get_cmdline_user_args()
	var saving=args.has("--capture")
	if saving:DirAccess.make_dir_recursive_absolute(args[-1])
	for id in 6:
		room.pick(id)
		room.clock=.0
		for i in [158,140,95,76,82,86][id]:room.update_pose(1./60.)
		await snapshot()
		var lit=await snapshot()
		sun.shadow_enabled=false
		await snapshot()
		var light_only=await snapshot()
		sun.visible=false
		await snapshot()
		var dark=await snapshot()
		sun.shadow_enabled=true
		sun.visible=true
		var shadows=compare(lit,light_only,9)
		var direct=compare(dark,lit,9)
		var size=lit.get_width()*lit.get_height()
		print("hero ",id," cast shadows ",shadows," direct ",direct)
		if saving:
			lit.save_png(args[-1]+"/lit%d.png"%id)
			light_only.save_png(args[-1]+"/plain%d.png"%id)
			dark.save_png(args[-1]+"/shade%d.png"%id)
		if shadows[0]<size*.0002:failed+=1
		if direct[0]<size*.001:failed+=1
		checks+=2
	print("Lighting: ",checks," checks; ",failed," failed")
	room.free()
	quit(1 if failed else 0)
