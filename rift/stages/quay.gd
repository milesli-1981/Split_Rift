extends RefCounted
## A continuous retaining wall. Its course follows the same sampled bank
## as the water test. Separate openings for each landing and each stair.
const River=preload("res://rift/stages/river.gd")
const INK=preload("res://rift/stages/quay.gdshader")
const PROFILE=[
	Vector2(-4.,.0),Vector2(-3.,.13),Vector2(-1.8,.19),Vector2(-1.8,.69),
	Vector2(-3.1,.73),Vector2(-3.1,.93),Vector2(-1.9,1.),
	Vector2(10.2,1.),Vector2(11.3,.91),Vector2(11.3,.77),Vector2(10.,.74),Vector2(12.,.0)]
const SEGMENTS=256
static var wall:ArrayMesh
static var gaps:ImageTexture

static func make()->ArrayMesh:
	if wall:return wall
	var points=PackedVector3Array()
	var ids=PackedVector2Array()
	var idx=PackedInt32Array()
	var width=PROFILE.size()
	for side in [-1.,1.]:
		for j in SEGMENTS+1:
			var row=lerpf(-944.,648.,float(j)/SEGMENTS)
			for i in width:
				var base=points.size()
				var stone=PROFILE[i]
				points.append(Vector3(stone.x,stone.y,row))
				ids.append(Vector2(side,i))
				if i<width-1 and j<SEGMENTS:
					idx.append_array(PackedInt32Array([base,base+1,base+width,base+width,base+1,base+width+1]))
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_TEX_UV]=ids
	data[Mesh.ARRAY_INDEX]=idx
	wall=ArrayMesh.new()
	wall.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	wall.custom_aabb=AABB(Vector3(-10.,-9.,-16.),Vector3(20.,16.,32.))
	return wall

static func openings(west:Array,east:Array,stairs:int,grove:int)->ImageTexture:
	if gaps:return gaps
	var lanes=[]
	for shore in [west,east]:
		var values=PackedFloat32Array()
		values.resize(River.SAMPLES)
		values.fill(1.)
		for entry in shore:
			if entry[1]!=stairs and entry[1]!=grove:continue
			var width=(49. if entry[1]==stairs else 78.)*entry[3]
			for i in range(-57,58):
				var k=posmod(roundi(entry[0]*River.SAMPLES/River.LENGTH)+i,River.SAMPLES)
				var d=absf(fposmod((k+.5)*River.LENGTH/River.SAMPLES-entry[0]+.5*River.LENGTH,River.LENGTH)-.5*River.LENGTH)
				values[k]=minf(values[k],smoothstep(width-9.,width+13.,d))
		lanes.append(values)
	var image=Image.create(1,River.SAMPLES,false,Image.FORMAT_RG8)
	for k in River.SAMPLES:
		image.set_pixel(0,k,Color(lanes[0][k],lanes[1][k],0.))
	gaps=ImageTexture.create_from_image(image)
	return gaps
