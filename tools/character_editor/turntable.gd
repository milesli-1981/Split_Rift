extends "res://tools/rift/web_media.gd"
## Rotate the real rig around its pivot. Each cell is a separate 3D render.
func bake():
	folder=OS.get_cmdline_user_args()[0]
	stage()
	const SIDE=640
	view.size=Vector2i(SIDE,SIDE)
	camera.position=Vector3(0,2.7,16)
	camera.rotation.x=-.165
	camera.size=3.11
	for i in 6:
		var args=OS.get_cmdline_user_args()
		if args.size()>1 and int(args[1])!=i:continue
		var hero=Fighter.new(i)
		# The additive glow only composites correctly over the live stage.
		if hero.guide:hero.guide.fire.layers=0
		view.add_child(hero)
		var sheet=Image.create(SIDE*6,SIDE*4,false,Image.FORMAT_RGBA8)
		hero.scale=Vector3.ONE*Battle.SIZE[i]
		hero.position=-hero.basis.y*1.10
		hero.pose([1.32,.83,.72,1.25,1.52,.94][i])
		view.size=Vector2i(1280,1280)
		var portrait=await photo()
		save(portrait.get_region(portrait.get_used_rect()),"hero"+str(i),.94)
		view.size=Vector2i(SIDE,SIDE)
		for j in 24:
			hero.rotation.y=[-.39,-.34,-.34,-.31,-.47,-.22][i]+TAU*j/24.
			var frame=await photo()
			if frame.get_used_rect().size.y<120:failed=true
			sheet.blit_rect(frame,Rect2i(0,0,SIDE,SIDE),Vector2i(j%6,j/6)*SIDE)
		save(sheet,"turn"+str(i),.93)
		hero.free()
		print("Saved ",i)
	quit(int(failed))
