extends "res://tools/rift/river_architecture.gd"
## Projected near silhouettes for the three valleys. In each model -X
## faces the pass, Y is up. Nothing is warped to fit a screen edge.
const RIDGES=["cloud_court","brush_peak","sky_pagoda","old_laurel","cascade","bamboo","fire_watch","basalt_needle"]
const MOSS=Color("63744d")
const PINE=Color("284a40")
const PALE=Color("a9a291")
const DUSK=Color("3d363e")
const BRONZE_EDGE=Color("c58a46")
const IVORY=Color("d6b788")
var kind:int

func _initialize():
	for i in RIDGES.size():
		kind=i
		rnd.seed=4132+i*291
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match i:
			0:_cloud_court()
			1:_spire()
			2:_pagoda()
			3:_laurel()
			4:_falls()
			5:_steps()
			6:_watchtower()
			7:_volcano()
		st.index()
		var geo=st.commit()
		if not geo or not geo.get_aabb().size.is_finite():
			quit(1)
			return
		print(RIDGES[i]," faces ",geo.surface_get_array_index_len(0)/3," ",geo.get_aabb())
		geo.custom_aabb=AABB(Vector3(-10.,-12.,-16.),Vector3(20.,18.,32.))
		if ResourceSaver.save(geo,DIR+RIDGES[i]+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(2)
			return
	quit()

func _pillar(p:Vector3,width:Vector2,height:float,lean:Vector2,steps:int,facets:int):
	# Fissured, tapering limestone columns. Keep one set of vertical flutes
	# while the slope, weathering and chip depth change at each outcrop.
	var flutes=[]
	var rim=[]
	var color=Color("66615e") if kind<3 else Color("46554f") if kind<6 else Color("402d34")
	for j in facets:
		var yaw=TAU*(j+rnd.randf_range(-.25,.25))/facets
		var d=Vector2(cos(yaw),sin(yaw))*width*rnd.randf_range(.762,1.157)
		flutes.append(d)
		rim.append(rnd.randf_range(-.134,.071))
	var last=[]
	for j in steps+1:
		var u=j/float(steps)
		var rise=pow(u,1.52)
		var ring=[]
		for k in facets:
			var w=.753+.184*sin(1.51+2.6*u)+.073*sin(11.32*u+.3*k)+rnd.randf_range(-.047,.045)
			if j==0:w-=.128
			if kind>=6:w=.69+.32*u
			var d=flutes[k]*w+lean*rise
			var y=height*rise+rim[k]+rnd.randf_range(-.049,.057)
			ring.append(Vector3(d.x,-y,d.y)+p)
		if j>0:
			for k in facets:
				var dye=color.darkened(rnd.randf_range(-.147,.202))
				_face(last[k-1],last[k],ring[k],ring[k-1],dye,30,u)
		last=ring
		if j==0:
			var top=MOSS if kind<6 else DUSK
			for k in facets:
				_face(ring[k-1],ring[k],p,p,top.darkened(.15*sin(k*2.)),31)

func _mount(w:float,l:float,steep=false):
	var edge=Vector2(w,l)
	_pillar(Vector3.ZERO,edge,5.94,Vector2(.32,-.32),13,19)
	for i in 22:
		var yaw=TAU*i/22.
		var a=Vector2(cos(yaw),sin(yaw))*edge*rnd.randf_range(.639,1.042)
		var y=rnd.randf_range(-.89,.043)
		if steep:y+=.33*cos(i*1.281)-.167
		var width=rnd.randf_range(.173,.53)
		var root=Vector3(a.x,y,a.y)
		_pillar(root,Vector2(width,width*1.32),5.66,-a*.16,9,9)
		if kind<6 and i%4!=1:
			_cushion(root,width*(.833+.416*rnd.randf()),rnd.randf())

func _cushion(pos:Vector3,w:float,seed:float):
	# Horizontal, broken clouds of short pine sprays. Darker undersides.
	var tag=37 if kind in [3,4,5] and seed>.49 else 34
	for j in 10:
		var a=j*2.399+seed*6.
		var dir=Vector3(cos(a),.0,sin(a))
		var d=Vector3(-dir.z,0.,dir.x)
		var reach=dir*rnd.randf_range(.68,1.24)*w
		var lift=Vector3.UP*(.18+.37*cos(j*.71))*w
		var p=pos+lift*.176
		var q=pos+reach+lift
		var wide=d*w*.59+Vector3.UP*(.19*sin(j*3.124)*w)
		_sprig(p,q,wide,Vector3.UP*.16*w,tag,seed)

func _crook(points:Array,thickness:float):
	for j in points.size()-1:
		var r=thickness*(1.-.78*j/(points.size()-1))
		_twig(points[j],points[j+1],r,r-thickness*.71/(points.size()-1))

func _pine(p:Vector3,scale_:float,yaw:float):
	var b=Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_)
	var line=[p,p+b*Vector3(.089,.391,.0),p+b*Vector3(-.335,.714,.084),
		p+b*Vector3(-.31,.892,.031),p+b*Vector3(-.653,1.235,.0)]
	_crook(line,.117*scale_)
	for i in 8:
		var k=1+i%4
		var a=i*2.4+.21
		var dir=b*Vector3(cos(a),0,sin(a))
		var base=line[k]
		var knuckle=base+dir*(.234+.133*cos(a))+Vector3.UP*.096*scale_
		var tip=knuckle+dir*rnd.randf_range(.253,.46)+Vector3.UP*.143*scale_
		_crook([base,knuckle,tip],.039*scale_)
		for j in 3:
			var stem=b*Vector3(cos(a+j*2.11),.361,sin(a+j*2.11))
			var q=tip+stem*rnd.randf_range(.111,.31)
			_twig(tip,q,.016*scale_,.006*scale_)
			_cushion(q,rnd.randf_range(.17,.396)*scale_,rnd.randf_range(.0,.91))

# Extend the bearing stone down through the rock. The top of each riser
# overlaps its tread. Downhill steps remain supported from either side.
func _footing(tread:Vector3,width:float,depth:float):
	var lower=-2.16 if kind==6 else -4.19
	var upper=tread.y-.035
	var center=Vector3(tread.x,(upper+lower)*.5,tread.z)
	_box(center,Vector3(width,upper-lower,depth),DUSK if kind==6 else STONE,4)

func _cloud_court():
	_mount(1.19,1.23)
	_box(Vector3(.0,.069,.0),Vector3(1.76,.209,1.98),STONE,4)
	_box(Vector3(.0,.182,.0),Vector3(1.86,.054,2.08),EDGE,12)
	var p=Vector3(.08,.213,.0)
	_box(p+Vector3(.097,.371,0.),Vector3(.81,.749,1.08),PALE,17)
	for side in [-1.,1.]:
		for z in [-.76,.0,.76]:
			var base=p+Vector3(.601*side,.0,z)
			_lathe(base,.049,.837,.041,WOOD)
			_lathe(base,.073,.085,.073,ASH,12)
			_lathe(base+Vector3.UP*.681,.061,.041,.064,GILT)
			_bracket(base+Vector3.UP*.699,side,.0)
		var door=Vector3(-.344,.606,side*.248)
		_box(door,Vector3(.032,.691,.466),BROWN)
		_box(door+Vector3.LEFT*.023,Vector3(.026,.432,.396),IVORY,2,.65)
		_rod(Vector3(-.569,.91,.76*side),Vector3(.72,.91,.76*side),.098,BROWN)
		_balustrade(Vector3(-.889,.204,.982*side),Vector3(.881,.204,.982*side),.213,11,true)
	_roof(Vector3(.081,1.003,.0),.998,1.192,.413)
	_pine(Vector3(-.938,.0,.848),.92,-.448)
	_pine(Vector3(-.693,.0,-1.042),.713,.63)
	for i in 9:
		var p1=Vector3(-.9-.069*i,.17-.073*i,.0)
		_footing(p1,.069,.561)
		_box(p1,Vector3(.091,.116,.598),ASH,4)
		for d in [-1.,1.]:
			_rod(p1+Vector3(0.,0.,d*.307),p1+Vector3(-.071,-.073,d*.307),.061,EDGE,12)

func _spire():
	_mount(.659,.834,true)
	_pine(Vector3(.0,.0,-.27),1.127,-.13)
	_pine(Vector3(-.51,-1.039,.56),.647,.38)
	_pillar(Vector3(.63,.507,1.21),Vector2(.493,.588),6.3,Vector2(.18,-.19),15,11)
	_cushion(Vector3(.63,.507,1.21),.466,.697)

func _pagoda():
	_mount(.877,.972,true)
	_lathe(Vector3(.0,-.112,.0),.764,.316,.696,ASH,4,8)
	for j in 4:
		var y=.199+j*.599
		var r=.728-.089*j
		_lathe(Vector3(.0,y,.0),r*.686,.617,r*.608,IVORY,17,8)
		_lathe(Vector3(.0,y+.027,.0),r*.81,.069,r*.804,WOOD,0,8)
		for i in 8:
			var a=TAU*i/8.
			var b=TAU*(i+1)/8.
			var d=Vector3(cos(a),0,sin(a))
			var e=Vector3(cos(b),0,sin(b))
			var foot=d*r*.71+Vector3.UP*y
			_rod(foot,foot+Vector3.UP*.552,.052,BROWN)
			_rod(foot+Vector3.UP*.18,e*r*.71+Vector3.UP*(y+.18),.019,GILT)
			_rod(foot+Vector3.UP*.446,e*r*.71+Vector3.UP*(y+.446),.056,WOOD)
			var q=Vector3.UP*(y+.507)
			var edge=d*r*1.312+q+Vector3.UP*.113
			var tip=e*r*1.312+q+Vector3.UP*.113
			var mid=(d+e)*r*.662+q
			var apex=q+Vector3.UP*(.59 if j==3 else .448)
			_face(edge,mid,apex,apex,TILE,1,0.,Vector4(0,0,5,1))
			_face(mid,tip,apex,apex,TILE,1,0.,Vector4(5,0,10,1))
			_rod(edge,apex,.035,RIDGE,11)
			_rod(edge,mid,.038,RIDGE,11)
			_rod(mid,tip,.038,RIDGE,11)
			_rod(edge,edge+d*.036+Vector3.UP*.098,.019,GILT)
			_lathe(edge,.028,-.068,.041,BRONZE_EDGE)
	_lathe(Vector3(.0,2.98,.0),.083,.436,.006,GILT)
	for i in 5:_lathe(Vector3(.0,3.016+i*.057,.0),.125-.017*i,.024,.08-.012*i,GILT)
	_pine(Vector3(-.626,.047,.49),.683,-.72)

func _wisteria(p:Vector3,w:float):
	var seed=rnd.randf()
	var bottom=p+Vector3(.069,-1.,.061)*w
	var yaw=seed*2.721
	for i in 2:
		var a=yaw+i*PI*.5
		var width=Vector3(cos(a),.0,sin(a))*.174*w
		_sprig(p,bottom,width,width.cross(Vector3.UP)*.44,35,seed)

func _laurel():
	_mount(1.133,1.26)
	var base=[Vector3(.26,-.201,.17),Vector3(.0,.453,.006),Vector3(.117,.744,-.016),
		Vector3(-.083,1.153,.0),Vector3(.12,1.556,-.077),Vector3(-.031,2.03,.184)]
	_crook(base,.334)
	for i in 11:
		var a=TAU*i/11.
		var dir=Vector3(cos(a),.0,sin(a))
		var end=dir*rnd.randf_range(.81,1.273)
		_crook([base[2],base[1]+dir*.28,dir*.77+Vector3.UP*.131,end,end+Vector3.DOWN*.38],.126)
		var start=base[3+i%3]
		var joint=start+dir*.433+Vector3.UP*rnd.randf_range(-.15,.37)
		var tip=joint+dir*rnd.randf_range(.318,.858)+Vector3.UP*(.229+.263*cos(i*2.))
		_crook([start,joint,tip],.095)
		for j in 5:
			var ray=dir.rotated(Vector3.UP,rnd.randf_range(-1.61,1.32))
			var branch=tip+ray*rnd.randf_range(.201,.614)+Vector3.UP*rnd.randf_range(-.126,.351)
			_crook([tip,tip+ray*.17+Vector3.UP*.119,branch],.047)
			_cushion(branch,rnd.randf_range(.283,.574),rnd.randf())
			if (j+2*i)%5==1:
				for s in 4:
					var hook=branch+ray*s*.051
					_twig(branch,hook+Vector3.UP*.018,.01,.006)
					_wisteria(hook,rnd.randf_range(.417,1.109))
	# One faded scarlet votive cord, tightly wound around the trunk.
	for j in 3:
		for k in 12:
			var a=TAU*k/12.
			var b=TAU*(k+1)/12.
			var p=base[3]+Vector3.UP*(.031*j-.024)
			_rod(p+Vector3(cos(a),.11*sin(a),sin(a))*.221,p+Vector3(cos(b),.11*sin(b),sin(b))*.221,.026,Color("9e3428"))

func _falls():
	_mount(1.023,1.312)
	var lip=Vector3(-.82,.047,.0)
	for s in [-1.,1.]:
		var root=Vector3(-.569,.132,.853*s)
		_pillar(root,Vector2(.568,.461),5.44,Vector2(-.203,.179*s),12,11)
		_pine(root,.696+.209*s,.868*s)
		for j in 9:_wisteria(root+Vector3(-.44,.0,.044*j*s),rnd.randf_range(.28,.864))
	# A shallow head pool spills out over a projecting lip. Each filament
	# curves further out initially and then falls vertically under gravity.
	_face(lip-Vector3.BACK*.648,lip+Vector3.BACK*.648,
		lip+Vector3(1.9,.0,.738),lip+Vector3(1.939,.0,-.814),Color("5c9990"),33)
	for i in 23:
		var z=-.612+.054*i
		var seed=rnd.randf()
		var span=.063*rnd.randf_range(.65,1.48)
		var a=lip+Vector3(.127*seed,.044,z)
		var b=a+Vector3.BACK*span
		for k in 21:
			var t=(k+1)/21.
			var dx=.621*t+.406*(1.-exp(-t*7.7))
			var p=lip+Vector3(.127*seed-dx-.373*t*seed,.044-5.437*t*t,z+.087*t*cos(seed*3.))
			var q=p+Vector3.BACK*(span*(1.+.664*t))
			_face(a,b,q,p,Color("85b7b2"),32,seed,Vector4(.0,k/21.,1.,t))
			a=p
			b=q
	for j in 12:
		var p=Vector3(.42,.016,-.99+.181*j)
		_box(p,Vector3(.51,.127,.186),ASH,4)
		for s in [-1.,1.]:
			var side=p+Vector3(.238*s,.082,.0)
			if j%3==0:_rod(side,side+Vector3.UP*.236,.046,EDGE,12)
			_rod(side+Vector3.UP*.176,side+Vector3(.0,.176,.186),.035,ASH,12)

func _steps():
	_mount(.894,1.033,true)
	for i in 21:
		var foot=Vector3(rnd.randf_range(-.32,.817),-.021,rnd.randf_range(-1.06,1.06))
		var end=foot+Vector3(rnd.randf_range(-.767,.293),rnd.randf_range(1.07,2.863),rnd.randf_range(-.413,.411))
		var dir=foot.direction_to(end)
		_rod(foot,end,.033,PINE,10)
		for j in 8:
			var knot=foot.lerp(end,(j+1)*.125)
			_rod(knot,knot+dir*.027,.041,MOSS,10)
			if j<3:continue
			var yaw=j*2.4+i*1.673
			var twig=Vector3(cos(yaw),.473,sin(yaw))
			var q=knot+twig*.226
			_rod(knot,q,.011,PINE,10)
			for m in 6:
				var mid=knot.lerp(q,.375+m*.125)
				var blade=twig.rotated(Vector3.UP,.876*(1.-2.*(m%2)))*.219
				blade.y-=.067+m*.044
				_leaf(mid,mid+blade,Vector3(-blade.z,.034,blade.x)*.148,MOSS.darkened(.421*rnd.randf()),float(j)*.124)
	for i in 13:
		var step=Vector3(-.86,-.031-.074*i,-.84+i*.131)
		_footing(step,.292,.131)
		_box(step,Vector3(.331,.141,.173),ASH,4)
		if i%4==0:_cushion(step+Vector3.LEFT*.19,.241,.801)

func _watchtower():
	_mount(.847,.961)
	_box(Vector3(.0,.103,.0),Vector3(1.27,.22,1.443),DUSK,4)
	_box(Vector3(.0,.239,.0),Vector3(1.34,.083,1.496),ASH,12)
	for d in [-1.,1.]:
		for s in [-1.,1.]:
			var p=Vector3(.431*d,.281,.628*s)
			_lathe(p,.076,1.049,.063,OX,0)
			_lathe(p,.121,.212,.102,STONE,12)
			_bracket(p+Vector3.UP*.917,d,.0)
		_rod(Vector3(.463*d,1.14,-.85),Vector3(.463*d,1.14,.85),.107,DARK)
		_rod(Vector3(.615*d,.37,-.743),Vector3(.615*d,.37,.743),.079,BROWN)
		_lamp(Vector3(-.546,1.156,.701*d),.842)
	_box(Vector3(.0,.632,.0),Vector3(.533,.68,.32),DARK,4)
	_lathe(Vector3(.0,.94,.0),.17,.317,.041,GILT,20,8)
	_roof(Vector3(.0,1.273,.0),.819,.953,.361)
	for j in 7:
		var p=Vector3(-.716-.114*j,.225-.063*j,.0)
		_footing(p,.114,.794)
		_box(p,Vector3(.141,.097,.837),STONE,4)
		_box(p+Vector3(-.061,.041,.0),Vector3(.027,.024,.806),ASH,12)
		for d in [-1.,1.]:
			var rail=p+Vector3(.0,.08,d*.404)
			_rod(rail+Vector3(.057,.0315,.0),rail-Vector3(.057,.0315,.0),.086,ASH,12)
			if j in [0,3,6]:
				_box(rail+Vector3.UP*.076,Vector3(.108,.248,.1),STONE,4)
				_lathe(rail+Vector3.UP*.2,.073,.05,.036,BRONZE_EDGE,12,6)
				_lathe(rail+Vector3.UP*.25,.042,.054,.002,GILT,0,6)

func _volcano():
	_mount(.74,1.29,true)
	for j in 8:
		var a=j*2.432
		var root=Vector3(.688*cos(a),-.31,.953*sin(a))
		var top=root+Vector3(.471*cos(a),.416+.633*rnd.randf(),.413*sin(a))
		var radius=.11+.087*rnd.randf()
		for k in 6:
			var u=TAU*k/6.
			var v=TAU*(k+1)/6.
			var p=Vector3(cos(u),.0,sin(u))*radius
			var q=Vector3(cos(v),.0,sin(v))*radius
			_face(root+p,root+q,top+q*.34,top+p*.34,DUSK,30)
			_face(top+p*.34,top+q*.34,top+Vector3.UP*.16,top+Vector3.UP*.16,STONE,30)
