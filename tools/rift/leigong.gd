extends "res://tools/rift/spirits.gd"
## Bake with --headless --path . --script res://tools/rift/leigong.gd
## One mesh per articulated group. The normal faces +Z and the grip is
## the mallet's pivot. The drum skins retain their individual UV2 tags.
const BRASS=Color("d39140")
const JADE=Color("37958e")
const NIGHT=Color("112337")
const STORM=Color("244660")
const SILVER=Color("b8d4c2")
const CINNABAR=Color("af2e1a")
const FLESH=Color("762222")
const VIOLET=Color("4b2034")
const LIGHT=Color("ffe3a0")
const METAL=1
const FEATHER=2
const SPARK=3
const SILK=4
const CLOUD=5
const DRUM=10
var group=Node3D.new()
var triangles=0

func _initialize():
	group.name="Leigong"
	begin()
	body()
	finish("Torso")
	mask()
	finish("Head")
	for d in [-1.,1.]:
		wing(d)
		finish("PinionL" if d<0. else "PinionR")
	train()
	finish("Sash")
	drums()
	finish("FiveDrums")
	arm(false)
	finish("UpperArm")
	arm(true)
	finish("Forearm")
	mallet()
	finish("Hammer")
	offhand()
	finish("Wedge")
	bank()
	finish("Mist")
	var scene=PackedScene.new()
	var err=scene.pack(group)
	group.free()
	if err==OK:err=ResourceSaver.save(scene,"res://rift/models/leigong.scn",ResourceSaver.FLAG_COMPRESS)
	print("Leigong: ",triangles," triangles. Result ",err)
	quit(0 if err==OK else 1)

func begin():
	at=0
	mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish(label:String):
	mesh.generate_normals()
	var asset=mesh.commit()
	triangles+=asset.surface_get_array_index_len(0)/3
	var node=MeshInstance3D.new()
	node.name=label
	asset.resource_name=label
	node.mesh=asset
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(node)
	node.owner=group
	begin()

func loop(p:Vector3,rx:float,ry:float,w:float,c:Color,k=METAL,n=24):
	var pts=[]
	var rs=[]
	for i in n+1:
		var t=TAU*i/n
		pts.append(p+Vector3(rx*cos(t),ry*sin(t),0))
		rs.append(w)
	sweep(pts,rs,c,c,k,.86,6)

func roll(p:Vector3,d:float,r:float,c:Color,k=METAL):
	var pts=[]
	var rs=[]
	for j in 18:
		var t=j/17.
		var a=TAU*(t*1.15-.34)
		pts.append(p+Vector3(cos(a)*d,sin(a),t*.11)*r*(1.-.89*t))
		rs.append(r*(.02+.16*sin(t*PI)))
	sweep(pts,rs,c,c.lightened(.18),k,.82,5)

# A centreline shared by the vermilion cloth and its narrow gilt piping.
func curve_band(points:Array,radii:Array,base:Color,tip:Color,kind:int,depth:float,edges=7,steps=4):
	var pts=[]
	var rs=[]
	var last=points.size()-1
	for i in last:
		var a=points[maxi(0,i-1)]
		var b=points[mini(last,i+2)]
		for j in steps:
			var t=float(j)/steps
			pts.append(points[i].cubic_interpolate(points[i+1],a,b,t))
			rs.append(lerpf(radii[i],radii[i+1],smoothstep(.0,1.,t)))
	pts.append(points[last])
	rs.append(radii[last])
	sweep(pts,rs,base,tip,kind,depth,edges)

func pauldron(d:float):
	var hub=Vector3(d*.316,.057,.133)
	for i in 4:
		var delta=Vector3(.047*d*i,-.043*i,-.032*i)
		sweep([hub+delta,hub+delta+Vector3(d*.063,.018,.044),hub+delta+Vector3(d*(.19-.016*i),.121-i*.034,.003)],
			[.037,.078-i*.008,.001],NIGHT,STORM,0,.35,9)
		sweep([hub+delta+Vector3.BACK*.032,hub+delta+Vector3(d*.066,.009,.077),hub+delta+Vector3(d*(.19-.016*i),.121-i*.034,.003)],
			[.004,.012,.0],BRASS,LIGHT,METAL,.62,6)
	bead(hub,Vector3(.113,.108,.069),NIGHT,0,12)
	loop(hub+Vector3.BACK*.046,.091,.086,.01,BRASS)
	roll(hub+Vector3.BACK*.07,d,.067,GOLD)
	bead(hub+Vector3.BACK*.084,Vector3(.024,.022,.016),JADE)

func body():
	# Muscles and the crossed, enamelled collar are sculpted relief.
	sweep([Vector3(0,.2,0),Vector3(0,.04,0),Vector3(0,-.17,.02),Vector3(0,-.34,0)],
		[.088,.321,.194,.161],VIOLET,FLESH,0,.63,18)
	for d in [-1.,1.]:
		pauldron(d)
		bead(Vector3(.122*d,.0,.112),Vector3(.152,.104,.083),CINNABAR,0,12)
		bead(Vector3(.254*d,.039,.024),Vector3(.121,.137,.115),FLESH,0,12)
		for j in 2:bead(Vector3(.057*d,-.12-j*.068,.123),Vector3(.069,.043,.025),FLESH)
		var band_=[Vector3(d*.194,.108,.03),Vector3(d*.222,.061,.163),Vector3(d*.136,-.05,.204),Vector3(0,-.126,.212)]
		sweep(band_,[.024,.048,.046,.031],NIGHT,JADE,0,.49,10)
		for i in 3:
			var pt=band_[i+1].lerp(band_[i],.3)
			bead(pt+Vector3.BACK*.026,Vector3.ONE*.023,LIGHT,METAL)
		# Bent legs with banded greaves and three curved claws.
		var knee=Vector3(d*.321,-.369+.041*d,.099)
		var ankle=Vector3(d*.224,-.63+.056*d,.193)
		sweep([Vector3(0,-.243,-.019),Vector3(.17*d,-.309,.008),knee,ankle],
			[.142,.164,.111,.053],NIGHT,STORM,0,.84,12,.093)
		bead(knee,Vector3(.112,.094,.113),STORM,0,12)
		loop(knee+Vector3.BACK*.1,.085,.071,.012,BRASS)
		roll(knee+Vector3.BACK*.109,d,.061,LIGHT)
		for j in 3:
			var at_=knee.lerp(ankle,.44+.18*j)
			bead(at_,Vector3(.084-j*.009,.023,.085-j*.008),GOLD if j==2 else BRASS,METAL)
		bead(ankle,Vector3(.069,.046,.063),FLESH)
		for u in [-1.,0.,1.]:
			var claw=ankle+Vector3(.049*u,-.02,.035)
			sweep([claw,claw+Vector3(.018*u,-.018,.059),claw+Vector3(.019*u,-.075,.077),claw+Vector3(-.01*u,-.104,.074)],
				[.023,.027,.015,.001],BRASS,BONE,METAL,1.,7)
	sweep([Vector3(0,-.204,.012),Vector3(0,-.241,.009),Vector3(0,-.295,.002)],
		[.174,.214,.216],RED,CINNABAR,0,.86,18)
	# Tiger-face clasp and a split pleated kilt.
	for j in range(-3,4):
		var x=.056*j
		var edge=Vector3(x*1.5,-.586+.072*abs(j),.251)
		var line_=[Vector3(x,-.267,.15),Vector3(1.26*x,-.38,.205),edge]
		sweep(line_,[.033,.071,.001],STORM,NIGHT,0,.34,8)
		sweep([line_[0]+Vector3.BACK*.016,line_[1]+Vector3.BACK*.026,edge],
			[.008,.011,.001],GOLD,BRASS,METAL,1.,5)
	bead(Vector3(0,-.248,.216),Vector3(.106,.075,.057),BRASS,METAL,14)
	for d in [-1.,1.]:
		bead(Vector3(.041*d,-.242,.266),Vector3(.023,.014,.014),LIGHT,SPARK)
		sweep([Vector3(.005*d,-.24,.281),Vector3(d*.046,-.217,.279),Vector3(.126*d,-.19,.212)],
			[.009,.017,.002],BRASS,LIGHT,METAL,.66,8)
		sweep([Vector3(d*.065,-.255,.274),Vector3(d*.043,-.283,.269),Vector3(d*.015,-.28,.273)],
			[.012,.017,.001],BRASS,BONE,METAL,.78,8)
	bead(Vector3(0,-.265,.269),Vector3(.025,.025,.02),NIGHT)
	bead(Vector3(0,-.126,.241),Vector3(.054,.061,.037),GOLD,METAL)
	bead(Vector3(0,-.126,.278),Vector3(.031,.039,.016),JADE,SPARK)

func mask():
	# Hooked bird bill, swept brows, ruddy face and a vertical third eye.
	bead(Vector3(0,.008,-.046),Vector3(.22,.222,.2),NIGHT,0,20)
	bead(Vector3(0,-.008,.06),Vector3(.206,.181,.149),CINNABAR,0,22)
	for d in [-1.,1.]:
		sweep([Vector3(d*.143,.008,0),Vector3(d*.231,.037,-.018),Vector3(d*.292,.125,-.09)],
			[.062,.043,.001],FLESH,RED,0,.64)
		loop(Vector3(d*.216,-.069,.045),.032,.053,.012,GOLD)
		bead(Vector3(d*.095,-.016,.181),Vector3(.086,.06,.048),BLACK,0,14)
		bead(Vector3(d*.088,-.018,.222),Vector3(.063,.034,.018),Color("f0ac50"),SPARK,14)
		bead(Vector3(d*.079,-.026,.24),Vector3(.018,.024,.009),BLACK)
		bead(Vector3(d*.075,-.014,.249),Vector3.ONE*.005,LIGHT)
		var brow=[Vector3(d*.02,-.012,.236),Vector3(d*.096,.047,.23),Vector3(d*.18,.081,.15),Vector3(d*.242,.157,.051)]
		sweep(brow,[.019,.046,.039,.001],NIGHT,STORM,0,.67,9)
		sweep([brow[0]+Vector3.BACK*.016,brow[1]+Vector3.BACK*.032,brow[2]+Vector3.BACK*.026,brow[3]],
			[.006,.01,.007,.001],LIGHT,BRASS,METAL,1.,6)
		for i in 3:
			var base=Vector3(d*.124,-.051-i*.03,.158)
			var end=Vector3(d*(.283-.031*i),-.047-i*.082,.105)
			curve_band([base,base+Vector3(d*.068,-.037,.015),end+Vector3(-d*.027,-.02,.011),end],
				[.017,.025,.012,.001],NIGHT,JADE,FEATHER,.6,7,3)
		for i in 3:
			var start=Vector3(d*(.049+.029*i),-.079-i*.017,.212-.013*i)
			var end=Vector3(d*(.247-.028*i),-.166-.053*i,.197-.061*i)
			curve_band([start,start+Vector3(d*.053,-.061,.018),end+Vector3(-d*.066,-.02,.0),end],
				[.019,.035,.018,.001],NIGHT,STORM,0,.54,8,3)
		# Gold lower lids and small curved fangs sit below the hooked bill.
		curve_band([Vector3(d*.05,-.052,.21),Vector3(d*.115,-.06,.211),Vector3(d*.19,-.012,.151)],
			[.005,.012,.001],BRASS,LIGHT,METAL,.82,6,3)
		curve_band([Vector3(d*.054,-.12,.21),Vector3(d*.082,-.115,.249),Vector3(d*.095,-.076,.257)],
			[.017,.014,.001],BRASS,BONE,METAL,.73,7,3)
		# Windswept locks flare outside the ears.
		for j in 4:
			var root_=Vector3(.051*d*j,.152-.012*j,-.048)
			sweep([root_,root_+Vector3(.044*d,.07,.016),root_+Vector3(.094*d,.135-.022*j,-.033),root_+Vector3(.104*d,.21-.025*j,-.14)],
				[.064,.058,.034,.001],VIOLET,RED,0,.74,9)
	loop(Vector3(0,.088,.196),.035,.064,.011,BRASS)
	bead(Vector3(0,.087,.204),Vector3(.021,.047,.016),LIGHT,SPARK,10)
	bead(Vector3(0,.087,.218),Vector3(.007,.024,.006),BLACK)
	curve_band([Vector3(0,-.047,.183),Vector3(0,-.081,.257),Vector3(0,-.135,.308),Vector3(0,-.218,.264)],
		[.064,.082,.041,.002],GOLD,BRASS,METAL,.76,11)
	cord(Vector3(0,-.035,.24),Vector3(0,-.123,.34),.008,BONE,METAL)
	for d in [-1.,1.]:bead(Vector3(d*.042,-.073,.299),Vector3(.011,.018,.008),VIOLET)
	# Bound crown with a flame pearl in its centre.
	for j in 5:
		var x=.069*(j-2)
		sweep([Vector3(x,.138,.104),Vector3(x*1.18,.201,.094),Vector3(x*1.35,.346-.046*abs(j-2),.055)],
			[.017,.053,.003],BRASS,LIGHT,METAL,.49,8)
	bead(Vector3(0,.238,.126),Vector3(.039,.058,.024),JADE,SPARK)

func wing(d:float):
	# Cupped, overlapping primaries with distinct vanes, shafts and trimmed tips.
	for j in 10:
		var t=j/9.
		var start=Vector3(.051*d,.018+.07*t,-.004)
		var end=Vector3(d*(1.33-.387*t*t),.797-1.25*t+.09*sin(PI*t),-.239+.25*t)
		var curve=[start,Vector3(d*.486,.302-.417*t,.006+.016*j),
			Vector3(d*(.85-.119*t),.386-.676*t,.019+.014*j),start.lerp(end,.81)+Vector3(0,-.047,.041),end]
		var colour=STORM.lerp(NIGHT,t)
		var tip=JADE.lerp(SILVER,.29+.19*sin(j*1.8))
		sweep(curve,[.041,.132,.121,.079,.001],colour,tip,FEATHER,.274,10)
		var quill=[]
		for i in 5:quill.append(curve[i]+Vector3.BACK*[.017,.037,.034,.021,.0][i])
		sweep(quill,[.006,.011,.007,.006,.0005],BRASS,SILVER,METAL,.82,5)
		sweep([curve[2]+Vector3.BACK*.031,curve[3]+Vector3.BACK*.021,end],
			[.014,.021,.001],NIGHT,STORM,FEATHER,.24,6)
	for j in 7:
		var y=.316-j*.081
		var pt=Vector3(.39*d,y*.78,.207)
		sweep([Vector3(.05*d,.036,.172),pt,pt+Vector3(d*(.46-.011*j),y*.39,.0)],
			[.034,.119,.001],NIGHT,JADE,FEATHER,.34,10)
		sweep([pt*.63+Vector3.BACK*.12,pt+Vector3.BACK*.045,pt+Vector3(d*.346,y*.29,.016)],
			[.007,.013,.0006],GOLD,BRASS,METAL,.92,6)
	var ridge=[Vector3(0,.01,.138),Vector3(.292*d,.21,.195),Vector3(.529*d,.266,.23),
		Vector3(.802*d,.339,.175),Vector3(1.112*d,.581,.069)]
	sweep(ridge,[.066,.094,.067,.036,.001],BRASS,LIGHT,METAL,.62,10)
	roll(Vector3(.433*d,.187,.292),d,.118,BRASS)

func train():
	for d in [-1.,1.]:
		var trail=[Vector3(d*.12,-.226,-.045),Vector3(d*.447,-.217,.057),Vector3(d*.629,-.472,-.02),
			Vector3(d*.854,-.507,-.098),Vector3(d*1.07,-.263,-.131),Vector3(d*1.31,-.277,-.151)]
		trail[4].y+=d*.062
		trail[5].y+=.124*d+.023
		curve_band(trail,[.025,.085,.064,.072,.05,.003],CINNABAR,Color("c93c21"),SILK,.31,10)
		curve_band([trail[0],trail[1]+Vector3.BACK*.027,trail[2]+Vector3.BACK*.022,trail[3]+Vector3.BACK*.023,trail[4]+Vector3.BACK*.018,trail[5]],
			[.006,.01,.007,.008,.005,.001],GOLD,BRASS,SILK,.7,5)
		curve_band([trail[0],Vector3(d*.42,-.33,.02),Vector3(d*.595,-.617,.035),Vector3(d*.903,-.69,.021)],
			[.03,.05,.022,.001],CINNABAR,RED,SILK,.36,8)

func drums():
	var rack=[]
	for i in 5:
		var pos=Vector3(.395*(i-2),.806-.061*(i-2)*(i-2),.025)
		rack.append(pos)
		var r=.153 if i==2 else .141
		bead(pos,Vector3(r,r,.082),CINNABAR,0,16)
		loop(pos+Vector3.BACK*.019,r,r,.014,BRASS)
		loop(pos+Vector3.BACK*.049,r*.951,r*.951,.016,VIOLET,0)
		loop(pos+Vector3.BACK*.068,r*.842,r*.842,.009,BRASS)
		var skin=pos+Vector3.BACK*.083
		bead(skin,Vector3(r*.81,r*.81,.009),Color("902814"),DRUM+i,24)
		# A raised, squared spiral across the drumhead, with a dark rim.
		var scroll_=[]
		var sizes=[]
		for glyph in [Vector2(-.82,.0),Vector2(-.48,.0),Vector2(-.48,.455),Vector2(.46,.455),
			Vector2(.46,-.429),Vector2(-.24,-.429),Vector2(-.24,.157),Vector2(.175,.157),
			Vector2(.175,-.14),Vector2(-.041,-.14)]:
			scroll_.append(skin+Vector3(glyph.x,glyph.y,.139)*r*.76)
			sizes.append(.0066)
		curve_band(scroll_,sizes,BRASS,LIGHT,METAL,.79,6,2)
		for j in 12:
			var a=TAU*j/12.
			bead(pos+Vector3(cos(a)*r*.962,sin(a)*r*.962,.066),Vector3.ONE*.0115,GOLD,METAL,6)
		if i in [0,4]:
			var dir=1. if i==4 else -1.
			curve_band([pos,pos+Vector3(dir*.146,.103,.028),pos+Vector3(dir*.154,.201,.022),pos+Vector3(dir*.256,.302,-.07)],
				[.047,.061,.026,.001],CINNABAR,GOLD,0,.54,8)
			curve_band([pos,pos+Vector3(dir*.178,.061,.031),pos+Vector3(dir*.25,.181,.035)],
				[.028,.035,.001],RED,BRASS,0,.48,7)
	for i in 4:
		var x=rack[i]
		var y=rack[i+1]
		sweep([x,x.lerp(y,.5)+Vector3(.0,.053,-.004),y],[.033,.024,.033],BRASS,GOLD,METAL,.91,8)
		var knot=x.lerp(y,.5)
		curve_band([knot-Vector3.UP*.08,knot+Vector3(.0,.066,.02),knot+Vector3(.028,.146,.01),knot+Vector3(-.019,.197,-.051)],[.002,.046,.021,.001],RED,GOLD,0,.47)

func arm(fore:bool):
	sweep([Vector3.ZERO,Vector3.UP*.14,Vector3.UP*.46,Vector3.UP*.88,Vector3.UP],
		[.065,.093,.116,.078,.073],FLESH,CINNABAR,0,.96,12)
	if fore:
		sweep([Vector3.UP*.38,Vector3.UP*.61,Vector3.UP*.93],[.122,.105,.081],NIGHT,JADE,0,1.,12)
		for j in 3:
			var y=.4+.245*j
			var r=.125-.018*j
			sweep([Vector3.UP*y,Vector3.UP*(y+.072)],[r,r],BRASS,GOLD,METAL,1.,12)
	else:
		bead(Vector3.UP*.12,Vector3(.14,.271,.126),STORM,0,12)
		sweep([Vector3.UP*.253,Vector3.UP*.33],[.146,.128],BRASS,GOLD,METAL,1.,12)

func fist(p:Vector3,grip=Basis.IDENTITY):
	bead(p,Vector3(.084,.087,.082),FLESH,0,10)
	for i in 4:
		var root_=p+grip*Vector3(0.,.052-.034*i,.0)
		var w=.022-.0011*i
		var across=.064-.004*i
		sweep([root_+grip*Vector3(across,-.001,.024),root_+grip*Vector3(across+.006,.001,.067),
			root_+grip*Vector3(.037,.002,.088),root_+grip*Vector3(-.018,-.004,.081),
			root_+grip*Vector3(-.041,-.009,.051)],[w,w*1.1,w*.95,w*.91,w*.63],CINNABAR,Color("d77b40"),0,1.05,7)
	curve_band([p+grip*Vector3(-.056,.008,.025),p+grip*Vector3(-.074,.048,.064),
		p+grip*Vector3(-.043,.06,.103),p+grip*Vector3(-.012,.022,.096)],
		[.038,.036,.03,.013],FLESH,Color("e9934e"),0,.88,9,3)

func mallet():
	cord(Vector3(0,-.151,0),Vector3(0,.478,0),.033,NIGHT)
	for j in 5:
		var y=.112+.051*j
		sweep([Vector3.UP*y,Vector3.UP*(y+.018)],[.039,.039],BRASS,GOLD,METAL,.94,9)
	bead(Vector3.DOWN*.157,Vector3.ONE*.054,GOLD,METAL)
	fist(Vector3.ZERO)
	var p=Vector3.UP*.43
	sweep([p+Vector3.LEFT*.148,p+Vector3.LEFT*.12,p,p+Vector3.RIGHT*.11,p+Vector3.RIGHT*.132],
		[.014,.117,.103,.117,.001],STORM,NIGHT,0,1.,12)
	for x in [-.114,-.048,.048,.104]:
		sweep([p+Vector3.RIGHT*(x-.012),p+Vector3.RIGHT*(x+.012)],
			[.125,.125],BRASS,LIGHT,METAL,1.,12)
	bead(p+Vector3.BACK*.103,Vector3(.061,.061,.016),GOLD,METAL,12)
	bead(p+Vector3.BACK*.121,Vector3(.033,.033,.01),LIGHT,SPARK)

func offhand():
	var cap=Vector3(.259,-.229,.426)
	var down=Vector3(cos(.98),-sin(.98),.0)
	var palm=cap+down*.218
	sweep([Vector3(.255,.04,.018),Vector3(.475,-.025,.106),Vector3(.51,-.216,.234),palm],
		[.108,.118,.094,.076],FLESH,CINNABAR,0,.96,12)
	var elbow=Vector3(.51,-.216,.234)
	bead(elbow,Vector3(.124,.119,.114),STORM,0,14)
	sweep([elbow,elbow.lerp(palm,.4),elbow.lerp(palm,.87)],[.121,.11,.079],STORM,JADE,0,.94,12)
	for j in 3:
		var t=.024+j*.328
		var r=.131-j*.016
		sweep([elbow.lerp(palm,t),elbow.lerp(palm,t+.078)],[r,r*.978],BRASS,GOLD,METAL,.95,12)
	sweep([cap,cap+down*.078,cap+down*.355,cap+down*.399,cap+down*.66],
		[.077,.041,.039,.092,.001],BRASS,SILVER,METAL,1.,7)
	bead(cap+down*.045,Vector3(.069,.066,.048),GOLD,METAL,9)
	fist(palm,Basis(Vector3.BACK,PI*.5-.98).scaled_local(Vector3(-1.,1.,1.)))

func bank():
	bead(Vector3(0.,-.733,-.067),Vector3(.184,.087,.058),STORM,CLOUD,14)
	for d in [-1.,1.]:
		roll(Vector3(.073*d,-.718,.115),d,.09,JADE,CLOUD)
		curve_band([Vector3(.026*d,-.79,.089),Vector3(.103*d,-.766,.113),Vector3(.181*d,-.802,.085),Vector3(.291*d,-.739,.085)],
			[.019,.022,.013,.001],STORM,JADE,CLOUD,.78,6)
	curve_band([Vector3(-.569,-.763,.0),Vector3(-.151,-.806,.02),Vector3(.022,-.784,.021),Vector3(.241,-.798,.015),Vector3(.53,-.717,.0)],
		[.001,.059,.071,.036,.001],NIGHT,JADE,CLOUD,.61)
	for d in [-1.,1.]:
		for i in 5:
			var p=Vector3(d*(.064+i*.151),-.711+.041*i+.042*cos(i*2.6+d),-.103)
			var rx=.171-i*.017
			bead(p,Vector3(rx,rx*.65,.135),STORM.lerp(NIGHT,.18*i),CLOUD,12)
			roll(p+Vector3.BACK*.14,d,rx*.68,JADE,CLOUD)
		curve_band([Vector3(.0,-.737,-.021),Vector3(.385*d,-.778,-.04),Vector3(.67*d,-.685,-.041),Vector3(.913*d,-.677,-.061),Vector3(d*1.088,-.564,-.09)],
			[.056,.054,.049,.027,.001],NIGHT,JADE,CLOUD,.74,8)
		for j in 2:
			var p=Vector3(d*(.454+.246*j),-.733+.065*j,.051)
			curve_band([p+Vector3(-.19*d,-.02,0),p,p+Vector3(.125*d,-.033,0),p+Vector3(d*.289,.029,0)],
				[.002,.029,.019,.001],STORM,JADE,CLOUD,.6,7)
