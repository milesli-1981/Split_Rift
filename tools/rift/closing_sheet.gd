extends SceneTree
## Native 3D -> browser. Run as a normal (GPU) script after an editor import.
## The original fight and lobby are the only sources for the visual poses.
const Lobby=preload("res://rift/presentation/lobby.gd")
const Party=preload("res://rift/presentation/wedding_procession.gd")
const D=preload("res://rift/game/duel.gd")
const PATH="res://rift/network/web/"
const STILL=Vector2i(672,756)
const CELL=Vector2i(352,396)
const FRAMES=[102,136,83,122,158,147]
const STILL_FALL=Vector2i(272,306)
const ROLL=Vector2i(7,5)

func _initialize():render.call_deferred()

func image_of(v:SubViewport)->Image:
	v.render_target_update_mode=SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var img=v.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img

func save(img:Image,name_:String,quality:float):
	var dest=ProjectSettings.globalize_path(PATH+name_+".webp")
	if img.save_webp(dest,true,quality)!=OK:
		push_error("Cannot write "+dest)
		quit(1)
		return
	print(name_," ",img.get_size())

func render():
	var v=SubViewport.new()
	v.size=Vector2i(1600,900)
	v.msaa_3d=Viewport.MSAA_4X
	v.own_world_3d=true
	v.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(v)
	for i in D.R.NAMES.size():
		var pair=Image.create(STILL.x*3,STILL.y,false,Image.FORMAT_RGBA8)
		for k in 3:
			var lobby=Lobby.new(1,i,false,true,k==0,&"time" if k==2 else &"ko")
			v.add_child(lobby)
			if k!=1:
				for n in FRAMES[i]+1:lobby.update_pose(D.STEP)
			else:
				# Bake actual rendered frames, not a transform of the end card.
				var grid=Vector2i(8,7) if i==D.R.SWORD else (Vector2i(8,6) if i==D.R.BRIDE else ROLL)
				var reel=Image.create(STILL_FALL.x*grid.x,STILL_FALL.y*grid.y,false,Image.FORMAT_RGBA8)
				var frame=0
				var steps=ceili(lobby.ending.impact/D.STEP)
				for n in range(1,steps+28):
					lobby.update_pose(D.STEP)
					if frame>=grid.x*grid.y or n<1+roundi((steps-2.)*frame/(grid.x*grid.y-1.)):continue
					var moment=await image_of(v)
					var cell=moment.get_region(Rect2i(0,0,800,900))
					cell.resize(STILL_FALL.x,STILL_FALL.y,Image.INTERPOLATE_LANCZOS)
					var pos=Vector2i(frame%grid.x,frame/grid.x)*STILL_FALL
					reel.blit_rect(cell,Rect2i(Vector2i.ZERO,STILL_FALL),pos)
					frame+=1
				assert(frame==grid.x*grid.y and lobby.ending.landed)
				save(reel,"tumble%d"%i,.79)
			var shot=await image_of(v)
			var canvas=shot.get_region(Rect2i(0,0,800,900))
			canvas.resize(STILL.x,STILL.y,Image.INTERPOLATE_LANCZOS)
			pair.blit_rect(canvas,Rect2i(Vector2i.ZERO,STILL),Vector2i(k*STILL.x,0))
			lobby.free()
		save(pair,"verdict%d"%i,.91)
	# Real movement, including all four shoulder contacts, for the short
	# procession in the guest and offline browsers. 42 frames at 21 Hz.
	v.size=CELL*2
	v.transparent_bg=true
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=9.
	camera.position=Vector3(.0,.0,8.)
	v.add_child(camera)
	var party=Party.new(true)
	v.add_child(party)
	var sheet=Image.create(CELL.x*7,CELL.y*6,false,Image.FORMAT_RGBA8)
	for f in 42:
		var age=.46+f/21.
		party.flood(age,Vector2(400,660),Vector2(400,660),false)
		var img=await image_of(v)
		img.resize(CELL.x,CELL.y,Image.INTERPOLATE_LANCZOS)
		if f in [16,24,30] and (not party.sedan.visible or img.get_used_rect().size.x<120):
			push_error("Missing sedan")
			quit(1)
			return
		sheet.blit_rect(img,Rect2i(Vector2i.ZERO,CELL),Vector2i((f%7)*CELL.x,(f/7)*CELL.y))
	sheet.fix_alpha_edges()
	save(sheet,"sedan",.91)
	v.free()
	await process_frame
	quit()
