extends RefCounted
## Faceted enamel models assembled once. Fine colored edges, spines and wing
## feathers share a single surface, keeping the number of draw calls small.
const F=preload("res://rift/presentation/form.gd")
const BRONZE=Color("bc823c")
const GOLD=Color("f6c26f")
const IVORY=Color("fff1bf")
const BLACK=Color("142434")
static var cache={}
var tool=SurfaceTool.new()

func open():
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func face(a,b,c,col:Color,end:Color=Color.TRANSPARENT):
	tool.set_color(col)
	tool.add_vertex(a)
	tool.add_vertex(b)
	if end.a>0:tool.set_color(end)
	tool.add_vertex(c)

func panel(a,b,c,d,col,end=Color.TRANSPARENT):
	face(a,b,c,col,end)
	face(c,d,a,end if end.a>0 else col,col)

func sliver(a:Vector3,b:Vector3,wide:Vector3,ridge:Vector3,col,tip):
	var root=a.lerp(b,.34)
	var e=root-wide
	var f=root+wide
	var top=root+ridge
	var low=root-ridge*.71
	for h in [top,low]:
		var shade=col if h==top else col.darkened(.33)
		face(a,e,h,shade,tip)
		face(a,h,f,shade.lightened(.15),tip)
		face(e,h,b,shade,tip)
		face(h,f,b,shade.darkened(.21),tip)

func done() -> ArrayMesh:
	var ink=StandardMaterial3D.new()
	ink.vertex_color_use_as_albedo=true
	ink.vertex_color_is_srgb=true
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode=BaseMaterial3D.CULL_DISABLED
	tool.set_material(ink)
	return tool.commit()

func carp(variant:int):
	var key="koi"+str(variant)
	if cache.has(key):return cache[key]
	open()
	var enamel=[Color("3a988f"),Color("ba4d34"),Color("693680"),Color("c28621")][variant]
	var pearl=[Color("98ebd5"),Color("ffdda2"),Color("dbaceb"),Color("ffe179")][variant]
	var fin=[Color("ed5131"),Color("ff9833"),Color("bd56e8"),Color("ffdc58")][variant]
	var dark=enamel.darkened(.59)
	var rings=[[-.334,.046,.06],[-.171,.116,.117],[-.049,.205,.173],[.10,.211,.149],[.238,.13,.111],[.273,.062,.06]]
	for k in rings.size()-1:
		var r=rings[k]
		var s=rings[k+1]
		for j in 12:
			var theta=j*PI/6.
			var a=Vector3(cos(theta),sin(theta),0)
			var b=Vector3(cos(theta+PI/6.),sin(theta+PI/6.),0)
			var start=Vector3(0,0,r[0])
			var end=Vector3(0,0,s[0])
			var front=Vector3(r[1],r[2],0)
			var back=Vector3(s[1],s[2],0)
			var base=dark.lerp(enamel,clampf(a.y*.33+.56,0,1))
			var shade=[BLACK,base,dark,base,pearl][k]
			panel(start+front*a,start+front*b,end+back*b,end+back*a,shade,shade.lightened(.15 if a.y>0 else 0.))
	for j in 12:
		var a=j*PI/6.
		face(Vector3(.062*cos(a),.06*sin(a),.273),Vector3(.062*cos(a+PI/6.),.06*sin(a+PI/6.),.273),Vector3(0,0,.33),BRONZE,IVORY)
	var k=1.27 if variant==2 else 1.0
	for d in [-1,1]:
		sliver(Vector3(0,.01,-.18),Vector3(d*.184,.07,-.485),Vector3(.077*d,.0,.045),Vector3(0,.066,0),enamel,fin)
		sliver(Vector3(.081*d,.11,.115),Vector3(.236*d,.287*k,-.085),Vector3(.058*d,0,.034),Vector3(0,.055,0),BRONZE,GOLD)
		sliver(Vector3(.051*d,.139,.088),Vector3(.278*d,.18,-.061),Vector3(.043*d,0,.066),Vector3(0,.042,0),GOLD,IVORY)
		sliver(Vector3(.079*d,.087,.208),Vector3(.284*d,.057,.25),Vector3(0,0,.016),Vector3(0,.031,0),BRONZE,IVORY)
		for j in 3:
			var z=.084-.089*j
			var y=.17-.012*j
			sliver(Vector3(.015*d,y,z),Vector3((.249-j*.028)*d,.092-j*.004,z-.13),Vector3(.041*d,.017,.056),Vector3(.02*d,.04,0),pearl if j==0 else enamel,BRONZE)
		sliver(Vector3(.057*d,.131,.211),Vector3(.186*d,.145,.103),Vector3(.025*d,.0,.03),Vector3(0,.028,0),Color("ff3e1a"),IVORY)
	for j in 4:
		var z=.029-.083*j
		var height=(.29-.024*j)*(1.25 if variant==1 else 1.)
		sliver(Vector3(0,.084,z+.069),Vector3(0,height,z-.12),Vector3(.035,0,0),Vector3(0,.017,.071),fin,IVORY)
	cache[key]=done()
	return cache[key]

func wings(variant:int,side:int):
	var key="w"+str(variant)+"_"+str(side)
	if cache.has(key):return cache[key]
	open()
	var color_=[Color("c9552b"),Color("ad3127"),Color("6b368e"),Color("c38d11")][variant]
	var highlight=[Color("75efe8"),Color("ffd185"),Color("dfb6ff"),Color("fff188")][variant]
	for i in 5:
		var origin=Vector3(0,0,.03-i*.027)
		var tip=Vector3(side*(.368-.033*i),.073+.02*i,.071-.096*i)
		var edge=Vector3(.017*i*side,.0,.068)
		sliver(origin,tip,edge,Vector3(.0,.036,0),color_ if i%2==0 else highlight.darkened(.3),IVORY if i<2 else highlight)
		sliver(origin+Vector3.UP*.017,tip,edge*.12,Vector3(0,.013,0),BRONZE,IVORY)
	cache[key]=done()
	return cache[key]
