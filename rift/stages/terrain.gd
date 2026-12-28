extends RefCounted
## Cross-section of the route, in the original painting's coordinates. A
## horizontal watercourse / causeway blends tangentially into two circular
## banks. One static strip per lane. Travel changes the UVs, never the mesh.
## X is distance along the arc. Y is the radius of each shoulder.
# A canal is level from bank to bank. Its raised quays are separate meshes.
const SECTIONS=[Vector2(69.,371.),Vector2(580.,467.),Vector2(102.,369.),Vector2(114.,356.)]
const EDGE=574.
const FAR=-864.
const NEAR=612.
const ACROSS=144
const LENGTH=12
const COS45=.70710678118655
static var meshes={}

# X on the ground and elevation along the vertical axis. Units here are
# centimetres, with no foreshortening until the projection step.
static func bank(x:float,section:Vector2)->Vector2:
	var u=maxf(absf(x)-section.x,.0)
	if u==.0:return Vector2(x,.0)
	var a=u/section.y
	return Vector2(signf(x)*(section.x+section.y*sin(a)),section.y*(1.-cos(a)))

static func make(section:Vector2)->Mesh:
	if meshes.has(section):return meshes[section]
	var xyz=PackedVector3Array()
	var atlas=PackedVector2Array()
	var lane=PackedVector2Array()
	var triangles=PackedInt32Array()
	for side in 2:
		for j in LENGTH+1:
			var row=lerpf(FAR,NEAR,float(j)/LENGTH)
			for i in ACROSS+1:
				var x=lerpf(-EDGE,EDGE,float(i)/ACROSS)
				var p=bank(x,section)
				var base=xyz.size()
				xyz.append(Vector3(p.x,p.y,row/COS45)*.01)
				atlas.append(Vector2(x,row))
				lane.append(Vector2(side,0.))
				if i<ACROSS and j<LENGTH:
					var next=base+ACROSS+1
					triangles.append_array(PackedInt32Array([base,next,base+1,next,next+1,base+1]))
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=xyz
	a[Mesh.ARRAY_TEX_UV]=atlas
	a[Mesh.ARRAY_TEX_UV2]=lane
	a[Mesh.ARRAY_INDEX]=triangles
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.custom_aabb=AABB(Vector3(-12.,-10.,-18.),Vector3(24.,16.,31.))
	meshes[section]=mesh
	return mesh
