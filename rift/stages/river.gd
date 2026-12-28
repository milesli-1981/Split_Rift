extends RefCounted
## Survey along the route, in the same coordinates as the ground mesh.
## Negative stations wrap behind the start. The roof line, lit pontoons,
## water surface and wakes all read the same irregular bank contours.
const LENGTH=12240.
const SAMPLES=6120
const BRIDGES=[1168.,3180.,6032.,7288.,10464.]
# Station, signed trunk setback from the bank, shade size and bough angle.
# Each tree has a real patch of shore between buildings. One slot per row.
const BOUGHS=[
	[Vector4(449,24,.52,.13),Vector4(3044,-66,.42,.235),Vector4(6507,24,.53,.19),Vector4(9804,27,.46,.19)],
	[Vector4(1310,-29,.413,.165),Vector4(4068,-45,.55,.05),Vector4(7046,-31,.42,.239),Vector4(10291,-48,.47,.217)],
	[Vector4(1873,-39,.45,.09),Vector4(4590,44,.43,.26),Vector4(7872,36,.46,.11),Vector4(11167,-52,.52,.24)],
	[Vector4(2723,39,.48,.21),Vector4(5123,37,.47,.27),Vector4(8683,-39,.54,.21),Vector4(11939,-27,.43,.05)]]
# Travel, left shore, right shore. Keep reaches of open water between bends.
const PROFILE=[
	Vector3(0,-117,131),Vector3(395,-76,194),Vector3(807,-82,168),
	Vector3(1168,-117,120),Vector3(1500,-187,133),Vector3(2005,-83,159),
	Vector3(2445,-78,233),Vector3(2770,-109,213),Vector3(3180,-48,180),
	Vector3(3610,-68,191),Vector3(3930,-144,155),Vector3(4500,-191,123),
	Vector3(4720,-184,165),Vector3(5190,-99,171),Vector3(5530,-93,166),
	Vector3(6032,-73,166),Vector3(6600,-81,238),Vector3(6840,-103,213),
	Vector3(7288,-112,120),Vector3(7910,-169,176),Vector3(8360,-107,150),
	Vector3(8820,-103,175),Vector3(9380,-62,215),Vector3(9830,-66,204),
	Vector3(10464,-74,151),Vector3(10900,-155,132),Vector3(11380,-206,154),
	Vector3(11760,-145,117),Vector3(LENGTH,-117,131)]
static var edges=PackedVector3Array()
static var water:ImageTexture

static func _survey():
	edges.resize(SAMPLES)
	var k=1
	for i in SAMPLES:
		var s=(i+.5)*(LENGTH/SAMPLES)
		while PROFILE[k].x<s:k+=1
		var a:Vector3=PROFILE[k-1]
		var b:Vector3=PROFILE[k]
		var u=smoothstep(a.x,b.x,s)
		var left=lerpf(a.y,b.y,u)+4.*sin(TAU*13.*s/LENGTH)
		var right=lerpf(a.z,b.z,u)+6.*sin(TAU*9.*s/LENGTH+.87)
		var wet=1.
		for bridge in BRIDGES:
			wet=minf(wet,smoothstep(19.,34.,absf(s-bridge)))
		edges[i]=Vector3(left,right,wet)

static func banks(d:float)->Vector3:
	if edges.is_empty():_survey()
	var q=fposmod(d*SAMPLES/LENGTH-.5,SAMPLES)
	var j=floori(q)
	return edges[j].lerp(edges[(j+1)%SAMPLES],q-j)

static func wet(pt:Vector2)->float:
	var edge=banks(-pt.y)
	return edge.z*smoothstep(edge.x,edge.x+18.,pt.x)*(1.-smoothstep(edge.y-19.,edge.y,pt.x))

static func texture()->ImageTexture:
	if not water:
		if edges.is_empty():_survey()
		var tex=Image.create(1,SAMPLES,false,Image.FORMAT_RGBAH)
		for i in SAMPLES:
			var edge=edges[i]
			tex.set_pixel(0,i,Color(edge.x,edge.y,edge.z,1.))
		water=ImageTexture.create_from_image(tex)
	return water
