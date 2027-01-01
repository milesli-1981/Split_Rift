extends SceneTree
## Transparent LAN atlas. Render the same bronze as the native clients.
## godot --path . --script res://tools/rift/forge_art.gd -- --bake-forge
const Forge=preload("res://rift/presentation/forge.gd")
const SIZE=256
const CELL=2.2

func _initialize():bake.call_deferred()

func bake():
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--bake-forge"):
		quit(2)
		return
	var view=SubViewport.new()
	view.transparent_bg=true
	view.own_world_3d=true
	view.size=Vector2i(4*SIZE,2*SIZE)
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.position.z=5.
	cam.size=2.*CELL
	view.add_child(cam)
	var shapes=[Forge.DING,Forge.LID,Forge.HAMMER,Forge.ANVIL,Forge.CHISEL,Forge.RING,Forge.DING,Forge.LID]
	for i in shapes.size():
		var n=Forge.bronze(view,shapes[i])
		n.position=Vector3(CELL*(i%4-1.5),CELL*(.5-floori(float(i)/4.)),.0)
		if i==2:n.position.y+=.521
		n.scale=Vector3.ONE*[1.,1.,1.39,1.5,2.23,1.97,1.,1.][i]
		n.rotation=Vector3(.17 if i!=2 else .09,-.23 if i==2 else .0,.0)
		Forge.heat(n,1.,.06,float(i>=6))
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img=view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	for i in 8:
		var box=img.get_region(Rect2i((i%4)*SIZE,floori(i/4.)*SIZE,SIZE,SIZE)).get_used_rect()
		if box.size.y<20 or not Rect2i(1,1,SIZE-2,SIZE-2).encloses(box):
			printerr("Check prop ",i," ",box)
			quit(3)
			return
	img.fix_alpha_edges()
	var code=img.save_png("res://rift/network/forge.png")
	print("Forged eight plates ",img.get_size()," saved ",code)
	view.free()
	await process_frame
	quit(int(code!=OK))
