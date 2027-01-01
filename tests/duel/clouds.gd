extends SceneTree
## Inspect the three sculpted carriers. With a display, also compare real
## rendered frames at the seam of each phone idle loop.
const Actor=preload("res://rift/presentation/fighter.gd")
const R=Actor.R
var failures=0
var checks=0

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		printerr(label)

func ride(id:int,cloth:bool):
	var a=Actor.new(id,cloth)
	root.add_child(a)
	var m=a.mount
	var arrays=m.cloud.mesh.surface_get_arrays(0)
	check(arrays[Mesh.ARRAY_INDEX].size()>0 and arrays[Mesh.ARRAY_INDEX].size()<=24000,"mesh budget")
	check(arrays[Mesh.ARRAY_COLOR].size()==arrays[Mesh.ARRAY_VERTEX].size(),"missing relief")
	check(arrays[Mesh.ARRAY_NORMAL].size()==arrays[Mesh.ARRAY_VERTEX].size(),"missing normals")
	check(m.cloud.mesh.get_aabb().has_point(Vector3.ZERO),"rider support")
	a.reduced=true
	a.pose(1.3,Vector2(-.9,.2),1.,R.RELEASE[id])
	var clock=m.cloud.get_instance_shader_parameter("phase")
	var wake=m.cloud.get_instance_shader_parameter("flow")
	check(clock is Vector4 and wake is Vector4,"missing cloud uniforms")
	if clock is Vector4 and wake is Vector4:
		check(is_equal_approx(clock.x,1.3*TAU/Actor.Repose.DURATIONS[id]),"clock stopped for "+str(id))
		check(clock.y>.99 and clock.z>.01 and clock.w==1.,"charge, strike or reduced effects not propagated")
		check(wake.x<-.1 and wake.z>.2,"no drift")
		check(m.fringe.get_instance_shader_parameter("phase")==clock and m.fringe.get_instance_shader_parameter("flow")==wake,"stale trailing strokes")
	a.free()

func sample(v,m,t:float):
	m.flow(t,.0,.0,Vector2.ZERO,Vector2.ZERO,false)
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img=v.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img

func difference(left:Image,right:Image)->float:
	var a=left.get_data()
	var b=right.get_data()
	var diff=0
	for i in a.size():diff+=absi(a[i]-b[i])
	return float(diff)/(255.*a.size())

# The sole must have a dense landing spot. A translucent region around it
# should remain visible in the actual framebuffer and in alpha sprite bakes.
func layers(img:Image,id:int):
	var data=img.get_data()
	var core=0
	var mist=0
	for i in range(3,data.size(),4):
		if data[i]>=240:core+=1
		elif data[i]>=16 and data[i]<=195:mist+=1
	print("Carrier ",id," · dense pixels ",core," · partial pixels ",mist)
	check(core>3600 and img.get_pixel(192,192).a>.92,"missing solid support")
	check(mist>core*.19 and mist<core*3.5,"check soft edge coverage")

func rendering():
	var v=SubViewport.new()
	v.size=Vector2i(384,384)
	v.own_world_3d=true
	v.transparent_bg=true
	v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.position=Vector3(0,8,8)
	camera.rotation.x=-PI/4.
	camera.size=3.2
	v.add_child(camera)
	for id in [R.BRIDE,R.SEAL,R.QIN]:
		var m=Actor.Wind.new(id)
		v.add_child(m)
		m.rotation.y=PI
		var start=await sample(v,m,.0)
		layers(start,id)
		var area=start.get_used_rect()
		check(area.size.x>150 and area.size.y>70 and Rect2i(1,1,382,382).encloses(area),"empty or clipped cloud")
		var middle=await sample(v,m,1.45)
		var end=await sample(v,m,Actor.Repose.DURATIONS[id])
		var motion=difference(start,middle)
		var seam=difference(start,end)
		print("Cloud ",id," bounds ",area," · motion ",motion," · loop error ",seam)
		check(motion>.001 and seam<motion*.01,"missing motion or loop discontinuity")
		m.free()
	v.free()

func run():
	for id in [R.BRIDE,R.SEAL,R.QIN]:ride(id,true)
	ride(R.BRIDE,false)
	if DisplayServer.get_name()!="headless":await rendering()
	print("Cloud checks ",checks," failures ",failures)
	quit(1 if failures else 0)
