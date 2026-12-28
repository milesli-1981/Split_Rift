extends SceneTree
## Build the little spirits as 3D meshes in their own local axes, with the
## brow towards +Z. Each figure has one surface. The animated paint shader
## uses UV2 to identify mask, sleeve, hair, sash and wick.
const BLACK=Color("1d1629")
const HAIR=Color("271b30")
const GOLD=Color("ffbc55")
const RED=Color("df1c24")
const BONE=Color("fff1c5")
const DEEP=Color("36283e")
const DESIGNS=["pilgrim","mourner","vixen","hound","warden"]
const PALETTES=[
	["18605c","94e6c6","ffd168","b73224"],
	["5d3756","eadddc","d41718","67202e"],
	["ce4726","ffdb95","e41817","73241e"],
	["282030","655361","f1a34a","b51710"],
	["110f20","2f2544","a4f8eb","a70c39"]
]
var mesh:SurfaceTool
var at=0
var id=0
var robe:Color
var hem:Color
var silk:Color
var sash:Color

func _initialize():
	for kind in DESIGNS.size():
		id=kind
		at=0
		robe=Color(PALETTES[id][0])
		hem=Color(PALETTES[id][1])
		silk=Color(PALETTES[id][2])
		sash=Color(PALETTES[id][3])
		mesh=SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		if id==2:fox()
		else:person()
		head()
		mesh.generate_normals()
		var hero=mesh.commit()
		hero.custom_aabb=AABB(Vector3(-.94,-1.,-.83),Vector3(1.88,2.15,1.71))
		var destination="res://rift/models/"+DESIGNS[id]+".res"
		var err=ResourceSaver.save(hero,destination,ResourceSaver.FLAG_COMPRESS)
		if err!=OK:quit(2);return
		print(DESIGNS[id]," ",at," vertices / ",hero.surface_get_array_index_len(0)/3," triangles")
	quit()

func v(p:Vector3,c:Color,uv:Vector2,kind:float,drag:float):
	mesh.set_color(c)
	mesh.set_uv(uv)
	mesh.set_uv2(Vector2(kind,drag))
	mesh.add_vertex(p)
	at+=1

func join_rows(start:int,n:int):
	for j in n:
		var a=start+j
		var b=start+(j+1)%n
		for k in [a,b,b+n,b+n,a+n,a]:mesh.add_index(k)

# Closed cross sections along the length of a sleeve, lock of hair or tassel.
func sweep(path:Array,radius:Array,base:Color,tip:Color,kind=0,shape=.78,n=8,pleats=.0,wind=1.):
	var axis=Vector3.BACK
	for j in path.size():
		var tangent:Vector3=(path[mini(path.size()-1,j+1)]-path[maxi(0,j-1)]).normalized()
		if absf(tangent.dot(axis))>.982:axis=Vector3.UP
		var across=tangent.cross(axis).normalized()
		axis=across.cross(tangent).normalized()
		var u=float(j)/(path.size()-1)
		var g=base.lerp(tip,u)
		for i in n:
			var a=i*TAU/n
			var pleat=sin(a*5.+u*3.)*pleats
			var point=path[j]+(across*cos(a)+axis*sin(a)*shape)*radius[j]*(1.+pleat)
			v(point,g*(1.+pleat*.49),Vector2(i/float(n),u),kind,u*wind)
		if j>0:join_rows(at-2*n,n)

func bead(p:Vector3,r:Vector3,col:Color,kind=0,n=8):
	for row in 6:
		var a=PI*(float(row)/5.-.5)
		for i in n:
			var u=TAU*i/n
			var d=Vector3(sin(u)*cos(a),sin(a),cos(u)*cos(a))
			v(p+r*d,col,Vector2(d.x,d.y),kind,clampf(.5+d.y*.5,.0,1.))
		if row>0:join_rows(at-2*n,n)

func cord(a:Vector3,b:Vector3,width:float,col:Color,kind=0):
	sweep([a,b],[width,width],col,col,kind,1.,6)

func drape(start:Vector3,d:float,reach:float,bend:float,c:Color,w:float,kind=4):
	var count=11
	for i in count:
		var u=i/float(count-1)
		var width=w*(1.-u*.41)*(.92+.27*sin(PI*u))
		var q=start+Vector3(d*(reach*u*.93+bend*sin(u*6.03)),.255*u*u-.077*sin(PI*u),-.212*u-.069*sin(u*4.))
		for k in [-1,1]:
			var paint=c.lerp(BONE,.56 if i==count-3 else .0)
			v(q+width*k*Vector3(cos(3.32*u),.61+.29*sin(u*6.),sin(3.32*u)),paint,Vector2(.5+.5*k,u),kind,u)
		if i>0:
			for z in [0,1,2,2,1,3]:mesh.add_index(at-4+z)

func person():
	# A bent, empty robe with a dark inner lining and rolled hem. The
	# two sleeve paths intentionally have unequal reach and falling weight.
	var shift=-.016 if id==0 else .027
	var body=[Vector3(.0,.092,-.087),Vector3(0,-.034,-.04),Vector3(0,-.139,-.027),Vector3(shift,-.211,-.062),Vector3(shift*1.6,-.288,-.133),Vector3(shift*2.4,-.353,-.226),Vector3(shift*2.8,-.37,-.24)]
	sweep(body,[.018,.134,.108,.117,.154,.183,.009],robe.darkened(.5),robe.lerp(hem,.59),3,.66,19,.131)
	sweep([body[4].lerp(body[5],.56),body[5]],[.181,.184],hem,hem.darkened(.19),3,.7,21,.124,.74)
	for d in [-1.,1.]:
		var out=.193+(.009*d if id==1 else .036*d)
		var arm=[Vector3(d*.073,-.016,-.053),Vector3(.137*d,-.064,-.039),Vector3(out*d,-.088+d*.052,.006),Vector3((out+.022)*d,-.071+d*.061,.059),Vector3((out-.02)*d,-.078+d*.05,.102)]
		if id==1 and d>0:
			arm[2]=Vector3(.202,-.095,.053)
			arm[3]=Vector3(.223,-.113,.108)
			arm[4]=Vector3(.242,-.091,.144)
		if id==0:
			arm[2]=Vector3(.141*d,-.119,.047)
			arm[3]=Vector3(.093*d,-.144,.108)
			arm[4]=Vector3(.036*d,-.111,.14)
		sweep(arm,[.04,.066,.071,.054,.044],robe,hem,2,.82,9,.07,.16)
		var base=arm[3]
		var sleeve=[base,base+Vector3(d*.014,-.052,-.035),base+Vector3(d*.047,-.143,-.084),base+Vector3(d*.055,-.224,-.161),base+Vector3(d*.069,-.247,-.183)]
		sweep(sleeve,[.052,.083,.072,.068,.003],hem,robe,2,.85,12,.14)
		sweep([sleeve[2].lerp(sleeve[3],.71),sleeve[3]],[.073,.074],silk,silk,2,.82,11,.105,.76)
		sweep([arm[3],arm[4],arm[4]+Vector3(-d*.028,.013,.026)],[.027,.025,.012],Color("a78368"),BONE,0,.89,7)
		sweep([Vector3(.09*d,-.03,.051),Vector3(.043*d,-.112,.09),Vector3(-.057*d,-.196,.039)],[.024,.022,.011],BONE,silk,0,.47)
		if id!=1 or d<0:drape(Vector3(d*.106,-.121,-.09),d,.18,.05,sash,.033)
		drape(Vector3(d*.106,-.172,-.102),d,.145,.047,hem,.024)
		if id!=0:
			cord(base+Vector3(.0,-.023,.052),base+Vector3(.028*d,-.206,-.119),.012,silk)
	sweep([Vector3(.0,-.16,-.023),Vector3(.006,-.188,-.046)],[.123,.128],sash,sash,0,.87,12)
	bead(Vector3(.0,-.176,.082),Vector3(.035,.028,.021),GOLD,6)
	if id==1:lantern(Vector3(.224,-.246,.172))
	if id==4:
		# The long pennant and mourning staff belong to the black warden.
		cord(Vector3(-.213,-.36,.131),Vector3(-.274,.373,.123),.015,Color("a5835b"))
		for i in 3:
			drape(Vector3(-.272,.278,.125),-1.,.17+.068*i,.068,Color("b3ddc1"),.029)
		bead(Vector3(-.275,.365,.121),Vector3(.055,.079,.057),BONE)
		bead(Vector3(-.275,.394,.167),Vector3(.035,.025,.01),BLACK)

func lantern(p:Vector3):
	cord(p+Vector3(0,.15,0),p,.007,GOLD)
	bead(p,Vector3(.066,.084,.057),Color("ff500b"),6,12)
	for d in [-1.,1.]:
		bead(p+Vector3(.0,.074*d,0),Vector3(.046,.012,.055),GOLD)
		cord(p+Vector3(.0,.07*d,0),p+Vector3(.008,.0,.057),.005,RED)
	cord(p+Vector3(.0,-.068,0),p+Vector3(.0,-.159,0),.013,RED)

func fox():
	for j in [-1.,0.,1.]:
		var d=1. if j>=0. else -1.
		var tail=[Vector3(0,-.17,-.162),Vector3(.096*j,-.181,-.22),Vector3(.247*j+.044,-.075,-.27),Vector3(.284*j,.086,-.245),Vector3(.213*j,.247-absf(j)*.079,-.2),Vector3(.253*j-.068*d,.376-absf(j)*.095,-.14),Vector3(.273*j,.415-absf(j)*.077,-.15)]
		sweep(tail,[.03,.055,.101,.092,.068,.038,.002],Color("9f2d19"),Color("fc9c38"),4,.6,9)
		sweep([tail[4],tail[5],tail[6]],[.071,.041,.002],BONE,Color.WHITE,4,.7,9,.0,.99)
	bead(Vector3(0,-.111,-.036),Vector3(.123,.139,.108),robe)
	for d in [-1.,1.]:
		sweep([Vector3(.081*d,-.081,.0),Vector3(.086*d,-.176,.062),Vector3(.063*d,-.242,.089),Vector3(.067*d,-.25,.11)],[.063,.041,.037,.009],robe,BONE,2)
		sweep([Vector3(.09*d,-.056,.03),Vector3(.125*d,-.13,.047),Vector3(.178*d,-.14,.072),Vector3(.247*d,-.10,.044)],[.032,.061,.034,.005],RED,RED,3)
		drape(Vector3(.148*d,-.121,.00),d,.157,.04,sash,.039)
	bead(Vector3(0,-.141,.123),Vector3(.1,.052,.039),RED)
	bead(Vector3(0,-.166,.157),Vector3(.043,.043,.04),GOLD,6)

func head():
	var dark=id==3
	var skin=Color("bd281d") if dark else BONE
	var hair=Color("5f2b24") if dark else HAIR
	var y=.067 if id!=2 else .014
	var center=Vector3(.0,y,.093)
	if id!=2:bead(Vector3(0,y+.017,.028),Vector3(.18,.191,.163),hair,0,17)
	# Sculpt a taper from the eyebrows down to the cheekbones and chin.
	var radii=[.014,.065,.103,.147,.161,.158,.132,.083,.006]
	for j in radii.size():
		var z=float(j)/(radii.size()-1)
		var yy=(2.*z-1.)*.169
		var r=radii[j]*(1.16 if id==2 else 1.)
		for i in 22:
			var a=i*TAU/22
			var p=Vector3(sin(a)*r,yy,cos(a)*r*.805+.033*(1.-z))
			var uv=Vector2(p.x/(.186 if id==2 else .161),p.y/.169)
			v(center+p,skin,uv,1 if cos(a)>-.1 else 0,0.)
		if j>0:join_rows(at-44,22)
	for d in [-1.,1.]:
		if id==2:
			var root=center+Vector3(.113*d,.064,.015)
			var ear=[root,root+Vector3(.038*d,.087,.0),root+Vector3(.069*d,.198,-.056)]
			sweep(ear,[.092,.074,.003],Color("fa9a42"),BONE,0,.69,10)
			sweep([root+Vector3(0,.038,.053),ear[1]+Vector3(.013*d,.0,.038),ear[2]+Vector3(.0,-.037,.035)],[.047,.039,.001],sash,RED,0,.48,7)
			sweep([center+Vector3(.097*d,-.059,.02),center+Vector3(.18*d,-.021,.037),center+Vector3(.226*d,.039,.064)],[.05,.062,.001],skin,skin)
		else:
			sweep([center+Vector3(.041*d,.152,.024),center+Vector3(.151*d,.101,.046),center+Vector3(.163*d,.0,.066),center+Vector3(.14*d,-.109,.081),center+Vector3(.129*d,-.176,.126)],[.044,.037,.032,.018,.001],BLACK,HAIR,5,.86)
			sweep([center+Vector3(.132*d,.026,-.033),center+Vector3(.177*d,-.048,-.044),center+Vector3(.186*d,-.181,-.087),center+Vector3(.126*d,-.223,-.08),center+Vector3(.169*d,-.356,-.12)],[.042,.044,.036,.032,.001],hair,BLACK,5)
			bead(center+Vector3(.149*d,-.047,.088),Vector3(.019,.032,.021),GOLD)
		if id==3:
			var h=center+Vector3(.119*d,.058,-.036)
			sweep([h,h+Vector3(.079*d,.039,.049),h+Vector3(.127*d,.117,.072),h+Vector3(.128*d,.198,.084),h+Vector3(.068*d,.262,.121)],[.072,.066,.052,.026,.001],Color("c1823a"),BONE,0,.95,10)
			sweep([center+Vector3(.026*d,-.14,.083),center+Vector3(.081*d,-.118,.116),center+Vector3(.082*d,-.063,.127)],[.01,.026,.002],GOLD,BONE)
			bead(center+Vector3(.163*d,-.125,.124),Vector3(.043,.043,.041),Color("672016"))
			drape(center+Vector3(.13*d,.036,-.096),d,.188,.061,RED,.047)
		if id in [0,4]:
			drape(center+Vector3(.118*d,.139,-.086),d,.129,.044,sash,.019)
	if id in [0,4]:
		var headpiece=[center+Vector3(.0,.104,.0),center+Vector3(.0,.182,-.02),center+Vector3(.0,.262 if id==0 else .432,-.037)]
		sweep(headpiece,[.168,.136,.076 if id==0 else .16],Color("252537"),Color("3a3146") if id==4 else robe,0,.88,14)
		var hat=headpiece[2]
		bead(hat,Vector3(.089 if id==0 else .166,.031,.109),BLACK,0,12)
		bead(hat+Vector3(0,.039,0),Vector3(.036,.04,.035),GOLD)
		sweep([headpiece[0],headpiece[0]+Vector3(0,.027,0)],[.173,.162],sash,RED,0,.904,15)
		var slip=center+Vector3(-.016,.148,.15)
		for j in 6:
			var u=j/5.
			for d in [-1.,1.]:
				v(slip+Vector3(.037*d-.044*(1.-u),.23*(1.-u),-.094*sin(2.1*u)+(u-.5)*.036),GOLD if id==0 else BONE,Vector2(d,u),7,u)
			if j>0:
				for k in [0,1,2,2,1,3]:mesh.add_index(at-4+k)
	elif id==1:
		bead(center+Vector3(.0,.187,-.086),Vector3(.114,.089,.089),HAIR,0,14)
		cord(center+Vector3(-.213,.146,.01),center+Vector3(.23,.202,.01),.01,GOLD)
		for i in 6:
			var angle=i*TAU/6
			var p=center+Vector3(-.143+.056*cos(angle),.102+.058*sin(angle),.09)
			bead(p,Vector3(.047,.041,.038),RED)
		bead(center+Vector3(-.143,.102,.124),Vector3(.024,.024,.026),GOLD,6)
		drape(center+Vector3(.116,.054,-.17),1.,.15,.067,RED,.019)
