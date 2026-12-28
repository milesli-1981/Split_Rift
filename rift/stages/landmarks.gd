extends RefCounted
## World-space markers, in metres. Both bases are part of the same rigid
## structure. Their cap, shaft and feet are projected at different depths.
const STONE=Color("554045")
const DARK=Color("302530")
const JADE=Color("424867")
const PALE=Color("887372")
const GILT=Color("c89153")
const EAVE=Color("24293f")
const RIDGE=Color("697189")
const COPPER=Color("814831")
const ASH=Color("796162")
const GOLD=Color("fdd49a")
const MOON=Color("ffb36e")
const POST_SPAN=2.66
const BRIDGE_SPAN=1.45
const RING_HEIGHT=.80

static var cache={}
var st:SurfaceTool
var base=Vector3.ZERO

static func make(stage:int)->Mesh:
	if not cache.has(stage):
		var maker=new()
		cache[stage]=maker._build(stage)
	return cache[stage]

func _build(stage:int)->Mesh:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.,1.]:
		if stage==3:
			base=Vector3(side*POST_SPAN,-RING_HEIGHT,.03*sin(side*POST_SPAN*1.4))
			_anchor(side)
		else:
			base=Vector3(side*BRIDGE_SPAN,0.,0.)
			_light()
	var obj=st.commit()
	# The component's vertices move in the perspective shader.
	obj.custom_aabb=AABB(Vector3(-5.,-2.,-2.),Vector3(10.,6.,4.))
	return obj

func _tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,kind:int):
	var n=(b-a).cross(c-a).normalized()
	st.set_normal(n)
	st.set_color(tint)
	st.set_uv2(Vector2(kind,.0))
	st.add_vertex(base+a)
	st.add_vertex(base+b)
	st.add_vertex(base+c)

func _face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,kind=0):
	_tri(a,b,c,tint,kind)
	_tri(a,c,d,tint,kind)

func _beam(a:Vector3,b:Vector3,w:float,tint:Color,kind=0):
	var along=a.direction_to(b)
	var u=along.cross(Vector3.FORWARD if absf(along.z)<.95 else Vector3.RIGHT).normalized()*(w*.5)
	var v=along.cross(u)
	var rim=[u+v,v-u,-u-v,u-v]
	for i in 4:
		var p:Vector3=rim[i]
		var q:Vector3=rim[(i+1)%4]
		_face(a+p,b+p,b+q,a+q,tint,kind)
	_face(b+rim[0],b+rim[1],b+rim[2],b+rim[3],tint,kind)

func _ring(y:float,r:float,dy:float,top:float,ink:Color,sides=8,k=0):
	var lift=Vector3.UP*y
	var end=Vector3.UP*(y+dy)
	for i in sides:
		var a=(i+.5)*TAU/sides
		var b=a+TAU/sides
		var u=Vector3(cos(a),0,sin(a))
		var v=Vector3(cos(b),0,sin(b))
		_face(lift+u*r,end+u*top,end+v*top,lift+v*r,ink,k)

func _anchor(side:float):
	# Stone chain piers. Recessed panels, an iron hoop and a gilt lotus finial.
	_ring(-.014,.395,.058,.395,DARK)
	_ring(.044,.395,.064,.328,ASH)
	_ring(.108,.312,.047,.31,STONE)
	_ring(.155,.314,.046,.247,PALE)
	_ring(.201,.242,.061,.241,DARK)
	_ring(.262,.245,.027,.234,GILT)
	_ring(.289,.212,.582,.194,STONE)
	for i in 8:
		var a=i*PI*.25
		var n=Vector3(cos(a),0,sin(a))
		var u=Vector3(-n.z,0,n.x)
		var low=.196*n+Vector3.UP*.334
		var high=.181*n+Vector3.UP*.816
		_face(low-u*.049,high-u*.045,high+u*.045,low+u*.049,DARK)
		if i%2==0:
			var v=(low+high)*.5+n*.004
			var tip=v+Vector3.UP*.159
			var foot=v-Vector3.UP*.16
			var edge=u*.034
			_face(foot,v-edge,tip,v+edge,COPPER,21)
			_beam(v+Vector3.UP*.076+n*.006,v-Vector3.UP*.076+n*.006,.009,GOLD,20)
	_ring(.852,.212,.052,.239,ASH)
	_ring(.904,.251,.045,.251,DARK)
	_ring(.949,.249,.014,.25,GILT)
	_ring(.963,.251,.13,.25,DARK)
	_ring(1.093,.254,.021,.243,GILT)
	_ring(1.114,.242,.046,.212,STONE)
	_ring(1.16,.215,.066,.316,DARK)
	_ring(1.226,.32,.043,.319,PALE)
	_ring(1.269,.315,.072,.196,STONE)
	_ring(1.341,.194,.048,.164,DARK)
	_ring(1.389,.158,.029,.146,GILT)
	_ring(1.418,.102,.072,.141,COPPER)
	_ring(1.49,.14,.117,.052,ASH)
	_ring(1.607,.058,.127,.002,GILT)
	for i in 8:
		var a=i*PI*.25
		var n=Vector3(cos(a),0,sin(a))
		var u=Vector3(-n.z,0,n.x)
		var bud=n*.168+Vector3.UP*1.501
		_face(n*.075+Vector3.UP*1.412,bud-u*.055,n*.192+Vector3.UP*1.584,bud+u*.055,GILT)
		_beam(n*.19+Vector3.UP*1.297,n*.154+Vector3.UP*1.35,.019,COPPER)
	# Small slabs give the foot a jagged outer edge against the lava.
	for i in 4:
		var d=Vector3((.26+.126*i)*side,.0,.18*sin(3.7*i))
		var size=.27-.034*i
		_beam(d-Vector3.UP*.026,d+Vector3.UP*(.105+.063*cos(i*7.72)),size,STONE if i%2 else DARK)

func _light():
	# Four-sided bridge lamps with an upturned tiled roof. Glowing paper sits
	# behind the dark lattice and never projects over the combat silhouettes.
	_ring(-.012,.18,.055,.173,EAVE,4)
	_ring(.043,.173,.063,.116,RIDGE,4)
	_ring(.106,.113,.051,.107,JADE,4)
	_ring(.157,.081,.323,.071,JADE,4)
	_ring(.48,.082,.048,.147,RIDGE,4)
	_ring(.528,.155,.058,.155,EAVE,4)
	_ring(.586,.142,.016,.142,GILT,4)
	_ring(.602,.129,.259,.129,MOON,4,20)
	for k in 4:
		var u=Vector3.RIGHT.rotated(Vector3.UP,k*PI*.5)
		var d=Vector3.BACK.rotated(Vector3.UP,k*PI*.5)
		for i in [-1.,.0,1.]:
			var a=d*.095+u*(.095*i)+Vector3.UP*.593
			_beam(a,a+Vector3.UP*.284,.018 if i else .009,COPPER)
		for y in [.653,.828]:
			var part=d*.097+Vector3.UP*y
			_beam(part-u*.092,part+u*.092,.01,COPPER)
		var last=Vector3.ZERO
		var last_waist=Vector3.ZERO
		var apex=Vector3.UP*1.017
		for j in 9:
			var x=(j-4.)*.25
			var eave=(d+u*x)*.183+Vector3.UP*(.866+.064*x*x)
			var waist=(d+u*x)*.081+Vector3.UP*(.922+.025*x*x)
			if j:
				_face(eave,last,last_waist,waist,EAVE)
				_tri(waist,last_waist,apex,JADE,0)
				_beam(eave,last,.014,RIDGE)
			_beam(eave,waist,.009,RIDGE if j%2==0 else JADE)
			if j==0:
				_beam(waist,apex,.016,RIDGE)
				_beam(eave,eave+(d-u)*.027+Vector3.UP*.054,.015,GILT)
			last=eave
			last_waist=waist
	_ring(.85,.148,.025,.164,GILT,4)
	_ring(.875,.163,.031,.125,EAVE,4)
	_ring(1.001,.049,.068,.037,COPPER)
	_ring(1.069,.043,.099,.001,GILT)
