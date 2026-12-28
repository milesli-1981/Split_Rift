extends SceneTree
## Gather the geometry used by the GPU, then pack the solved data without
## requiring a graphics driver. See tools/rift/river_light.py.
const Architecture=preload("res://tools/rift/river_architecture.gd")
const Markers=preload("res://rift/stages/landmarks.gd")
const LightField=preload("res://rift/stages/river_light.gd")
const Ridges=preload("res://tools/rift/ridges.gd")
var names=Architecture.KIND
var output="res://rift/stages/river_light.res"
var hills=false

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.has("--ridges"):
		args.remove_at(args.find("--ridges"))
		hills=true
		names=Ridges.RIDGES
		output="res://rift/stages/ridge_light.res"
	if args.size()!=2 or args[0] not in ["--gather","--pack"]:
		push_error("Use --gather <directory> or --pack <directory>")
		quit(2)
		return
	if args[0]=="--pack":
		quit(_pack(args[1]))
		return
	for i in names.size():
		var rows=PackedFloat32Array()
		_append(rows,load(Architecture.DIR+names[i]+".res"),false)
		if not hills and i==4:_append(rows,Markers.make(1),true)
		var stream=FileAccess.open(args[1].path_join(str(i)+".tri"),FileAccess.WRITE)
		if not stream:
			quit(3)
			return
		stream.store_buffer(rows.to_byte_array())
		stream.close()
		print(names[i]," triangles ",rows.size()/11)
	quit()

func _append(rows:PackedFloat32Array,model:Mesh,fixture:bool):
	var data=model.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var types:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var indexed=data[Mesh.ARRAY_INDEX]!=null
	var n=data[Mesh.ARRAY_INDEX].size() if indexed else points.size()
	for j in n:
		var i=data[Mesh.ARRAY_INDEX][j] if indexed else j
		var p=points[i]
		if fixture:p.y=p.y*.77+8.7/70.710678
		rows.append(p.x)
		rows.append(p.y)
		rows.append(p.z)
		if j%3==2:
			rows.append(types[i].x)
			rows.append(types[i].y)

func _pack(folder:String)->int:
	var input=FileAccess.open(folder.path_join("river.bin"),FileAccess.READ)
	if not input:return 3
	var x=input.get_32()
	var y=input.get_32()
	var z=input.get_32()
	if input.get_length()!=12+x*y*z*4:return 4
	var asset=LightField.new()
	for layer in z:
		asset.planes.append(Image.create_from_data(x,y,false,Image.FORMAT_RGBA8,input.get_buffer(x*y*4)))
	for i in names.size():
		var lights=FileAccess.open(folder.path_join(str(i)+".lights"),FileAccess.READ)
		if not lights or lights.get_length()%16:return 7
		var forms=PackedVector4Array()
		for j in lights.get_length()/16:
			var v=Vector4.ZERO
			for k in 4:v[k]=lights.get_float()
			forms.append(v)
		asset.emitters.append(forms)
	var status=ResourceSaver.save(asset,output,ResourceSaver.FLAG_COMPRESS)
	if status!=OK:return status
	var check=ResourceLoader.load(output,"",ResourceLoader.CACHE_MODE_IGNORE)
	if not check or check.planes.size()!=z or check.emitters!=asset.emitters:return 5
	for layer in z:
		if check.planes[layer].get_data()!=asset.planes[layer].get_data():return 6
	print("Packed ",Vector3i(x,y,z)," ",FileAccess.get_file_as_bytes(output).size()," bytes")
	return 0
