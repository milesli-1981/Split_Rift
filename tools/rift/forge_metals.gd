extends SceneTree
## Bake the bronze tools. Run once from the project root with Godot 4.5
## --headless --script res://tools/rift/forge_metals.gd
## One surface per moving rigid part. No runtime CSG or imported textures.
const NIGHT="10192a"
const BLUE="21547a"
const JADE="318f9f"
const COPPER="9a4822"
const GOLD="e29940"
const RIM="ffda88"
const SILVER="b3e4f0"
const COAL="2c1d24"
const RED="c33120"
const HOT="ff7524"
const GEM="4ee5ff"
const METAL=1
const ENAMEL=0
const FIRE=2
const STONE=3
const WRAP=4
const DRAGONS=5
const CLOUDS=6
const MEANDER=7
const X=Basis(Vector3.BACK,-PI*.5)
const Z=Basis(Vector3.RIGHT,PI*.5)
var pos=PackedVector3Array()
var norm=PackedVector3Array()
var colors=PackedColorArray()
var codes=PackedVector2Array()
var idx=PackedInt32Array()

func _initialize():
	_hammer()
	_save("hammer")
	_chisel()
	_save("chisel")
	_anvil()
	_save("anvil")
	_ring()
	_save("ring")
	_belly()
	_save("ding")
	_lid()
	_save("lid")
	quit()

func _save(label:String):
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=pos
	data[Mesh.ARRAY_NORMAL]=norm
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_TEX_UV]=codes
	data[Mesh.ARRAY_INDEX]=idx
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	assert(ResourceSaver.save(mesh,"res://rift/models/forge_"+label+".res",ResourceSaver.FLAG_COMPRESS)==OK)
	print(label,"  ",idx.size()/3," faces  ",mesh.get_aabb())
	pos.clear()
	norm.clear()
	colors.clear()
	codes.clear()
	idx.clear()

func _push(pt:Vector3,n:Vector3,dye:Color,k:int):
	pos.append(pt)
	norm.append(n.normalized())
	colors.append(dye)
	codes.append(Vector2(k,pt.y))

func _quad(a:int,b:int,c:int,d:int):
	idx.append_array(PackedInt32Array([a,c,b,a,d,c]))

# Each profile row gives height and radius, then the material for that band.
# A split normal at each chamfer catches the light when the mallet turns.
func _lathe(rows:Array,sides=24,at=Vector3.ZERO,axis=Basis.IDENTITY,scale_=Vector3.ONE,offset=.0):
	for j in range(1,rows.size()):
		var last=rows[j-1]
		var row=rows[j]
		var slope=Vector2(row[0]-last[0],last[1]-row[1]).normalized()
		var dye=Color(row[2]).srgb_to_linear()
		var code=row[3] if row.size()>3 else METAL
		var base=pos.size()
		for i in sides:
			var a=i*TAU/sides+offset
			var out=Vector3(sin(a),.0,cos(a))
			var n=axis*((out*slope.x+Vector3.UP*slope.y)/scale_)
			for p in [last,row]:
				_push(at+axis*((p[1]*out+p[0]*Vector3.UP)*scale_),n,dye,code)
		for i in sides:
			var u=base+2*i
			var v=base+2*((i+1)%sides)
			_quad(u,v,v+1,u+1)

func _orb(at:Vector3,size:Vector3,c:String,mode=METAL,axis=Basis.IDENTITY,steps=10):
	var rows=[]
	for i in 7:
		var a=PI*(i/6.-.5)
		rows.append([sin(a),cos(a),c,mode])
	_lathe(rows,steps,at,axis,size)

func _pipe(path:Array,w:float,c:String,mode=METAL,lobes=6,taper=[]):
	var dye=Color(c).srgb_to_linear()
	var up=Vector3.BACK
	var base=pos.size()
	for j in path.size():
		var tangent=(path[mini(j+1,path.size()-1)]-path[maxi(j-1,0)]).normalized()
		if absf(tangent.dot(up))>.986:up=Vector3.UP
		var right=tangent.cross(up).normalized()
		up=right.cross(tangent).normalized()
		var radius=w*(taper[j] if taper.size()>j else 1.)
		for i in lobes:
			var a=TAU*i/lobes
			var n=cos(a)*up+sin(a)*right
			_push(path[j]+n*radius,n,dye,mode)
		if j==0:continue
		for i in lobes:
			var u=base+lobes*j+i
			var v=base+lobes*j+(i+1)%lobes
			_quad(u-lobes,v-lobes,v,u)

func _circle(at:Vector3,r:float,w:float,c:String,mode=METAL,scale_=Vector2.ONE,n=22,start=.0,span=TAU):
	var path=[]
	for i in n+1:
		var a=start+span*i/n
		path.append(at+Vector3(cos(a)*scale_.x,sin(a)*scale_.y,.0)*r)
	_pipe(path,w,c,mode,7)

func _strip(at:Vector3,size:Vector3,c:String,k=METAL):
	_lathe([[-1.,0.],[-1.,.94,c,k],[-.82,1.,c,k],[.82,1.,c,k],[1.,.94,c,k],[1.,0.,c,k]],4,at,Basis.IDENTITY,size*Vector3(1.414,1.,1.414),PI*.25)

func _hammer():
	# Octagonal, counterweighted striking faces. Local origin is the head.
	for d in [-1.,1.]:
		var axis=Basis(Vector3.BACK,-d*PI*.5)
		_lathe([[-.002,.215],[.146,.224,BLUE,MEANDER],[.16,.229,RIM],[.18,.229,GOLD],
			[.187,.212,COPPER],[.249,.213,NIGHT,ENAMEL],[.257,.228,RIM],
			[.283,.229,GOLD],[.299,.253,COPPER],[.325,.267,RIM],[.409,.267,BLUE,MEANDER],
			[.43,.276,GOLD],[.46,.277,RIM],[.484,.244,GOLD],[.484,.21,COAL,WRAP],
			[.493,.195,SILVER],[.493,.0,BLUE,ENAMEL]],8,Vector3.ZERO,axis,Vector3.ONE,PI/8.)
		for i in 8:
			var a=TAU*i/8.
			var p=Vector3(d*.366,sin(a)*.248,cos(a)*.248)
			_orb(p,Vector3(.031,.026,.026),GOLD,METAL,Basis.IDENTITY,5)
	for d in [-1.,1.]:
		var crest=Vector3(0,0,d*.214)
		_circle(crest,.13,.022,RIM,METAL,Vector2.ONE,8,PI/8.)
		_orb(crest,Vector3(.113,.111,.047),NIGHT,ENAMEL)
		_orb(crest+Vector3(0,0,d*.039),Vector3(.058,.087,.034),GEM,STONE,Basis.IDENTITY,4)
	_lathe([[-1.087,.0],[-1.06,.061,GOLD],[-1.03,.08,RIM],[-.984,.077,BLUE,ENAMEL],
		[-.965,.083,GOLD],[-.922,.055,COPPER],[-.421,.053,COAL,WRAP],[-.409,.069,GOLD],
		[-.366,.078,RIM],[-.302,.098,BLUE,ENAMEL],[-.28,.106,GOLD],[-.24,.097,RIM],
		[-.157,.077,COPPER],[.204,.081,BLUE,ENAMEL],[.237,.084,GOLD],[.26,.06,RIM],[.271,.0,GEM,STONE]],10)
	for i in 6:
		var y=-.91+.076*i
		_lathe([[-.014,.056],[.014,.056,RED,WRAP]],10,Vector3(0.,y,.0),Basis(Vector3.BACK,.19))

func _chisel():
	_lathe([[-.367,.0],[-.35,.061,RIM],[-.29,.065,GOLD],[-.254,.043,RED,WRAP],
		[-.08,.046,NIGHT,ENAMEL],[-.061,.084,GOLD],[-.023,.088,RIM],[.018,.06,COPPER],
		[.05,.121,GOLD],[.084,.12,GEM,STONE],[.106,.093,RIM],[.294,.067,BLUE,ENAMEL],
		[.308,.084,GOLD],[.438,.018,SILVER],[.454,.0,RIM]],5)
	_pipe([Vector3(0.,.11,.081),Vector3(0.,.3,.076),Vector3(0.,.423,.023)],.015,GEM,STONE,4)

func _anvil():
	_strip(Vector3(.0,-.32,.0),Vector3(.53,.061,.256),GOLD)
	_strip(Vector3(.0,-.267,.0),Vector3(.479,.06,.237),NIGHT,ENAMEL)
	_strip(Vector3(.0,-.201,.0),Vector3(.422,.031,.185),COPPER)
	_strip(Vector3(.0,-.135,.0),Vector3(.317,.086,.16),BLUE,ENAMEL)
	_strip(Vector3(.0,-.065,.0),Vector3(.43,.023,.198),RIM)
	_strip(Vector3(0.,.0,.0),Vector3(.601,.081,.241),BLUE,ENAMEL)
	_strip(Vector3(0.,.078,.0),Vector3(.617,.024,.255),SILVER)
	for d in [-1.,1.]:
		_strip(Vector3(d*.444,.0,.0),Vector3(.028,.072,.25),GOLD)
		_orb(Vector3(d*.21,-.003,.24),Vector3(.078,.043,.026),HOT,FIRE)
	_orb(Vector3(0.,-.09,.237),Vector3(.084,.104,.045),GOLD,METAL,Basis.IDENTITY,4)
	_orb(Vector3(0.,-.078,.269),Vector3(.04,.057,.029),HOT,FIRE,Basis.IDENTITY,4)

func _ring():
	_circle(Vector3.ZERO,.39,.069,GOLD,METAL,Vector2.ONE,40)
	_circle(Vector3(0.,.0,.037),.392,.038,COPPER,METAL,Vector2.ONE,40)
	_circle(Vector3(0.,.0,.072),.396,.016,HOT,FIRE,Vector2.ONE,40)
	_circle(Vector3(0.,.0,.029),.438,.012,RIM,METAL,Vector2.ONE,40)
	for j in 3:
		var a=j*TAU/3.
		var rot=Basis(Vector3.BACK,a)
		var at=rot*Vector3(.0,.39,.0)
		_orb(at,Vector3(.113,.088,.083),GOLD,METAL,rot)
		_orb(at+Vector3(0,0,.069),Vector3(.071,.061,.041),RED,WRAP,rot)
		_orb(at+Vector3(0,0,.107),Vector3(.04,.036,.018),HOT,FIRE,rot)
		for d in [-1.,1.]:
			var pts=[]
			for p in [Vector2(.062,.42),Vector2(.12,.461),Vector2(.182,.444),Vector2(.215,.414),Vector2(.27,.401)]:
				pts.append(rot*Vector3(d*p.x,p.y,.016))
			_pipe(pts,.026,RIM,METAL,6,[1.,1.,.74,.59,.04])

func _belly():
	# Blue-black bronze, fluted shoulders, a sunken pool of copper fire.
	_lathe([[-.39,.0],[-.39,.248,COPPER],[-.37,.328,GOLD],[-.35,.332,NIGHT,ENAMEL],
		[-.316,.421,GOLD],[-.226,.506,BLUE,DRAGONS],[-.09,.564,BLUE,DRAGONS],
		[.061,.564,BLUE,DRAGONS],[.136,.522,BLUE,DRAGONS],[.165,.49,BLUE,DRAGONS],
		[.173,.496,GOLD],[.188,.496,RIM],[.26,.482,BLUE,DRAGONS],[.28,.508,GOLD],
		[.304,.503,COPPER],[.329,.491,RIM],[.335,.422,NIGHT,ENAMEL],
		[.301,.398,HOT,FIRE],[.28,.0,HOT,FIRE]],48)
	for i in 3:
		var yaw=Basis(Vector3.UP,[.0,1.83,-1.83][i])
		var foot=yaw*Vector3(0.,-.242,.428)
		var bend=yaw*Basis(Vector3.RIGHT,-.263)
		_lathe([[-.337,.0],[-.337,.087,COPPER],[-.314,.096,GOLD],[-.29,.081,RIM],
			[-.254,.059,COPPER],[-.181,.046,BLUE,ENAMEL],[-.103,.074,BLUE,ENAMEL],
			[-.061,.09,GOLD],[.029,.098,COPPER]],9,foot,bend)
		_orb(foot+yaw*Vector3(.0,-.012,.04),Vector3(.132,.085,.077),GOLD,METAL,yaw)
		_orb(foot+yaw*Vector3(.0,-.013,.091),Vector3(.11,.058,.047),BLUE,MEANDER,yaw)
	for d in [-1.,1.]:
		_dragon(d)
	_orb(Vector3(.0,-.088,.565),Vector3(.032,.095,.029),GOLD,METAL,Basis.IDENTITY,6)
	_orb(Vector3(.0,-.201,.498),Vector3(.058,.049,.053),COPPER)

func _dragon(d:float):
	var axis=Basis(Vector3.BACK,.19*d)
	var skull=Vector3(.662*d,.159,.14)
	var neck=[Vector3(.397*d,-.142,.073),Vector3(.6*d,-.094,.083),Vector3(.705*d,-.01,.09),
		Vector3(.707*d,.10,.12),skull]
	_pipe(neck,.071,COPPER,METAL,9,[1.42,1.,.91,1.,1.31])
	for i in range(1,4):
		_orb(neck[i]+Vector3(0.,.0,.071),Vector3(.047,.048,.022),GOLD,METAL,axis,6)
	_orb(skull,Vector3(.132,.086,.093),COPPER,METAL,axis)
	_orb(skull+Vector3(d*.054,.009,.069),Vector3(.082,.049,.054),NIGHT,ENAMEL,axis)
	_orb(skull+Vector3(d*.068,.006,.114),Vector3(.026,.012,.018),HOT,FIRE,axis,6)
	_orb(skull+Vector3(d*.141,-.055,.069),Vector3(.128,.035,.076),GOLD,METAL,axis)
	_orb(skull+Vector3(d*.229,-.046,.116),Vector3(.035,.019,.03),COPPER)
	_pipe([skull+Vector3(-.021*d,.037,.072),skull+Vector3(.068*d,.058,.123),
		skull+Vector3(.141*d,.09,.096)],.024,RIM,METAL,6,[1.32,1.,.19])
	_pipe([skull+Vector3(-.064*d,.051,.024),Vector3(.552*d,.321,.117),
		Vector3(.565*d,.421,.103),Vector3(.612*d,.477,.086)],.043,GOLD,METAL,7,[1.31,.94,.54,.038])
	_pipe([Vector3(.562*d,.332,.091),Vector3(.508*d,.387,.067),Vector3(.49*d,.43,.059)],
		.023,RIM,METAL,6,[1.,.78,.042])
	_pipe([skull+Vector3(.079*d,-.084,.084),skull+Vector3(.15*d,-.112,.078),
		skull+Vector3(.244*d,-.08,.079)],.019,GOLD,METAL,6,[1.7,.94,.17])
	for i in 3:
		var root_=skull+Vector3(-d*.051,.064-.064*i,.08)
		_pipe([root_,root_+Vector3(-d*.084,.024,.008),root_+Vector3(-d*.112,.083,.026),
			root_+Vector3(-d*.176,.11,.012)],.024,GOLD,METAL,6,[1.5,1.,.74,.08])
	var loop=Vector3(d*.794,-.077,.275)
	_circle(loop,.119,.024,GOLD,METAL,Vector2(.79,1.19))
	_orb(loop+Vector3(.0,-.129,.0),Vector3(.036,.049,.036),RIM)
	_pipe([skull+Vector3(.149*d,-.055,.13),Vector3(.924*d,.164,.154),
		Vector3(.956*d,.218,.136),Vector3(.924*d,.263,.109),Vector3(.893*d,.231,.112)],
		.014,RIM,METAL,5,[1.41,.96,.8,.61,.09])

func _lid():
	_lathe([[.327,.0],[.331,.474,COAL,WRAP],[.349,.511,COPPER],[.366,.50,GOLD],
		[.38,.483,RIM],[.432,.443,BLUE,CLOUDS],[.497,.34,BLUE,CLOUDS],
		[.537,.21,BLUE,CLOUDS],[.554,.113,BLUE,CLOUDS],[.563,.10,GOLD],[.578,.103,COPPER],
		[.585,.09,RIM],[.613,.076,GOLD],[.671,.049,GOLD],[.732,.0,RIM]],48)
	for i in 10:
		var axis=Basis(Vector3.UP,i*TAU/10.)
		_pipe([axis*Vector3(.0,.57,.067),axis*Vector3(.0,.609,.087),
			axis*Vector3(.009,.655,.068),axis*Vector3(.012,.69,.023),
			axis*Vector3(.0,.737,.0)],.017,GOLD,METAL,6,[.98,1.14,1.,.58,.02])
