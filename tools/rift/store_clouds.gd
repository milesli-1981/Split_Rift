extends SceneTree
## Pack the offline sculpt into native meshes. Inputs come from build_clouds.py.
func _initialize():
	for kind in ["bride","seal","qin"]:
		if not bake(kind):
			push_error("Cannot pack the "+kind+" cloud. Run tools/rift/build_clouds.py first.")
			quit(1)
			return
	quit()

func bake(kind:String)->bool:
	var f=FileAccess.open("res://.rift-work/cloud-mesh/"+kind+".bin",FileAccess.READ)
	if not f:return false
	var points=f.get_32()
	var triangles=f.get_32()
	if points<3 or triangles<1 or 8+32*points+12*triangles!=f.get_length():return false
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	var vertices=PackedVector3Array()
	var normals=PackedVector3Array()
	var ink=PackedColorArray()
	for i in points:vertices.append(Vector3(f.get_float(),f.get_float(),f.get_float()))
	for i in points:normals.append(Vector3(f.get_float(),f.get_float(),f.get_float()).normalized())
	for i in points:
		var light=clampf(f.get_float(),.0,1.)
		ink.append(Color(light,.0,.0,1.))
	for i in points:ink[i].g=clampf(f.get_float(),.0,1.)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=ink
	data[Mesh.ARRAY_INDEX]=f.get_buffer(12*triangles).to_int32_array()
	f.close()
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	print("Cloud ",kind,": ",triangles," triangles, ",mesh.get_aabb())
	return ResourceSaver.save(mesh,"res://rift/models/ruyi_"+kind+".res",ResourceSaver.FLAG_COMPRESS)==OK
