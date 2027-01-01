extends "res://tools/rift/sword_peak.gd"
## Bake the hanging mountain first, then the four remaining clay models
## and the fox. The sixth manifestation uses the rider’s bronze dial.
const JADE=Color("6db3a3")
const FLAME=Color("fca147")
const BRONZE=Color("644a3e")
const WOOD=Color("311625")
const LEAF=Color("e0b16b")
const CORD=Color("c61925")
const DARK=Color("131121")
const LIGHT=Color("fae1a1")
const GILT=1
const SILK=2
const GHOST=3
const FUR=4
const INK=5
const CYAN=6
const FIRE=7
const MARKS=["mourning_light","storm_tally","moon_fox","old_bell","familiar"]
func _initialize():
	var only_lamp=OS.get_cmdline_user_args().has("--mourning-only")
	if not only_lamp and not bake_peak():
		quit(2)
		return
	for i in MARKS.size():
		if only_lamp and MARKS[i]!="mourning_light":continue
		at=0
		mesh=SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		match MARKS[i]:
			"mourning_light":lamp()
			"storm_tally":seal_stone()
			"moon_fox":fox_lord()
			"old_bell":peal()
			"familiar":familiar()
		mesh.generate_normals()
		var shape=mesh.commit()
		shape.custom_aabb=AABB(Vector3(-1.6,-1.57,-1.32),Vector3(3.2,3.18,2.7))
		if ResourceSaver.save(shape,"res://rift/models/"+MARKS[i]+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(2)
			return
		print(MARKS[i]," ",at," vertices")
	quit()

func ring(y:float,r:float,w:float,color:Color,kind=GILT,offset=Vector3.ZERO):
	var pts=[]
	var radii=[]
	for i in 37:
		var a=TAU*i/36.
		pts.append(offset+Vector3(sin(a)*r,y,cos(a)*r))
		radii.append(w)
	sweep(pts,radii,color,color,kind,1.,6)

func solid(y:float,radius:float,h:float,c:Color,kind=GILT,n=24,pos=Vector3.ZERO):
	sweep([pos+Vector3.UP*(y-h*.6),pos+Vector3.UP*(y-h*.5),pos+Vector3.UP*(y+h*.5),pos+Vector3.UP*(y+h*.6)],[radius*.034,radius,radius,radius],c.darkened(.33),c,kind,1.,n)
	# Axial disks have a filled lid.
	sweep([pos+Vector3.UP*(y+h*.6),pos+Vector3.UP*(y+h*.603)],[radius,.001],c,c,kind,1.,n)

func pendant(p:Vector3,len_:float,col:Color,w=.029):
	cord(p,p-Vector3.UP*.081,w*.41,WOOD)
	bead(p-Vector3.UP*.081,Vector3.ONE*w*1.37,LEAF,GILT)
	sweep([p-Vector3.UP*.102,p-Vector3.UP*.15,p-Vector3.UP*(len_*.82),p-Vector3.UP*len_],[w*.3,w*.92,w*1.42,.002],col,col.darkened(.31),SILK,.62,8,.07)
	for d in [-1.,1.]:
		sweep([p-Vector3.UP*.12,p+Vector3(.017*d,-len_*.63,.01),p+Vector3(.026*d,-len_*1.09,.01)],[.006,.009,.002],col,FLAME,SILK)

func scroll(p:Vector3,d:float,scale_:float,c:Color,kind=GILT):
	var ps=[]
	var rs=[]
	for i in 18:
		var u=i/17.
		var a=(u*1.39-.215)*TAU
		var r=scale_*(1.-.88*u)
		ps.append(p+Vector3(d*r*cos(a),r*sin(a),.0))
		rs.append(.006+scale_*.162*(1.-u))
	sweep(ps,rs,c,c.lightened(.11),kind,.77,6)

func slab(p:Vector3,extent:Vector3,c:Color,m=0,tilt=.0):
	var rot=Basis(Vector3.BACK,tilt)
	var corner=[Vector2(-.84,-1.),Vector2(.84,-1.),Vector2(1.,-.84),Vector2(1.,.84),Vector2(.84,1.),Vector2(-.84,1.),Vector2(-1.,.84),Vector2(-1.,-.84)]
	for row in 5:
		for s in corner:
			var r=[.0,1.,1.,.89,.0][row]
			var z=[-1.,-1.,.79,1.,1.][row]
			var q=Vector3(r*s.x,r*s.y,z)
			v(p+rot*(q*extent),c.darkened([.55,.44,.16,.0,.0][row]),Vector2(.5+.5*q.x,.5-.5*q.y),m,.0)
		if row>0:join_rows(at-16,8)

# 冥灯. A clear central paper panel between the ribs lets a single
# shadow move across the gauze. Each surface follows a different knot.
const INLAY=Color("cb9657")
const EBONY=Color("311c20")
const VELLUM=Color("e2d3ae")

func _shade_profile(a:float,u:float,extra:=.0)->Vector3:
	var belly=pow(maxf(.0,sin(u*PI)),.76)
	var r=(.379+.157*belly+.026*(1.-u))*(.987-.013*cos(8.*a))+extra
	return Vector3(r*sin(a),.936*(u-.5),r*cos(a)*.883)

func _cornice(d:float):
	var r=.454 if d>0. else .412
	var tier=[[.438,.0],[.441,.91],[.447,1.],[.49,1.024],[.51,.94],[.528,.77],[.55,.633],[.589,.293],[.607,.0]]
	for j in tier.size():
		for i in 64:
			var a=(i/64.+.0625)*TAU
			var corner=pow(.5+.5*cos(8.*(a-.393)),3.)
			var radius=r*tier[j][1]*(.983+.026*corner)
			var lift:float=corner*pow(tier[j][1],5.)*(.083 if d>0 else .018)
			var p=Vector3(radius*sin(a),(tier[j][0]+lift)*d,radius*cos(a))
			var gilded=j==2 or j==4
			v(p,INLAY if gilded else EBONY,Vector2(a,tier[j][0]),0.,.0)
		if j>0:join_rows(at-128,64)
	for i in 8:
		var a=TAU*(i+.5)/8.
		var spoke=Vector3(sin(a),.0,cos(a))
		var peak=spoke*r*1.06+Vector3.UP*(.594 if d>0. else -.504)
		var bend=spoke*r*.79+Vector3.UP*.54*d
		sweep([Vector3.UP*d*.602,bend,peak,peak+spoke*.045+Vector3.UP*.046*d],
			[.009,.017,.018,.003],EBONY,INLAY,GILT,1.,6)
		if d>0.:
			bead(peak,Vector3.ONE*.022,INLAY,GILT)
	solid(.59*d,.148,.059,EBONY,0)
	ring(.616*d,.132,.011,INLAY)
	solid(.621*d,.078,.042,BRONZE)

func _paper_tail(root:Vector3,d:float,long:float,w:float,kind:int,phase:float):
	# The two strips are folded along their length. Attachment and lower
	# corners stay in the same mesh as the brass, even on a replay seek.
	for j in 23:
		var u=j/22.
		var center=root+Vector3(d*(.112*u+.046*sin(5.*u+phase)*u),-long*u,.057*u*cos(5.*u+phase))
		var twist=phase*.28+.86*sin(4.*u+phase)*u
		for i in 5:
			var x=(i-2)*.5
			var h=w*(.53+.47*smoothstep(.0,.09,u))
			var p=center+Vector3(x*cos(twist)*h,.014*u*sin(4.*x+phase)+.062*(1.-absf(x))*smoothstep(.886,1.,u),
				x*sin(twist)*h+.011*(1.-absf(x)))
			v(p,VELLUM,Vector2(x,u),kind,u)
		if j==0:continue
		for i in 4:
			var start=at-10+i
			for k in [0,1,5,1,6,5]:mesh.add_index(start+k)

func lamp():
	for j in 25:
		for i in 64:
			var u=j/24.
			var p=_shade_profile(TAU*i/64.,u)
			v(p,VELLUM,Vector2(p.x,p.y),GHOST,u)
		if j>0:join_rows(at-128,64)
	for i in 8:
		var a=TAU*i/8.
		if i==0:continue
		var pts=[]
		var widths=[]
		for j in 19:
			var u=j/18.
			pts.append(_shade_profile(a,u,.008))
			widths.append(.012+.007*pow(absf(2.*u-1.),3.))
		sweep(pts,widths,EBONY,EBONY,0,1.,6)
		for u in [.096,.913]:
			bead(_shade_profile(a,u,.017),Vector3.ONE*.024,INLAY,GILT)
	for d in [-1.,1.]:
		_cornice(d)
		var p=Vector3(.662*d,.481,.046)
		# A lacquered yoke, with red silk knotted through each horn.
		var arm=[Vector3(.338*d,.541,.0),Vector3(.485*d,.472,.002),Vector3(.562*d,.437,.011),p,p+Vector3(.075*d,.083,.0)]
		sweep(arm,[.031,.037,.044,.037,.006],EBONY,BRONZE,0,1.,8)
		arm=arm.slice(1)
		for i in arm.size():arm[i]+=Vector3(.0,.016,.025)
		sweep(arm,[.006,.009,.009,.005],INLAY,INLAY,GILT,1.,5)
		var knot=p+Vector3(.0,-.165,.0)
		cord(p,knot,.012,RED,2)
		bead(knot,Vector3(.04,.049,.04),CORD,2)
		bead(knot-Vector3.UP*.058,Vector3(.033,.028,.033),INLAY,GILT)
		_paper_tail(knot-Vector3.UP*.079,d,1.15 if d<0. else .974,.078,4,.69+d*.51)
		_paper_tail(knot-Vector3(.0,.063,.076),-d,.818 if d<0. else 1.117,.034,5,2.5+d*.61)
		var tie=Vector3(.256*d,.534,-.014)
		cord(tie,Vector3(.0,.866,.0),.012,RED,2)
	var top=Vector3(.0,.877,.0)
	bead(top,Vector3(.044,.061,.044),BRONZE,GILT)
	# The red loops have a visible end, clear of the health bar.
	for d in [-1.,1.]:
		sweep([top,top+Vector3(.074*d,.032,.0),top+Vector3(.058*d,.074,.0),top],
			[.012,.014,.013,.008],RED,CORD,2,1.,6)
	# Loop with a weighted bead and a split knot below the lantern.
	cord(-Vector3.UP*.638,-Vector3.UP*.746,.014,CORD,2)
	bead(-Vector3.UP*.707,Vector3(.047,.066,.047),INLAY,GILT)
	for i in 7:
		var d=(i-3)/3.
		sweep([Vector3(.0,-.749,.0),Vector3(.019*d,-.78,.0),Vector3(.029*d,-.902,.008*cos(4.*d)),
			Vector3(.052*d,-1.07+.09*d*d+.034*cos(i*3.47),.012*d)],[.008,.011,.009,.002],
			CORD,RED,6,1.,5)

func seal_stone():
	# Jade frame with a vermilion inscription. Four streamers flank the seal.
	slab(Vector3.ZERO,Vector3(.392,.479,.194),Color("214854"))
	slab(Vector3(.0,.0,.206),Vector3(.359,.453,.041),LEAF,GILT)
	slab(Vector3(.0,.0,.261),Vector3(.308,.406,.019),Color("51121b"))
	slab(Vector3(.0,.0,.289),Vector3(.254,.359,.017),LIGHT,INK)
	for d in [-1.,1.]:
		scroll(Vector3(d*.244,.444,.03),d,.144,LEAF)
		scroll(Vector3(d*.397,.06,.06),d,.144,JADE,CYAN)
		sweep([Vector3(.262*d,.376,.031),Vector3(.476*d,.39,.056),Vector3(.57*d,.273,.071),Vector3(.516*d,.147,.0)],[.037,.048,.027,.007],LEAF,GOLD,GILT)
		pendant(Vector3(.456*d,.044,.058),.59,CORD)
		pendant(Vector3(.248*d,-.469,.0),.273,JADE)
	bead(Vector3(.0,.458,.06),Vector3(.14,.147,.13),JADE,CYAN)
	ring(.47,.151,.013,LEAF)

func peal():
	var ys=[.541,.495,.402,.373,.261,-.247,-.314,-.444,-.473,-.47,-.40]
	var rs=[.034,.263,.342,.399,.415,.456,.496,.558,.563,.49,.44]
	sweep(ys.map(func(y):return Vector3.UP*y),rs,Color("697460"),Color("52352b"),GILT,1.,40,.026)
	for j in [2,4,5,6,8]:ring(ys[j],rs[j],.017 if j not in [4,8] else .027,LEAF)
	for j in 22:
		var a=TAU*j/22
		for k in 3:
			var r=.45-k*.014
			var q=Vector3(r*sin(a),-.161+.168*k,r*cos(a))
			bead(q,Vector3(.037,.034,.037),LEAF,GILT)
	for d in [-1.,1.]:
		scroll(Vector3(.131*d,.493,.0),d,.142,LEAF)
		scroll(Vector3(.369*d,-.079,.354),d,.111,JADE,CYAN)
	bead(Vector3(0,-.499,.0),Vector3(.132,.135,.132),GOLD,GILT)
	slab(Vector3(.0,.0,.443),Vector3(.145,.287,.032),BRONZE,GILT)
	slab(Vector3(.0,.0,.48),Vector3(.099,.251,.014),Color("4c4346"),INK)

func fox_lord():
	for i in 9:
		var k=(i-4.)/4.
		var ps=[]
		var rs=[]
		for j in 17:
			var a=j/16.
			var y=.11+.68*a-.561*abs(k)*a
			var x=.82*k*a+.099*sin(5.*a+k*3.)*a
			ps.append(Vector3(x,y-.241+.114*sin(a*5.46+k*1.64),-.206+.19*a))
			rs.append(.004+.142*pow(sin(a*PI),.67))
		sweep(ps,rs,Color("307765"),Color("f1dfad"),FUR,.87,9,.053)
		sweep(ps.slice(11),rs.slice(11).map(func(r):return r*1.066),Color("d26230"),BONE,FUR,.84,9,.038,.88)
	bead(Vector3(.0,-.204,.0),Vector3(.342,.32,.264),Color("af431a"))
	for d in [-1.,1.]:
		var ear=[Vector3(.199*d,.11,.127),Vector3(.303*d,.29,.042),Vector3(.441*d,.549,-.05)]
		sweep(ear,[.158,.121,.004],Color("e96921"),BONE,FUR)
		sweep(ear.map(func(q):return q+Vector3.BACK*.068),[.113,.071,.0],Color("732235"),Color("b62c10"),FUR)
		sweep([Vector3(.217*d,.111,.203),Vector3(.37*d,.018,.133),Vector3(.473*d,.03,.104)],[.123,.088,.004],Color("fb9342"),BONE,FUR)
		sweep([Vector3(.117*d,-.281,.111),Vector3(.193*d,-.343,.224),Vector3(.183*d,-.501,.106)],[.131,.105,.021],Color("ff8a3a"),BONE,FUR)
		pendant(Vector3(.196*d,-.256,.27),.334,CORD)
	bead(Vector3(0,.039,.197),Vector3(.356,.293,.247),BONE,8,20)
	bead(Vector3(0,-.134,.389),Vector3(.137,.084,.101),BONE)
	bead(Vector3(0,-.100,.468),Vector3(.059,.036,.027),DARK)
	bead(Vector3(0,-.323,.292),Vector3(.103,.099,.081),JADE,CYAN)

func familiar():
	# Head along +Y, paws below the torso. Phase-shift the bone-free paws
	# and three plumes independently in the shared materials.
	var body=Color("fbddad")
	var glint=Color("79c09a")
	var foot=Color("9f401c")
	sweep([Vector3(0,.26,.0),Vector3(0,.14,.0),Vector3(0,.022,.0),Vector3(0,-.075,-.022),Vector3(0,-.242,.0),Vector3(0,-.297,.0)],[.02,.148,.162,.126,.133,.041],BONE,body,0,.86,14)
	for d in [-1.,1.]:
		sweep([Vector3(.102*d,.031,-.039),Vector3(.162*d,.184,-.11),Vector3(.149*d,.31,-.069),Vector3(.131*d,.372,-.069)],[.056,.048,.042,.002],body,foot,9,.86,8)
		sweep([Vector3(.07*d,-.174,-.06),Vector3(.108*d,-.302,-.083),Vector3(.093*d,-.427,-.043)],[.074,.051,.005],body,foot,9)
		sweep([Vector3(.079*d,.18,.098),Vector3(.166*d,.192,.12),Vector3(.197*d,.086,.269)],[.096,.065,.002],Color("ba5426"),BONE)
		sweep([Vector3(.079*d,.174,.029),Vector3(.172*d,.129,.07),Vector3(.244*d,.138,.093)],[.117,.078,.002],body,BONE)
	for j in [-1.,0.,1.]:
		var path=[]
		var rs=[]
		for k in 13:
			var u=k/12.
			path.append(Vector3(.236*j*u+.033*sin(u*5.91),-.187-u*(.563-.139*absf(j)),.221*sin(2.41*u)+.035*j))
			rs.append(.018*(1.-u)+sin(PI*u)*.085)
		sweep(path,rs,Color("b63e22"),glint,FUR,.76,9)
		sweep(path.slice(7),rs.slice(7).map(func(r):return r*1.045),Color("dc8426"),BONE,FUR,.76,9)
	bead(Vector3(0,.231,.045),Vector3(.183,.158,.129),BONE)
	bead(Vector3(0,.354,.047),Vector3(.089,.091,.065),BONE)
	bead(Vector3(0,.437,.044),Vector3(.032,.024,.024),DARK)
	for d in [-1.,1.]:
		cord(Vector3(.101*d,.301,.144),Vector3(.057*d,.319,.14),.013,WOOD)
		cord(Vector3(.135*d,.261,.127),Vector3(.103*d,.288,.139),.011,CORD)
	ring(.104,.171,.014,CORD,0)
	bead(Vector3(0,.083,.163),Vector3(.041,.036,.04),GOLD,GILT)
