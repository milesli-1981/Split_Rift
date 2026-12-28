extends "res://tools/rift/spirits.gd"
## Bake the swordsman's hanging peak and its five weapons without reimporting
## the actors. Local +Z looks out of the screen, +Y points to the sky.
## The bake, the F3 preview and a live duel all use the same authored scale.
const ROCK=0
const LICHEN=1
const BARK=2
const NEEDLE=3
const KNOT=4
const ROPE=5
const STEEL=6
const METAL=7
const GRIP=8
const THREAD=9
const JEWEL=10
const ORE=Color("e9ab56")
const SHALE=Color("3e5863")
const QUARTZ=Color("c9c4a1")
const UMBER=Color("513527")
const VERMILION=Color("df3622")
var die=RandomNumberGenerator.new()

func _initialize():
	quit(0 if bake_peak() else 2)

func bake_peak()->bool:
	die.seed=921074
	_begin_shape()
	_ridge()
	_pine()
	if not _save_shape("cairn",1.65):return false
	for i in 5:
		_begin_shape()
		_old_sword(i)
		if not _save_shape("relic_"+str(i),.69):return false
	return true

func _begin_shape():
	at=0
	mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)

func _save_shape(label:String,r:float)->bool:
	mesh.generate_normals()
	var asset=mesh.commit()
	asset.custom_aabb=AABB(-Vector3.ONE*r,Vector3.ONE*2.*r)
	var path="res://rift/models/"+label+".res"
	var err=ResourceSaver.save(asset,path,ResourceSaver.FLAG_COMPRESS)
	print(label,"  ",at," vertices / ",asset.surface_get_array_index_len(0)/3," triangles")
	if err!=OK:push_error("Could not save "+path)
	return err==OK

func rnd(a:float,b:float)->float:
	return die.randf_range(a,b)

# Each shoulder of the mountain is an irregular tapered column. Broad faces
# get a painted light-to-dark wash, tiny slivers are split off along the grain.
func _crag(pos:Vector3,r:Vector2,h:float,lean:Vector2,albedo:Color,green:float):
	var count=die.randi_range(8,13)
	var offset=rnd(-.36,.36)
	var facets=[]
	for j in count:
		var a=TAU*(j+rnd(-.19,.19))/count+offset
		var xy=Vector2(sin(a),cos(a))*rnd(.81,1.17)
		facets.append(Vector3(xy.x,rnd(-.075,.035)+xy.y*.054,xy.y))
	for k in 8:
		var depth:float=[1.,.78,.49,.24,.075,0.,-.024,-.028][k]
		var w:float=[.006,.644,.81,.91,1.,.924,.677,.001][k]
		var color_=albedo.lerp(Color("102437"),clampf(.92*depth+.04,.0,.95))
		if k>=5:color_=color_.lerp(QUARTZ,[.1,.52,.7][k-5])
		if k>=6:color_=color_.lerp(Color("758748"),.61*green)
		for j in count:
			var a=facets[j]
			var size_=w*rnd(.91,1.078)
			var alt=(.8+.3*depth)*a.y+.976*minf(.0,a.y)*depth
			var p=Vector3(a.x*r.x*size_+lean.x*depth,(alt-depth)*h,a.z*r.y*size_+lean.y*depth)
			if k==0:p.y=lerpf(p.y,-1.13*h,.964)
			if k==7:p.y=.018*h
			var c=color_*clampf(.86+.18*cos(j*5.712)+.16*p.z/r.y+.14*a.y,.55,1.3)
			v(pos+p,c,Vector2(float(j)/count,depth),ROCK,green)
		if k>0:join_rows(at-2*count,count)

func _ridge():
	# Under the shelf, a dark keel with steep stone ribs and narrower spurs.
	_crag(Vector3(-.031,-.028,-.025),Vector2(.59,.372),.663,Vector2(-.047,-.099),SHALE,.81)
	_crag(Vector3(-.399,.005,-.108),Vector2(.29,.304),.792,Vector2(.095,-.082),Color("56645c"),1.)
	_crag(Vector3(.33,-.006,-.167),Vector2(.317,.281),.443,Vector2(-.109,.0),Color("748077"),.78)
	for row in [
		[-.686,-.084,.003,.138,.206,.312,.097],[-.534,-.061,.146,.186,.197,.443,.105],
		[-.41,-.109,.231,.132,.182,.671,.064],[-.258,-.048,.322,.144,.189,.941,.048],
		[-.134,-.085,.352,.112,.178,.477,.079],[.03,-.021,.336,.181,.21,.676,.058],
		[.181,-.089,.38,.092,.109,.529,-.039],[.296,-.058,.216,.213,.226,.482,-.094],
		[.422,-.092,.208,.166,.159,.593,-.009],[.564,-.017,.086,.172,.199,.322,-.111],
		[.628,-.129,.077,.101,.12,.221,-.044],[.704,.039,-.069,.108,.159,.306,-.103]]:
		var p=Vector3(row[0],row[1],row[2])
		_crag(p,Vector2(row[3],row[4]),row[5],Vector2(row[6],-.052),SHALE.lerp(QUARTZ,rnd(.0,.47)),rnd(.0,1.))
		for j in 3:
			var small=p+Vector3(rnd(-.076,.083),rnd(-.04,.012),row[4]*rnd(.17,.74))
			var r=rnd(.046,.115)
			_crag(small,Vector2(r,.86*r),r*rnd(1.3,3.98),Vector2(-.24*r,-.13*r),SHALE.lerp(QUARTZ,rnd(.15,.47)),.848)
			_moss(small+Vector3.UP*.016,r*.91)
	# Hanging seams break the outline below the clouds. Separate dark
	# channels between ridges pick up reflected sky.
	for rib in [[-.576,-.225,.173,.114,.393],[-.354,-.429,.31,.101,.513],[-.173,-.368,.39,.12,.69],
			[-.051,-.221,.458,.077,.446],[.128,-.299,.384,.098,.548],[.276,-.16,.421,.069,.493],[.402,-.274,.258,.061,.281]]:
		var origin=Vector3(rib[0],rib[1],rib[2])
		_crag(origin,Vector2(rib[3],.132),rib[4],Vector2(.043,-.139),Color("778585"),.19)
		for j in 4:
			var offs=Vector3(rnd(-.069,.069),rnd(-.101,.105),rnd(.031,.087))
			_crag(origin+offs,Vector2(rnd(.026,.058),.058),rib[4]*rnd(.357,.921),Vector2(.043,-.078),Color("627578"),.072)
			if j%2:_moss(origin+offs,.042)
	# Moss pillows interrupt the silhouette. Dry roots trace cracks in the cliff.
	for j in 36:
		var a=rnd(-1.48,1.51)
		var p=Vector3(.61*sin(a),rnd(-.065,-.019),.453*cos(a))
		_moss(p,rnd(.043,.117))
	for j in 11:
		var d=signf(j-5.5)
		var u=rnd(.03,.89)
		var root=Vector3(d*(.14+.449*u),-.036,.425-.221*u)
		var n=rnd(.18,.494)
		var path=[root-Vector3(.05,.052,.089),root]
		var widths=[.01,.012]
		for s in 6:
			var t=(s+1)/6.
			path.append(root+Vector3(.019*sin(t*9.+j)-.026*d*t,-t*n,.137*sin(2.64*t)))
			widths.append(.009*(1.-.93*t))
		sweep(path,widths,Color("576745"),Color("342425"),BARK,.65,5)
		for k in 6:
			var stem=path[k+1]
			var end=stem+Vector3(.033*cos(7.*k+j),-.054*rnd(.41,1.1),.021)
			_fan(stem,end,.014,Color("81934d"),LICHEN)

func _moss(p:Vector3,r:float):
	var c=Color("345847").lerp(Color("acaa4a"),rnd(.0,.81))
	bead(p,Vector3(r,r*.367,r*.852),c,LICHEN,6)
	for j in 4:
		var x=rnd(-.92,.92)*r
		var base=p+Vector3(x,.016,r*.41)
		var top=base+Vector3(rnd(.01,.033)+.37*x,rnd(.019,.064),rnd(-.021,.019))
		_fan(base,top,.008,c.lightened(.23),LICHEN)

func _fan(a:Vector3,b:Vector3,w:float,c:Color,kind:int):
	var side=Vector3((a.y-b.y),b.x-a.x,.016).normalized()*w
	v(a-side,c.darkened(.23),Vector2.ZERO,kind,.0)
	v(a+side,c,Vector2.RIGHT,kind,.0)
	v(b,c.lightened(.17),Vector2.UP,kind,1.)
	for i in [at-3,at-2,at-1]:mesh.add_index(i)

# The long negative space between the trunk and the branches must remain
# visible at gameplay size. Needle fans grow from layered, wind-pruned boughs.
func _bough(rows:Array):
	var path=[]
	var widths=[]
	for v4 in rows:
		path.append(Vector3(v4[0],v4[1],v4[2]))
		widths.append(v4[3])
	sweep(path,widths,Color("382629"),Color("725035"),BARK,.84,9,.073)
	if widths.front()<.026:return
	# Broken strips of the sunlit grain follow the twist, even in profile.
	for j in 3:
		var line=[]
		var tap=[]
		for i in path.size():
			var u=float(i)/(path.size()-1)
			var a=1.142*j-1.2+sin(5.*u+j*2.4)*.56
			var w=widths[i]
			line.append(path[i]+Vector3(.89*sin(a),.38,.83*cos(a))*w)
			tap.append(w*.123)
		sweep(line,tap,UMBER,Color("c39a62"),BARK,1.,4)

func _pine():
	for d in [-1.,1.]:
		for i in 4:
			var x=d*rnd(.14,.298)
			var z=rnd(.052,.314)
			_bough([[-.482,.099,-.135,.057],[-.522+x*.39,.053,-.101+z*.36,.039],[-.508+x*.8,.035,-.12+z,.028],[-.492+x,-.074,-.076+z,.006]])
	_bough([[-.41,-.069,-.123,.146],[-.512,.101,-.14,.097],[-.65,.208,-.14,.087],[-.69,.298,-.122,.077],
		[-.673,.357,-.117,.075],[-.52,.457,-.082,.068],[-.453,.549,-.136,.062],[-.475,.624,-.151,.053],
		[-.581,.691,-.152,.042],[-.592,.764,-.114,.033],[-.507,.817,-.134,.024],[-.257,.857,-.148,.009]])
	_bough([[-.467,.597,-.141,.049],[-.374,.621,-.113,.036],[-.226,.606,-.118,.032],
		[-.127,.661,-.139,.027],[.059,.66,-.141,.021],[.142,.717,-.109,.019],[.333,.731,-.113,.007]])
	_bough([[-.19,.628,-.127,.021],[-.091,.599,-.183,.013],[.139,.627,-.19,.01],[.198,.672,-.197,.004]])
	_bough([[-.701,.312,-.145,.052],[-.781,.316,-.102,.037],[-.854,.392,-.043,.027],[-.938,.392,-.022,.019],
		[-1.016,.361,-.031,.014],[-1.127,.391,-.066,.003]])
	_bough([[-.686,.358,-.111,.034],[-.743,.488,-.086,.022],[-.712,.539,-.075,.018],[-.812,.642,-.106,.004]])
	_bough([[-.565,.694,-.149,.033],[-.672,.695,-.096,.023],[-.777,.746,-.071,.016],[-.861,.705,-.089,.009]])
	_bough([[-.595,.768,-.131,.024],[-.626,.847,-.133,.016],[-.48,.923,-.137,.003]])
	_bough([[-.565,.42,-.121,.037],[-.48,.394,-.045,.022],[-.385,.439,.0,.012],[-.29,.436,.029,.002]])
	_bough([[-.612,.41,-.136,.022],[-.757,.487,-.091,.016],[-.829,.469,-.143,.01],[-.94,.548,-.151,.002]])
	_bough([[-.58,.795,-.174,.018],[-.812,.803,-.14,.011],[-.962,.843,-.102,.01],[-1.127,.815,-.117,.005]])
	_bough([[-.22,.636,-.164,.016],[-.149,.57,-.209,.011],[-.071,.558,-.219,.007],[-.029,.582,-.25,.002]])
	_bough([[.331,.738,-.103,.019],[.388,.71,-.103,.012],[.449,.653,-.13,.009],[.477,.638,-.133,.003]])
	# Narrow red silk tied around the old fork, two ends free in the wind.
	for i in 3:
		var p=Vector3(-.816-.014*i,.362+.014*i,-.064+.009*i)
		sweep([p,p+Vector3(-.017,.016,.009)],[.044,.042],VERMILION,Color("ff9861"),ROPE,.89,8)
	for j in 2:
		var ps=[]
		var widths=[]
		for i in 17:
			var u=i/16.
			ps.append(Vector3(-.844-.357*u-.097*sin(u*4.7)-.143*u*j,.372-.438*u+.128*u*j+.053*sin(6.*u),-.061+.092*u+.069*sin(4.1*u)))
			widths.append((.021-.006*j)*(.13+.87*pow(1.-u,.48)))
		sweep(ps,widths,Color("ac1714"),Color("ff6331"),KNOT,.314,6)
	for row in [
			[-1.064,.419,-.057,.199,.087],[-.863,.484,-.047,.229,.106],[-.747,.603,-.086,.122,.064],
			[-.819,.733,-.129,.291,.103],[-.693,.841,-.174,.263,.119],[-.437,.886,-.183,.319,.1],
			[-.268,.861,-.086,.232,.109],[-.146,.764,-.153,.179,.093],[-.362,.487,.002,.124,.061],
			[.006,.752,-.106,.233,.089],[.212,.787,-.103,.235,.113],[.406,.758,-.184,.171,.074],
			[.219,.709,-.18,.167,.049],[-1.04,.85,-.149,.166,.078],[.507,.656,-.118,.141,.052]]:
		_pad(Vector3(row[0],row[1],row[2]),row[3],row[4])

func _pad(center:Vector3,reach:float,h:float):
	for i in 15:
		var a=TAU*i/15.
		var d=rnd(.19,.94)
		var x=sin(a)*d
		var z=cos(a)*d
		var r=reach*rnd(.198,.445)
		var p=center+Vector3(reach*x,h*(.43-.814*d*d)+rnd(-.017,.026),reach*z*.64)
		var base=center-Vector3.UP*h*.87
		var stem=p-Vector3.UP*h*rnd(.18,.36)
		sweep([base,base.lerp(stem,.75)-Vector3.UP*.022,stem],[.009,.006,.003],UMBER,Color("302526"),BARK,1.,4)
		var shade=clampf(.54-.33*x-.3*z+.13*sin(float(i)*4.62),.0,1.)
		var color_=Color("08232c").lerp(Color("417149"),shade)
		# Broad under-sprays in shade, with thin sunlit needles crossing
		# them at a shallower angle. The wind blows from right to left.
		for k in 3:
			var node=stem+Vector3(rnd(-.16,.19),rnd(-.21,.21),rnd(-.68,.68))*r
			for j in 17:
				var angle=rnd(-1.89,1.71)
				var s=Vector3(sin(angle)-.3,cos(angle),rnd(-.72,.73))
				var tip=node+s*Vector3(1.18,.731,.83)*rnd(.67,1.21)*r
				var coat=shade*(.21+.79*maxf(.0,cos(angle)))*(.31+maxf(.0,s.z))
				var tone=color_.lerp(Color("d2cd64"),clampf(coat*(1. if k==2 else .157),.0,.774))
				var w=.03 if k==2 else (.112 if k==1 else .217)
				_fan(node,tip,r*w,tone,NEEDLE)

# All five blades meet the target at the same point. Cross sections, fuller,
# pommel, guard, hilt colour and knot differ, even when the weapons are pooled.
func _old_sword(i:int):
	var width:float=[.027,.034,.045,.026,.032][i]
	var length_:float=[.204,.212,.237,.257,.193][i]
	var guard:float=[.069,.092,.088,.069,.088][i]
	var cord_color=Color(["0b4445","621621","11434b","423227","4b1b21"][i])
	var stone=Color(["659d85","cb4624","63e2cf","d8e8a1","79dbc7"][i])
	var pommel=length_+.164
	var crescent:float=[-.027,.012,-.036,.027,-.012][i]
	var taper:float=[.43,.56,.87,.29,.74][i]
	for j in 9:
		var u:float=[.0,.045,.172,.31,.55,.76,.867,.955,1.][j]
		var y=lerpf(-.164,length_,u)
		var w=width*[.003,.29,taper,.82,.91,.96,1.02,1.,.78][j]
		var thickness=width*[.003,.1,.32,.37,.41,.465,.46,.44,.37][j]
		for side in [1.,-1.]:
			for strip in 7:
				var x:float=[-1.,-.79,-.203,.0,.203,.79,1.][strip]*side
				var z:float=[.0,.42,1.,.819,1.,.42,.0][strip]*side
				v(Vector3(x*w,y,thickness*z),BONE,Vector2(x,u),STEEL,float(i))
		if j>0:join_rows(at-28,14)
	# Inlaid ferrules and a thin cord wrap around the grip.
	var p=Vector3.UP*length_
	sweep([p,p+Vector3.UP*.069,p+Vector3.UP*.153],[.019,.014,.019],cord_color.lightened(.07),cord_color,GRIP,1.,10)
	for s in 3:
		var y=length_+[.036,.121,.145][s]
		var radius:float=[.023,.02,.024][s]
		sweep([Vector3.UP*y,Vector3.UP*(y+.009)],[radius,radius],ORE,QUARTZ,METAL,1.,10)
	# The middle blade has a flanged disc pommel and a low bronze guard
	# with flush lozenges on both faces. Leave the two narrow hilts plain.
	if i in [0,2]:
		var outline=[[-1.,-.44],[-.42,-.37],[.0,-.65],[.42,-.37],[1.,-.44],
			[.87,.04],[.44,.34],[-.44,.34],[-.87,.04]]
		_plaque(p,outline,Vector3(guard,.078,.025),METAL,ORE)
		var jewel=[[.0,-1.],[1.,.0],[.0,1.],[-1.,.0]]
		for z in [-1.,1.]:
			for d in [-1.,.0,1.]:
				if i==0 and d!=.0:continue
				var size=.68 if d!=.0 else 1.
				_plaque(p+Vector3(guard*d*.534,-.01,.025*z),jewel,Vector3(.022*size,.029*size,.004),JEWEL,stone)
	elif i==4:
		for d in [-1.,1.]:
			# A curled quillon and dark bronze collar.
			sweep([p,p+Vector3(.038*d,-.011,.0),p+Vector3(.078*d,-.017,.0),p+Vector3(.085*d,.002,.0),
				p+Vector3(.074*d,.014,.0),p+Vector3(.063*d,.008,.0)],[.025,.016,.012,.008,.008,.002],ORE,BONE,METAL,.81,8)
		bead(p,Vector3(.037,.036,.028),ORE,METAL)
		bead(p+Vector3.BACK*.023,Vector3(.012,.016,.008),stone,JEWEL)
	else:
		for d in [-1.,1.]:
			var edge=Vector3(guard*d,crescent,.0)
			sweep([p,p+Vector3(guard*d*.44,.008,.0),p+edge*.79,p+edge,p+edge+Vector3(-.003*d,signf(crescent)*.018,0)],
				[.026,.017,.011,.016,.003],Color("c08637"),BONE,METAL,.827,8)
			if i==1:
				sweep([p,p+Vector3(.029*d,-.036,.0),p+Vector3(.016*d,-.079,.0)],[.023,.009,.001],ORE,Color("f1bc53"),METAL,.6,6)
		bead(p,Vector3(.032,.038,.026),ORE,METAL)
		if i==1:bead(p+Vector3.BACK*.023,Vector3(.013,.022,.007),stone,JEWEL)
	var knob=Vector3.UP*pommel
	if i==2:
		var path=[]
		var widths=[]
		for row in [[-.022,.017],[-.011,.038],[-.005,.046],[.006,.046],[.01,.039],[.012,.031],[.0125,.003]]:
			path.append(knob+Vector3.UP*row[0])
			widths.append(row[1])
		sweep(path,widths,ORE,QUARTZ,METAL,1.,16)
		for radius in [.012,.023,.032]:
			path=[]
			widths=[]
			for j in 21:
				var a=TAU*j/20.
				path.append(knob+Vector3(radius*sin(a),.012,radius*cos(a)))
				widths.append(.00161)
			sweep(path,widths,BONE,ORE,METAL,1.,5)
	elif i in [1,3]:
		var path=[]
		var widths=[]
		for t in 17:
			var a=TAU*t/16.
			path.append(knob+Vector3(.025*cos(a),.025*sin(a),.0))
			widths.append(.009)
		sweep(path,widths,ORE,BONE,METAL,.8,6)
	else:
		bead(knob,Vector3(.034,.019,.031),ORE,METAL,10)
		if i==4:bead(knob+Vector3.BACK*.022,Vector3(.012,.012,.008),stone,JEWEL,6)
	# Deform the silk about the actual pommel. UV2.y is distance along it.
	for j in 14:
		var u=j/13.
		var r:float=[.004,.005,.005,.013,.015,.007,.01,.014,.015,.016,.016,.011,.007,.001][j]
		for k in 6:
			var a=k*TAU/6.
			var point=knob+Vector3(cos(a)*r,.0,sin(a)*r*.63)
			var shade=ORE if j in [3,5] else [Color("40726a"),VERMILION,VERMILION,Color("b2702c"),VERMILION][i]
			v(point,shade,Vector2(a,u),THREAD,u)
		if j>0:join_rows(at-12,6)


func _plaque(origin:Vector3,outline:Array,span:Vector3,kind:int,colour:Color):
	# A bevelled, two-sided fitting. Triangulate the slightly concave
	# contour explicitly so that the lighter lip is visible at a bank.
	var n=outline.size()
	var line=PackedVector2Array()
	for a in outline:line.append(Vector2(a[0],a[1]))
	var triangles=Geometry2D.triangulate_polygon(line)
	for layer in 4:
		var z:float=[-1.,-.73,.73,1.][layer]
		var f:float=.877 if layer==0 or layer==3 else 1.
		for a in line:
			v(origin+span*Vector3(a.x*f,a.y*f,z),colour,a,kind,1.)
		if layer>0:join_rows(at-2*n,n)
		if layer==0 or layer==3:
			for j in triangles.size():
				var k=j if layer==3 else triangles.size()-1-j
				mesh.add_index(at-n+triangles[k])
