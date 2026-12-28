extends "res://tools/rift/avatars.gd"
## Small pieces of real geometry in front of the scrolling landscape.
## Axes local to the view: X to the right, Y to the sky.
const Leaf=preload("res://rift/stages/leaf.gd")
const SET=["egret","lantern","blossom","shackles","maple"]
const REED=Color("20292b")
const SNOW=Color("faf3df")

func _initialize():
	for j in SET.size():
		if OS.get_cmdline_user_args().has("--branches") and j not in [2,4]:continue
		if OS.get_cmdline_user_args().has("--foliage") and j not in [1,2,3,4]:continue
		at=0
		mesh=SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		match j:
			0:bird()
			1:
				lamp()
				pendant(Vector3(.0,-.47,.0),.796,Color("a41622"),.047)
				cord(Vector3(0,.54,0),Vector3(.0,1.71,.0),.012,WOOD)
			2:spray(false)
			3:links()
			4:spray(true)
		mesh.generate_normals()
		var geo=mesh.commit()
		geo.custom_aabb=AABB(Vector3(-2.5,-2.6,-1.4),Vector3(5.,5.2,2.8))
		if j in [2,4]:geo.custom_aabb=AABB(Vector3(-3.6,-2.5,-1.82),Vector3(6.5,5.,3.64))
		if ResourceSaver.save(geo,"res://rift/stages/"+SET[j]+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(2)
			return
		print(SET[j]," ",at)
	quit()

func strip(count:int):
	for j in count-1:
		var root=at-count*2+j*2
		for z in [0,1,2,2,1,3]:mesh.add_index(root+z)

func bird():
	# A long neck, scarlet crown, pointed beak, legs outstretched. Both wings
	# fold around the shoulder and the outer primaries lag the inner feathers.
	sweep([Vector3(.276,.04,.0),Vector3(.104,.028,.0),Vector3(-.113,-.023,.0),Vector3(-.332,-.023,.0)],[.025,.111,.086,.009],SNOW,Color("adbac2"),0,.91,10)
	sweep([Vector3(.124,.027,.0),Vector3(.294,.067,.0),Vector3(.453,.071,.0),Vector3(.614,.102,.0)],[.062,.042,.031,.027],SNOW,REED)
	bead(Vector3(.618,.112,.0),Vector3(.067,.049,.036),REED)
	bead(Vector3(.621,.149,.0),Vector3(.033,.018,.032),CORD)
	sweep([Vector3(.66,.109,.0),Vector3(.863,.087,.0)],[.022,.002],GOLD,REED)
	for d in [-1.,1.]:
		sweep([Vector3(-.19,-.052,.033*d),Vector3(-.474,-.086,.048*d),Vector3(-.693,-.078+.012*d,.06*d)],[.018,.013,.006],REED,BRONZE)
		var root=Vector3(.082,.061,.035*d)
		for n in 11:
			var u=n/10.
			var lead=Vector3(.069+.21*sin(PI*u)-.128*u,.026+.156*u,.79*d*u)
			var tail=lead+Vector3(-.32-.123*sin(PI*u)+.182*u,.122*sin(PI*u),.031*d)
			v(root+lead,SNOW,Vector2(0,u),9,u)
			v(root+tail,SNOW.lerp(REED,.62*u),Vector2(1,u),9,u)
		strip(11)
		for n in 11:
			var u=n/10.
			var p=root+Vector3(-.109+.12*sin(PI*u),.02+.138*u,d*(.13+.55*u))
			var path=[p,p+Vector3(-.143,.07,.076*d),p+Vector3(-.41+.073*u,.081,.173*d),p+Vector3(-.48+.061*u,.095,.214*d)]
			sweep(path,[.056,.067,.042,.001],Color("a5b0b1"),REED,9,.19,6)

# UV carries one pivot for the whole spray, UV2.y/alpha carry the
# individual leaf stem. The trunk and the forks have no wind weights.
func foliole(p:Vector3,color:Color,rot:Basis,size:float,rim:PackedVector3Array,hinge:Vector2,heel:float):
	var start=at
	var root=p+rot.y*size*heel
	var blade=[Vector3(.0,-.26,.07)]
	blade.append_array(Array(rim))
	for i in blade.size():
		var q:Vector3=blade[i]
		var dye=color.lightened(.087) if i==0 else color.darkened(.076+.11*sin(i*1.83+p.x*14.))
		dye.a=clampf(.5+p.y*.25,.0,1.)
		v(root+rot*q*size,dye,hinge,10,p.x)
	for i in rim.size():
		mesh.add_index(start)
		mesh.add_index(start+1+i)
		mesh.add_index(start+1+(i+1)%rim.size())

func fine_twig(line:Array,ink:Color):
	var hinge=Vector2(line[0].x,line[0].y)
	for i in line.size():
		var d=(line[mini(i+1,line.size()-1)]-line[maxi(0,i-1)]).normalized()
		var across=d.cross(Vector3.BACK).normalized()
		var w=[.0058,.0042,.0026,.001][i]
		for j in 4:
			var a=j*PI*.5
			v(line[i]+(across*cos(a)+Vector3.BACK*sin(a))*w,ink,hinge,14,.0)
		if i>0:join_rows(at-8,4)

func spray(red:bool):
	var rng=RandomNumberGenerator.new()
	rng.seed=9129 if red else 3816
	var bark=Color("211b27") if red else Color("343127")
	var heart=Color("49313c") if red else Color("554334")
	var rim=Leaf.edge(red)
	# A weight-bearing, tapering scaffold. Old wood grows in uneven
	# elbows. The maple is planted on the bank at the ROOT socket.
	var trunk=[
		Vector3(-3.19,-.20,.08),Vector3(-1.51,-.15,.02),
		Vector3(-.90,-.061,.049),Vector3(-.69,.016,.041),
		Vector3(-.29,-.037,.028),Vector3(-.082,.018,.008),
		Vector3(.068,.082,-.02),Vector3(.244,.074,-.066),
		Vector3(.414,.064,-.094),Vector3(.535,.145,-.111),
		Vector3(.721,.211,-.156),Vector3(.928,.205,-.174),
		Vector3(1.022,.169,-.19),Vector3(1.272,.104,-.106),
		Vector3(1.419,.147,-.083),Vector3(1.61,.125,-.105),
		Vector3(1.735,.16,-.167),Vector3(1.909,.251,-.211)]
	var radii=[.19,.145,.114,.116,.109,.108,.095,.083,.081,.087,.068,.058,.057,.049,.043,.033,.018,.004]
	if red:
		trunk[0]=Vector3(.129,-1.736,.06)
		trunk[1]=Vector3(.074,-1.392,.09)
		trunk[2]=Vector3(.162,-1.162,.053)
		trunk[3]=Vector3(.083,-.812,.157)
		trunk[4]=Vector3(-.084,-.611,.071)
		trunk[5]=Vector3(-.114,-.204,.058)
		for i in 6:
			var a=TAU*i/6.
			var dir=Vector3(cos(a),0,sin(a))
			var foot=trunk[0]+dir*.26
			sweep([trunk[1],foot+Vector3.UP*.057,foot+dir*.173],[.087,.076,.01],bark,heart,0,.87,6)
			bead(foot+Vector3.UP*.037,Vector3(.244,.127,.214),Color("394454"),0,6)
	else:
		# This branch is socketed to the laurel. Its heel only needs
		# to reach into the bark, not continue across the entire valley.
		for j in 5:
			var u=j/5.
			trunk[j]=Vector3(-.218+.136*u,-.076+.094*u,.061-.053*u)
			radii[j]=.096+.012*u
	sweep(trunk,radii,bark,heart,0,.87,11,.168)
	# Broken bark ridges follow the grain, with a knuckle at each fork.
	for j in [3,5,7,9,12,14]:
		var r=radii[j]
		var off=Vector3(0,.24,.77)*r
		var k=trunk[j]+off
		bead(k,Vector3(.68,.49,.35)*r,bark,0,7)
		sweep([trunk[j-1]+off,k+Vector3(-.06,.26,.25)*r,trunk[j+1]+off*.69],
				[r*.124,r*.202,.002],heart,Color("554456") if red else heart,0,.76,5)
	if red:
		# Three turns of cord wrap the load-bearing cleft at the lantern.
		for i in [-1,0,1]:
			var loop=[]
			var widths=[]
			for n in 11:
				var a=TAU*n/10.
				loop.append(trunk[15]+Vector3(.012*i-.009*cos(a),.039*cos(a),.037*sin(a)))
				widths.append(.007)
			sweep(loop,widths,Color("9c4732"),Color("d48342"),0,.91,5)
	var forks=[
		[4,.82,.62,.21],[5,.39,-.59,.16],[6,.71,.24,.37],
		[7,.45,-.29,-.28],[8,.61,.54,-.16],[9,.76,.17,.19],
		[10,.36,-.43,.19],[10,.33,.51,-.16],[11,.52,.33,.32],
		[12,.57,-.23,-.21],[13,.42,.63,-.21],[14,.58,.27,.09],
		[15,.46,.064,.17],[16,.31,.38,-.04]]
	if red:
		forks.append_array([
			[3,-.698,.742,.534],[4,-.72,.587,-.114],[4,.36,.41,-.913],
			[5,-.634,.721,.674],[5,-.282,.629,.97],[5,-.59,.63,-.811],
			[6,-.187,.74,-.349],[6,-.41,.34,.615],[7,.49,.56,.759],
			[8,.29,.15,-1.021],[8,.38,-.02,1.1],[9,.163,.417,-.634],
			[10,.67,.19,.697],[11,.26,-.18,.84],[12,.52,.17,-.631],
			[5,-.22,.81,.33],[5,-.76,.36,.234],[3,.32,.41,.719]])
	for j in forks.size():
		var f=forks[j]
		var base:Vector3=trunk[f[0]]
		var ray=Vector3(f[1],f[2],f[3])
		var bend=Vector3(-f[2],f[1],.08)*rng.randf_range(-.34,.27)
		var path=[base,base+ray*.27+bend,base+ray*.58+bend*.59,
			base+ray*.82+bend*.61+Vector3(.0,.037,.02),base+ray]
		var r=minf(.062 if j>=14 else .034,radii[f[0]]*.61)
		sweep(path,[r,.68*r,.49*r,.25*r,.0017],bark,heart,0,.86,7,.08)
		for k in range(2,5):
			var q:Vector3=path[k]
			var yaw=atan2(ray.y,ray.x)
			var turn=yaw+(-1. if (k+j)%2 else 1.)*rng.randf_range(.32,1.29)
			if k==4:turn=yaw+rng.randf_range(-.39,.27)
			var step=Vector3(cos(turn),sin(turn),.29*cos(j*3.17))*rng.randf_range(.042,.091)
			var twig=[q,q+step,q+step*1.82+Vector3(.012,.011,.009),q+step*2.68+Vector3(.022,.016,.015)]
			var hinge=Vector2(q.x,q.y)
			fine_twig(twig,heart)
			var tint=rng.randf()
			for l in range(1,5):
				var a:Vector3=twig[mini(l,3)]
				var ink=Color("741933").lerp(Color("e34e32"),.63*tint+.37*rng.randf()) if red else Color("164639").lerp(Color("90b760"),.57*tint+.43*rng.randf())
				var spin=turn-PI*.5+.82*(1.-2.*(l%2))+rng.randf_range(-.33,.38)
				var tilt=Basis(Vector3.BACK,spin)*Basis(Vector3.UP,rng.randf_range(-1.11,.94))*Basis(Vector3.RIGHT,.41*sin(j+l))
				var length=rng.randf_range(.051,.101) if red else rng.randf_range(.049,.113)
				foliole(a,ink,tilt,length,rim,hinge,.267 if red else .96)
				if not red and l==3 and (j+k)%3==0:
					var blossom=Color("ffa5c4").lerp(SNOW,.561+.337*cos(j*1.57+k))
					for z in 5:
						var axis=Basis(Vector3.BACK,z*1.257)
						foliole(a,blossom,axis,.037,rim,hinge,.89)
					foliole(a,GOLD,Basis.IDENTITY,.013,rim,hinge,.0)

func links():
	# A complete sagging span. Even at full bank, both anchors are outside
	# the viewport. Thread the streamers through three separate iron links.
	for j in 73:
		var x=(j-36)*.18
		var center=Vector3(x,.031*x*x,.03*sin(x*1.4))
		var roll=Basis(Vector3.BACK,atan(.062*x))
		var twist=Basis(Vector3.RIGHT,(-.47 if j%2==0 else .97)+.163*sin(5.1*j))
		var pts=[]
		var widths=[]
		for i in 13:
			var a=TAU*i/12.
			pts.append(center+roll*twist*Vector3(.143*cos(a),.083*sin(a),.0))
			widths.append(.024+.0029*sin(a*4.+j))
		sweep(pts,widths,Color("241d29"),Color("754436"),0,.92,5)
	for j in 3:
		var x=[-2.34,-.36,2.16][j]
		var p=Vector3(x,.031*x*x,.03*sin(x*1.4))
		var knot=p+Vector3(.0,-.14,.0)
		cord(p+Vector3(.0,.091,.0),knot,.024,Color("b73824"))
		bead(knot,Vector3(.071,.066,.068),Color("c68545"),GILT,7)
		bead(knot+Vector3(.0,-.07,.0),Vector3(.045,.035,.045),CORD,0,5)
		for d in [-1.,1.]:
			var pts=[]
			var radii=[]
			var l=(.72+.16*sin(3.7*j))*(.76 if d<0. else 1.1)
			for i in 11:
				var u=i*.1
				pts.append(knot+Vector3(d*(.096*u+.038*sin(PI*u)),.0-l*u,d*.05*sin(u*5.1)))
				radii.append(.021+.041*pow(sin(PI*u),.7) if i<10 else .002)
			sweep(pts,radii,Color("bc3023"),Color("761528"),11+j,.098,5)
