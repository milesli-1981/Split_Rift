extends SceneTree
## Small, original street meshes. Rebuild with
## godot --headless --path . --script res://tools/rift/river_architecture.gd
## The front of each house looks toward -X. A pair of mirrored instances
## can share the same roof, joinery and interior without duplicating meshes.
const DIR="res://rift/stages/"
const KIND=["waterhall","bookshop","teahouse","jetty","moonbridge","sampan","willow","pavilion","crabapple","moon_gate","rock_pine","stone_lamp"]
const DARK=Color("202336")
const OX=Color("422632")
const WOOD=Color("683837")
const BROWN=Color("4f2b30")
const CLAY=Color("873e2e")
const ASH=Color("626b7e")
const STONE=Color("3e475d")
const EDGE=Color("87919d")
const TILE=Color("242c41")
const RIDGE=Color("465774")
const GILT=Color("d69459")
const PAPER=Color("ffcf8f")
const SHADE=Color("232238")
const CARVE=Color("7491a3")
var st:SurfaceTool
var _pin=Vector2.ZERO
var rnd=RandomNumberGenerator.new()

func _initialize():
	for i in KIND.size():
		rnd.seed=48103+i
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match i:
			0:_house(2.31,1.43,2,3,0)
			1:_house(1.93,1.19,1,3,1)
			2:_house(2.92,1.68,2,4,2)
			3:_pier()
			4:_bridge()
			5:_sampan()
			6:_willow()
			7:_pavilion()
			8:_shoal(false)
			9:_moon_gate()
			10:_shoal(true)
			11:_stone_lamp()
		st.index()
		var mesh=st.commit()
		if not mesh or not mesh.get_aabb().size.is_finite():
			quit(1)
			return
		print(KIND[i]," vertices ",mesh.surface_get_array_len(0)," faces ",mesh.surface_get_array_index_len(0)/3," ",mesh.get_aabb())
		mesh.custom_aabb=AABB(Vector3(-11.,-10.,-16.),Vector3(22.,16.,32.))
		var err=ResourceSaver.save(mesh,DIR+KIND[i]+".res",ResourceSaver.FLAG_COMPRESS)
		if err!=OK:
			push_error(error_string(err))
			quit(2)
			return
	quit()

func _v(at:Vector3,uv:Vector2):
	st.set_uv(uv)
	st.add_vertex(at)

func _face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,dye:Color,k=0,seed=.0,rect=Vector4(0,0,1,1)):
	var n=(b-a).cross(d-a)
	if n.length_squared()<1.e-13:
		n=(b-a).cross(c-a)
	st.set_normal(n.normalized())
	# UV2.y is the y-coordinate of the suspension point on hanging parts.
	# A small offset encodes the seed for the lamp's flicker in alpha.
	if k in [3,9] and _pin!=Vector2.ZERO:
		seed=_pin.x
		dye.a=.5+_pin.y*.25
	st.set_uv2(Vector2(k,seed))
	st.set_color(dye)
	_v(a,Vector2(rect.x,rect.y))
	_v(b,Vector2(rect.z,rect.y))
	_v(c,Vector2(rect.z,rect.w))
	_v(a,Vector2(rect.x,rect.y))
	_v(c,Vector2(rect.z,rect.w))
	_v(d,Vector2(rect.x,rect.w))

func _box(at:Vector3,d:Vector3,col:Color,k=0,seed=.0,rot=Basis.IDENTITY):
	var x=rot.x*(d.x*.5)
	var y=rot.y*(d.y*.5)
	var z=rot.z*(d.z*.5)
	_face(at-x-y-z,at+x-y-z,at+x+y-z,at-x+y-z,col,k,seed)
	_face(at+x-y+z,at-x-y+z,at-x+y+z,at+x+y+z,col,k,seed)
	_face(at-x-y+z,at-x-y-z,at-x+y-z,at-x+y+z,col,k,seed)
	_face(at+x-y-z,at+x-y+z,at+x+y+z,at+x+y-z,col,k,seed)
	_face(at-x+y-z,at+x+y-z,at+x+y+z,at-x+y+z,col,k,seed)
	_face(at-x-y+z,at+x-y+z,at+x-y-z,at-x-y-z,col,k,seed)

func _rod(a:Vector3,b:Vector3,w:float,tint:Color,tag=0):
	_box((a+b)*.5,Vector3(w,a.distance_to(b)+.004,w),tint,tag,.0,Basis(Quaternion(Vector3.UP,a.direction_to(b))))

func _lathe(p:Vector3,r:float,tall:float,top:float,ink:Color,k=0,spokes=8,start=.0,end=1.):
	for j in spokes:
		var a=j*TAU/spokes
		var b=(j+1)*TAU/spokes
		var u=Vector3(cos(a),0,sin(a))
		var v=Vector3(cos(b),0,sin(b))
		var cap=p+Vector3.UP*tall
		_face(p+u*r,p+v*r,cap+v*top,cap+u*top,ink,k,p.z,Vector4(a/TAU,start,b/TAU,end))

func _lamp(at:Vector3,size=1.):
	# Short metal bail, lacquered wooden cap, silk, two collars, cord & fringe.
	# All vertices share the pivot; only the suspension reacts to wind.
	var y=at.y
	var p=at-Vector3.UP*.149*size
	var foot=p-Vector3.UP*.242*size
	_pin=Vector2(y,at.z)
	_rod(at,p,.009,DARK,9)
	for side in [-1.,1.]:
		var end=p if side>0 else foot
		_lathe(end,.071*size,.016*side*size,.073*size,DARK,9,12)
		_lathe(end+Vector3.UP*.016*side*size,.074*size,.007*side*size,.072*size,GILT,9,12)
		_lathe(end+Vector3.UP*.023*side*size,.053*size,.019*side*size,.037*size,OX,9)
	var r=.066*size
	for i in 8:
		var u=(i+1)/8.
		var edge=size*(.066+.034*pow(maxf(.0,sin(u*PI)),.46))
		_lathe(p-Vector3.UP*(i*.03025*size),r,-.03025*size,edge,PAPER,3,16,i/8.,u)
		r=edge
	var bead=foot-Vector3.UP*.068*size
	_lathe(foot,.007*size,-.115*size,.005*size,BROWN,9,5)
	_lathe(bead,.019*size,-.019*size,.016*size,GILT,9,7)
	for i in [-1.,0.,1.]:
		_lathe(bead+Vector3(.01*i,-.021,.002*i)*size,.006*size,(-.102+.024*absf(i))*size,.011*size,Color("b62929"),9,5)
	_pin=Vector2.ZERO

func _balustrade(a:Vector3,b:Vector3,y:float,n:int,stone=false):
	var tint=ASH if stone else WOOD
	var pole=EDGE if stone else CLAY
	for i in n+1:
		var p=a.lerp(b,float(i)/n)
		var fat=i==0 or i==n or i%3==0
		_rod(p,p+Vector3.UP*y,.034 if fat else .017,tint)
		if fat:_box(p+Vector3.UP*y,Vector3(.043,.042,.043),pole)
	for ratio in [.22,.84]:
		var bar=Vector3.UP*(y*ratio)
		_rod(a+bar,b+bar,.035 if ratio>.5 else .018,pole)

func _bracket(p:Vector3,x:float,z:float):
	var out=Vector3(x,0,z)
	_rod(p+Vector3.DOWN*.19,p+.24*out,.031,WOOD)
	for j in 3:
		var k=p+out*(.052+.057*j)+Vector3.UP*(j*.038-.073)
		_box(k,Vector3(.081+.064*j,.037,.073+.051*j),OX if j%2 else CLAY)
	_box(p+out*.257,Vector3(.035,.043,.063),GILT)

# Curved ridges and tiled eaves share the same vertices. Roof tiles are
# shaded in local parametric coordinates so no seams run down the hips.
func _roof_point(origin:Vector3,w:float,l:float,h:float,face:int,u:float,t:float)->Vector3:
	var x=w*(1.-t)
	var z=l-.75*w*t
	var y=h*(.259*t+.741*t*t)+(.215-.167*t)*pow(absf(u),4.3)
	match face:
		0:return origin+Vector3(-x,y,z*u)
		1:return origin+Vector3(x,y,-z*u)
		2:return origin+Vector3(x*u,y,z)
	return origin+Vector3(-x*u,y,-z)

# A row of slightly flared round tile ends. The narrow lip and ceramic
# button cast a broken shadow on the timber fascia below the glazed caps.
func _drip(center:Vector3,tangent:Vector3,out:Vector3,r:float):
	var up=out.cross(tangent).normalized()
	if up.y<0.:up=-up
	var p=center+out*.013
	for j in 8:
		var a=TAU*j/8.
		var b=TAU*(j+1)/8.
		var x=tangent*cos(a)+up*sin(a)
		var y=tangent*cos(b)+up*sin(b)
		var u=p+x*r
		var v=p+y*r
		_face(u,v,p+y*r*.69+out*.003,p+x*r*.69+out*.003,RIDGE,11)
		_face(p+x*r*.69+out*.003,p+y*r*.69+out*.003,p,p,TILE,11)
		if j<4:_face(u,v,v-out*.054,u-out*.054,TILE,11)

func _eave(a:Vector3,b:Vector3,out:Vector3,tiles:int):
	var diff=b-a
	var span=diff.normalized()
	var r=minf(.021,diff.length()/tiles*.304)
	var off=Vector3.DOWN*.063
	_face(a+off,b+off,b,a,OX)
	_rod(a+Vector3.DOWN*.014,b+Vector3.DOWN*.014,.03,TILE,11)
	_rod(a+off,b+off,.013,WOOD)
	for i in tiles:
		var p=a.lerp(b,(i+.5)/tiles)
		_drip(p-Vector3.UP*.005,span,out,r)
		if i%2==0:_rod(p+off,p+off-out*.216,.02,BROWN)

func _finial(tip:Vector3,out:Vector3,scale_:float):
	var last=tip
	var end=tip
	for j in 6:
		var t=(j+1)/6.
		end=tip+(out*(.18*t-.046*t*t)+Vector3.UP*(.021*t+.147*t*t*t))*scale_
		_rod(last,end,scale_*(.067-.056*t),RIDGE if j>3 else TILE,11)
		_rod(last+Vector3.UP*.029*scale_,end+Vector3.UP*.029*scale_,scale_*(.018-.008*t),RIDGE,11)
		last=end
	_rod(end,end+(out*.007+Vector3.UP*.045)*scale_,.012*scale_,GILT,11)
	_rod(tip+Vector3.UP*.018*scale_,tip+(-out*.06+Vector3.UP*.089)*scale_,.021*scale_,TILE,11)

func _roof(origin:Vector3,w:float,l:float,h:float):
	for face in 4:
		var n=maxi(5,roundi((l if face<2 else w)*15.7))
		var out=[Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD][face]
		for i in n:
			var ua=float(i)/n
			var ub=float(i+1)/n
			var a=_roof_point(origin,w,l,h,face,2.*ua-1.,.0)
			var b=_roof_point(origin,w,l,h,face,2.*ub-1.,.0)
			_eave(a,b,out,2)
			for k in 8:
				var v=(k+1)/8.
				var c=_roof_point(origin,w,l,h,face,2.*ub-1.,v)
				var d=_roof_point(origin,w,l,h,face,2.*ua-1.,v)
				_face(a,b,c,d,TILE,1,face+.17,Vector4(2.*i-.5,k/8.,2.*i+1.5,v))
				if i==0:
					_rod(a,d,.062,TILE,11)
					_rod(a+Vector3.UP*.035,d+Vector3.UP*.035,.019,RIDGE,11)
				a=d
				b=c
			if i==0:
				var tip=_roof_point(origin,w,l,h,face,-1.,.0)
				var dir=((tip-origin)*Vector3(1.,0.,1.)).normalized()
				_finial(tip,dir,clampf(w,.58,1.1))
	var top=origin+Vector3.UP*(h+.029)
	var reach=l-.75*w
	_rod(top+Vector3.FORWARD*reach,top+Vector3.BACK*reach,.08,TILE,11)
	_rod(top+Vector3.FORWARD*reach+Vector3.UP*.044,top+Vector3.BACK*reach+Vector3.UP*.044,.023,RIDGE,11)
	for end in [-1.,1.]:
		var p=top+Vector3.BACK*(reach*end)
		var q=p+Vector3(.0,.096,.096*end)
		_rod(p,q,.089,TILE)
		_rod(q,q+Vector3(.0,.105,-.045*end),.052,RIDGE)
		_rod(p+Vector3.UP*.049,q+Vector3.UP*.045,.021,GILT)

func _house(l:float,w:float,stories:int,bays:int,variant:int):
	var rim=l*.5
	var step=l/bays
	var high=.91 if variant==1 else .81
	var start=.201
	# Recessed stone foot and a projecting wooden gallery.
	_box(Vector3(w*.5-.025,.044,0),Vector3(w+.16,.205,l+.14),STONE,4)
	_box(Vector3(w*.5-.048,.157,0),Vector3(w+.27,.057,l+.228),ASH,4)
	_box(Vector3(w*.5,.195,0),Vector3(w+.166,.04,l+.128),OX)
	for floor_id in stories:
		var y=start+floor_id*high
		var top=y+high
		var floor_y=y+.034
		_box(Vector3(.5*w,y+high*.5,.0),Vector3(w-.04,high-.024,l-.036),SHADE)
		var ledge=-.279 if floor_id else -.173
		var porch_len=rim+.094
		_box(Vector3((w+ledge)*.5,y,.0),Vector3(w-ledge,.053,2.*porch_len),BROWN)
		_box(Vector3(ledge,y-.025,.0),Vector3(.048,.077,2.*porch_len),WOOD)
		for j in bays:
			var a=-rim+j*step
			var b=a+step
			var center=(a+b)*.5
			var lit=(j*3+variant+floor_id*2)%5!=3
			var pane=Color("e0b398") if lit else Color("8c8180")
			var tint=Color("ffbd79") if variant!=1 else Color("ff985e")
			var bright=(.41+.44*rnd.randf()) if lit else .07
			_face(Vector3(.009,y+.132,a+.023),Vector3(.009,y+.132,b-.023),Vector3(.009,top-.123,b-.023),Vector3(.009,top-.123,a+.023),tint,2,bright)
			_box(Vector3(.0,y+.088,center),Vector3(.039,.176,step-.032),OX)
			_box(Vector3(.0,top-.084,center),Vector3(.045,.163,step-.012),WOOD)
			for d in range(1,4):
				_box(Vector3(-.009,y+.41+.044*(high-.81),a+.25*step*d),Vector3(.039,high-.19,.022),BROWN)
			if variant==1 and not j%2:
				_box(Vector3(-.122,top-.166,center),Vector3(.051,.142,.194),OX)
				_box(Vector3(-.149,top-.166,center),Vector3(.009,.11,.155),pane)
			if floor_id or (variant==1 and j!=1):
				_balustrade(Vector3(ledge+.016,floor_y,a),Vector3(ledge+.016,floor_y,b),.205,6)
			for z in [a,a+step*.50]:
				_box(Vector3(ledge*.5,y-.062,z),Vector3(-ledge+.09,.052,.046),WOOD)
		for j in bays+1:
			var z=j*step-rim
			_box(Vector3(.0,y+high*.5,z),Vector3(.091,high,.06),BROWN)
			var outer=Vector3(ledge+.058,y,z)
			_lathe(outer,.039,high-.047,.032,WOOD)
			_lathe(outer,.055,.075,.049,STONE)
			_lathe(outer+Vector3.UP*(high-.148),.039,.032,.043,GILT)
			_bracket(outer+Vector3.UP*(high-.142),-1.,.0)
			if (j==0 or j==bays or (bays==4 and j==2)) and (floor_id==0 or j==bays):
				_lamp(outer+Vector3(-.123,high-.084,.0),.80+.21*rnd.randf())
		for side in [-1.,1.]:
			var z=side*rim
			var facade=Vector3(.5*w,y+.5*high,z)
			_box(facade,Vector3(w-.03,high-.08,.037),ASH if variant==1 else STONE,4)
			for k in 4:
				var x=k*w/3.
				_box(Vector3(x,y+high*.5,z),Vector3(.054,high,.104),WOOD)
				if k==3:continue
				var center=x+w/6.
				var glow=.58 if (k+variant+floor_id)%3==1 else .094
				_box(Vector3(center,y+.54*high,z+.029*side),Vector3(w*.25,high*.542,.044),BROWN)
				_face(Vector3(center-w*.109,y+.29*high,z+side*.058),Vector3(center+w*.109,y+.29*high,z+side*.058),Vector3(center+w*.109,y+.79*high,z+side*.058),Vector3(center-w*.109,y+.79*high,z+side*.058),PAPER,2,glow)
			_box(Vector3(.5*w,top-.095,z),Vector3(w+.078,.088,.154),BROWN)
			if floor_id:_balustrade(Vector3(ledge,floor_y,z),Vector3(.0,floor_y,z),.2,3)
		_box(Vector3(ledge+.032,top-.078,0),Vector3(.091,.066,l+.108),WOOD)
		if floor_id+1<stories:
			for j in 12:
				var za=(l+.126)*(float(j)/12.-.5)
				var zb=za+(l+.126)/12.
				var tip=.041*pow(absf(za/rim),3.)
				var e1=Vector3(-.464,top-.037+tip,za)
				var e2=Vector3(-.464,top-.037+.041*pow(absf(zb/rim),3.),zb)
				var tiles=4 if bays>3 else 3
				_face(e1,e2,Vector3(-.16,top+.055,zb),Vector3(-.16,top+.055,za),TILE,1,.0,Vector4(j*tiles-.5,.0,(j+1)*tiles-.5,.257))
				_eave(e1,e2,Vector3.LEFT,tiles)
	var roof_y=start+high*stories-.012
	_box(Vector3(w*.5,roof_y,.0),Vector3(w+.19,.056,l+.15),SHADE)
	_roof(Vector3(.5*w-.067,roof_y,.0),w*.5+.414,rim+.293,.544 if variant!=1 else .412)

func _pier():
	# A break between tall houses. Stone steps descend into the water.
	_box(Vector3(.611,.043,0),Vector3(1.1,.116,1.61),STONE,4)
	for i in 7:
		_box(Vector3(.059-.065*i,.163-.027*i,.0),Vector3(.079,.041,1.28),ASH if i%2==0 else RIDGE,4)
	for sign_ in [-1.,1.]:
		var z=sign_*.72
		_box(Vector3(-.112,.038,z),Vector3(.545,.158,.156),STONE,4)
		for s in [.0,1.]:
			_lathe(Vector3(.052-.358*s,.0,z),.071,.37,.071,ASH)
			_lathe(Vector3(.052-.358*s,.37,z),.082,.048,.083,EDGE)
		_balustrade(Vector3(-.28,.153,z),Vector3(.836,.153,z),.238,7,true)
		_lathe(Vector3(.647,.059,z),.047,1.03,.041,BROWN)
		var p=Vector3(.647,.96,z)
		_rod(p,p+Vector3.LEFT*.448,.043,WOOD)
		_rod(p-Vector3.UP*.25,p+Vector3.LEFT*.21,.035,WOOD)
		_lamp(p+Vector3.LEFT*.32)
	_box(Vector3(.91,.44,0),Vector3(.175,.741,1.6),STONE,4)
	_box(Vector3(.91,.826,0),Vector3(.265,.069,1.67),ASH)
	_roof(Vector3(.858,.864,0),.295,.89,.16)

func _deck(x:float):
	return .119+.417*exp(-x*x*1.53)

func _arch(x:float):
	return .402*sqrt(maxf(.0,1.-pow(x/.798,2.)))

func _bridge():
	var reach=1.556
	var n=44
	for j in n:
		var x=(float(j)/n*2.-1.)*reach
		var nx=x+2.*reach/n
		var y=_deck(x)
		var ny=_deck(nx)
		var low=_arch(x)-.036
		var nl=_arch(nx)-.036
		var top=Vector3(x,y,-.268)
		var adj=Vector3(nx,ny,-.268)
		var step=Vector3.BACK*.536
		var col=Color("444c64").lightened(rnd.randf_range(-.034,.035))
		_face(top,adj,adj+step,top+step,ASH.lightened(.029*cos(j*2.)),12)
		_rod(top,top+step,.006,RIDGE,12)
		_face(Vector3(x,low,-.268),Vector3(nx,nl,-.268),Vector3(nx,nl,.268),Vector3(x,low,.268),DARK)
		for s in [-1.,1.]:
			var z=s*.268
			var l=Vector3(x,y,z)
			var r=Vector3(nx,ny,z)
			_face(Vector3(x,low,z),Vector3(nx,nl,z),r,l,col,4)
			_rod(l,r,.042,ASH,12)
			_rod(l+Vector3.UP*.016,r+Vector3.UP*.016,.023,EDGE,12)
			_rod(l+Vector3.UP*.128,r+Vector3.UP*.128,.023,EDGE,12)
			_rod(l+Vector3.UP*.067,r+Vector3.UP*.067,.013,ASH,12)
			if j%2==0:
				var h=.184 if j%4==0 else .128
				_box(l+Vector3.UP*(h*.5),Vector3(.041,h,.048),ASH,12)
				_box(l+Vector3.UP*.049,Vector3(.055,.032,.057),RIDGE,12)
				if j%4==0:
					_box(l+Vector3.UP*h,Vector3(.059,.027,.062),EDGE,12)
					_lathe(l+Vector3.UP*h,.035,.038,.02,ASH,12)
					if j%12==4:
						_lathe(l+Vector3.UP*(h+.025),.026,.072,.026,PAPER,3)
						_lathe(l+Vector3.UP*(h+.097),.041,.036,.003,DARK)
					else:
						_lathe(l+Vector3.UP*(h+.037),.022,.029,.005,EDGE,12)
	# The archivolt is built from individual radial blocks, including a
	# proud keystone. A recessed soffit darkens just inside both lips.
	for s in [-1.,1.]:
		var riser=Vector3.BACK*(s*.269)
		for i in 27:
			var a=PI*(i+.016)/27.
			var b=PI*(i+.984)/27.
			var lock=i==13
			var dz=Vector3.BACK*s*(.039 if lock else .021)
			var p=Vector3(.795*cos(a),.398*sin(a)-.041,0.)+riser
			var q=Vector3(.795*cos(b),.398*sin(b)-.041,0.)+riser
			var te=Vector3(.886 if lock else .883,.514 if lock else .486,.0)
			var r=Vector3(cos(b),sin(b),0.)*te+riser-Vector3.UP*.033
			var u=Vector3(cos(a),sin(a),0.)*te+riser-Vector3.UP*.033
			var stone=EDGE if lock else ASH.lightened(rnd.randf_range(.018,.179))
			_face(p+dz,q+dz,r+dz,u+dz,stone,12)
			_face(p,q,q+dz,p+dz,DARK,12)
			_face(r,u,u+dz,r+dz,EDGE,12)
			_face(q,r,r+dz,q+dz,STONE,12)
			_face(u,p,p+dz,u+dz,STONE,12)
		var key=riser+Vector3(.0,.414,.048*s)
		_box(key,Vector3(.054,.054,.015),ASH,12,.0,Basis(Vector3.BACK,PI*.25))
		_box(key+Vector3.BACK*.01*s,Vector3(.028,.028,.01),EDGE,12,.0,Basis(Vector3.BACK,PI*.25))

# A moored, dark-bamboo awning boat. Keep both ends of the hull pointed
# and let the polished rails follow the upswept gunwales.
func _keel(t:float,side:float,top:bool)->Vector3:
	var beam=.056+.302*pow(maxf(0.,1.-t*t),.61)
	return Vector3(beam*side*(1. if top else .64),(.154+.143*pow(t,4.) if top else -.047+.065*pow(t,6.)),1.38*t)

func _sampan():
	for j in 18:
		var a=j/9.-1.
		var b=a+1./9.
		var tint=WOOD.darkened(.06+.059*cos(j*2.18))
		_face(_keel(a,-1.,true),_keel(b,-1.,true),_keel(b,1.,true),_keel(a,1.,true),tint)
		_face(_keel(a,-1.,false),_keel(b,-1.,false),_keel(b,1.,false),_keel(a,1.,false),DARK)
		for side in [-1.,1.]:
			var p=_keel(a,side,true)
			var q=_keel(b,side,true)
			var da=_keel(a,side,false)
			var db=_keel(b,side,false)
			var off=Vector3(side*.012,0,0)
			var u=p.lerp(da,.321)+off
			var v=q.lerp(db,.321)+off
			_face(p,q,v,u,WOOD)
			_face(u,v,db,da,DARK)
			_rod(p,q,.024,Color("996044"))
			_rod(u,v,.012,Color("814636"))
			_rod(p+Vector3.UP*.047,q+Vector3.UP*.047,.021,BROWN)
			if j%2==0:_rod(p,p+Vector3.UP*.05,.025,WOOD)
		if j<5 or j>12:_rod(_keel(a,-1.,true),_keel(a,1.,true),.006,DARK)
	# Close both upturned ends. Bind the strakes around the stem post.
	for s in [-1.,1.]:
		var a=_keel(s,-1.,true)
		var b=_keel(s,1.,true)
		var c=_keel(s,1.,false)
		var d=_keel(s,-1.,false)
		_face(a,b,c,d,OX)
		_rod(a,b,.031,WOOD)
		_rod(a+Vector3.UP*.047,b+Vector3.UP*.047,.024,BROWN)
		_rod((c+d)*.5,(a+b)*.5+Vector3.UP*.089,.051,WOOD)
		for j in 3:
			var dy=Vector3.UP*(.036-.014*j)
			_rod(a+dy,b+dy,.009,Color("ac8857"))
	for z in [-1.07,-.75,.66,.94]:
		_box(Vector3(.0,.212,z),Vector3(.456,.048,.117),BROWN)
	# Small coiled hawser, and a covered wicker basket tucked by the cabin.
	var prev=Vector3.ZERO
	for j in 46:
		var u=j/45.
		var t=u*5.6*PI
		var p=Vector3(.037,.248,.964)+Vector3(cos(t),.0,sin(t))*(.113-.074*u)
		if j:_rod(prev,p,.014,Color("a57d52"))
		prev=p
	var bucket=Vector3(.061,.203,.729)
	_lathe(bucket,.066,.129,.09,Color("87604a"),6,14)
	_lathe(bucket+Vector3.UP*.129,.096,.021,.001,CLAY,6,14)
	for y in [.039,.101]:_lathe(bucket+Vector3.UP*y,.09,.01,.091,DARK,0,14)
	for x in [-.27,.27]:
		_box(Vector3(x,.294,-.05),Vector3(.046,.257,1.28),WOOD)
		for z in [-.64,-.21,.22,.52]:
			_lathe(Vector3(x,.149,z),.021,.31,.017,GILT)
	# Two overlapping sections of woven, tarred reed with split cane hoops.
	for i in 2:
		var z=-.77+i*.713
		for j in 18:
			var a=PI*j/18.
			var b=PI*(j+1)/18.
			var r=.364-.016*i
			var p=Vector3(r*cos(a),.341+r*sin(a),z)
			var q=Vector3(r*cos(b),.341+r*sin(b),z)
			var k=Vector3.BACK*.73
			_face(p,p+k,q+k,q,Color("444253") if j%3 else Color("353241"),6,.0,Vector4(0.,j/18.,1.,(j+1)/18.))
			for f in [.0,.17,.75,1.]:
				_rod(p+k*f,q+k*f,.021,Color("988275") if f<.05 else Color("77604e"))
		_box(Vector3(.0,.295,z+.07),Vector3(.49,.21,.04),Color("e19d60"),2,.43)
	_rod(Vector3(-.17,.218,.89),Vector3(-.17,1.04,.89),.031,BROWN)
	_rod(Vector3(-.17,1.02,.89),Vector3(-.418,1.02,.89),.028,WOOD)
	_lamp(Vector3(-.362,1.02,.89),.70)
	_rod(Vector3(-.13,.311,-.74),Vector3(.591,.067,-1.69),.031,BROWN)
	_rod(Vector3(.524,.087,-1.583),Vector3(.644,.038,-1.767),.071,WOOD)
	_rod(Vector3(-.021,.27,1.26),Vector3(.426,.174,1.65),.012,ASH)

# Fractured stone shelves, broken into tilted plane changes. The crowns are
# kept narrow and the lower planes very dark against the water.
func _stone(p:Vector3,r:Vector3,tint:Color):
	# Sheared ledges, weathered lips, fissures and moss on the water side.
	var last=[]
	var facets=9
	var shape=[]
	for j in facets:
		var a=j*TAU/facets+rnd.randf_range(-.18,.14)
		shape.append(Vector3(cos(a),.0,sin(a))*rnd.randf_range(.738,1.21))
	for k in 5:
		var ring=[]
		for j in facets:
			var d=shape[j]*[1.06,.98,.904,.729,.44][k]*rnd.randf_range(.901,1.099)
			d.y=[-.22,.08,.54,.81,.968][k]+rnd.randf_range(-.111,.092)+.173*d.x
			d.x+=.071*k
			ring.append(p+r*d)
		if k>0:
			for j in facets:
				var tone=tint.darkened(.27-.05*k+.11*cos(2.834*j))
				if k>2:tone=tone.lerp(Color("526457"),rnd.randf_range(.0,.42))
				_face(last[j-1],last[j],ring[j],ring[j-1],tone,7)
		last=ring
	for j in range(1,facets-1):
		_face(last[0],last[j],last[j+1],last[j+1],tint.lerp(Color("455b52"),.49),7)

func _lotus(p:Vector3,r:float,flower:bool):
	var a0=rnd.randf_range(-PI,PI)
	var hue=Color("23464a").lerp(Color("598274"),rnd.randf_range(.0,.77))
	for i in 14:
		var a=i*.419+a0
		var b=a+.419
		var u=p+Vector3(cos(a),.067+.064*sin(a*3.),sin(a))*r
		var v=p+Vector3(cos(b),.067+.064*sin(b*3.),sin(b))*r
		_face(p,u,v,p,hue.lightened(.031*cos(a*2.)),15,i*.071)
	if not flower:return
	var base=p+Vector3(-.27,.46,.26)*r
	_rod(p,base,.007,hue)
	for k in 2:
		for i in 8:
			var a=i*.7854+.61*k
			var axis=Vector3(cos(a),0.,sin(a))
			var side=Vector3(-sin(a),0.,cos(a))
			var half=base+(axis*(.25-.139*k)+Vector3.UP*.19)*r
			var tip=base+(axis*(.52-.219*k)+Vector3.UP*(.324+.25*k))*r
			var col=Color("d27489").lerp(Color("ffdfc1"),.13+.54*k+.09*sin(a))
			_face(base,half-side*r*.171,tip,half+side*r*.171,col,16,float(k))
	_lathe(base+Vector3.UP*r*.29,r*.111,r*.138,r*.092,GILT,16,6)

func _shallows():
	for i in 33:
		var r=rnd.randf_range(.038,.188)
		var p=Vector3(rnd.randf_range(-.494,.075),-.026,rnd.randf_range(-1.24,1.132))
		_stone(p,Vector3(r*1.3,r*.747,r),Color("40485b"))
	for i in 28:
		var p=Vector3(rnd.randf_range(-.384,.492),.014,rnd.randf_range(-1.12,1.12))
		for j in 7:
			var yaw=rnd.randf()*TAU
			var up=Vector3.UP*rnd.randf_range(.092,.382)
			var side=Vector3(cos(yaw),.0,sin(yaw))*rnd.randf_range(.068,.217)
			var bend=p+up*.62+side*.22
			var across=side.cross(Vector3.UP)*.104
			_face(p,bend-across,p+up+side,bend+across,Color("405c50").darkened(rnd.randf()*.52),15)
	for base in [Vector3(-.57,.008,-.56),Vector3(-.274,.011,.942)]:
		for i in 11:
			var a=i*2.42
			var r=rnd.randf_range(.046,.129) if i else .121
			var p=base+Vector3(.089*cos(a),0.,.143*sin(a))*sqrt(i)+Vector3.UP*(.0009*i)
			_lotus(p,r,i==0 or i==7)

func _twig(a:Vector3,b:Vector3,w:float,r:float):
	var axis=Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	for j in 6:
		var f=axis*Vector3(cos(TAU*j/6.),.0,sin(TAU*j/6.))
		var g=axis*Vector3(cos(TAU*(j+1)/6.),.0,sin(TAU*(j+1)/6.))
		_face(a+f*w,a+g*w,b+g*r,b+f*r,Color("35273a") if j%3 else Color("50313d"),10)

# Separate wind weights at the four corners. Stem joints and petioles
# use identical weights on either side. The wood never carries this tag.
func _blade(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,seed:float,weights:Vector4):
	st.set_normal((b-a).cross(d-a).normalized())
	st.set_uv2(Vector2(8,seed))
	var corners=[a,b,c,d]
	var tex=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
	for i in [0,1,2,0,2,3]:
		tint.a=clampf(weights[i],.0,1.)
		st.set_color(tint)
		_v(corners[i],tex[i])

func _leaf(a:Vector3,tip:Vector3,wide:Vector3,tint:Color,seed:float,weight=.0):
	var center=a.lerp(tip,.382)+Vector3.UP*.019
	_blade(a,center+wide,tip,center-wide,tint,seed,Vector4(weight,weight+.027,weight+.103,weight+.027))

func _strand(p:Vector3,stretch:float,shade:Color):
	var a=p
	var seed=rnd.randf()
	var dx=rnd.randf_range(-.119,.144)
	var dz=rnd.randf_range(-.106,.173)
	for i in 7:
		var u=(i+1)/7.
		var b=p+Vector3(-.081*sin(PI*u)+dx*u,-u*stretch,dz*u+.038*sin(u*4.))
		var w=Vector3(.005,.0,.002)*(.93-.66*u)
		var start=pow(i/7.,1.69)*.881
		var end=pow(u,1.69)*.881
		_blade(a-w,a+w,b+w*.69,b-w*.69,shade,seed,Vector4(start,start,end,end))
		for s in [-1.,1.]:
			var tip=a+Vector3(s*rnd.randf_range(.023,.096),-.124,rnd.randf_range(-.059,.071))
			var cross=Vector3(.007+s*.006,.005,.014*s)*(.81+.24*sin(i*2.41+seed*11.))
			_leaf(a,tip-Vector3.UP*.029,cross,shade.lightened(.011+.071*seed),seed,start)
		a=b

func _willow():
	for j in 17:
		var r=rnd.randf_range(.19,.54)
		var z=rnd.randf_range(-1.12,1.1)
		var x=rnd.randf_range(.09,.99)+.19*z
		var p=Vector3(x,.0,z)
		_stone(p,Vector3(r*(1.057+.18*x),r*(.47+.78*x),r),Color("39465a") if j%2 else Color("484958"))
	var root=Vector3(.69,.08,-.31)
	var p=Vector3(.389,.803,.13)
	var q=Vector3(.432,1.247,.077)
	var end=Vector3(.123,1.661,.06)
	_twig(root,p,.161,.109)
	_twig(p,q,.116,.094)
	_twig(q,end,.094,.066)
	for i in 10:
		var a=i*2.383
		var d=Vector3(cos(a),.0,sin(a))
		var leaf=Color("264655") if i%3 else Color("304c4b")
		var start=[p,q,end,end,end][i%5]
		var span=rnd.randf_range(.594,1.24)
		var joint=start+d*span*.42+Vector3.UP*rnd.randf_range(.38,.57)
		_twig(start,joint,.052,.036)
		for j in 4:
			var dir=Basis(Vector3.UP,rnd.randf_range(-.847,.847))*d
			var top=joint+dir*span*rnd.randf_range(.29,.76)+Vector3.UP*rnd.randf_range(-.207,.306)
			_twig(joint,top,.033,.012)
			for k in 5:
				var a1=TAU*k/5.
				var tip=top+Vector3(.279*cos(a1),rnd.randf_range(-.13,.137),.319*sin(a1))
				_twig(top,tip,.009,.003)
				_strand(tip,minf(tip.y-.14,rnd.randf_range(.51,1.42)),leaf.darkened(rnd.randf_range(.0,.516)))
				var off=Vector3(-sin(a1),.0,cos(a1))
				var outward=Vector3(cos(a1),.0,sin(a1))
				# Keep the canopy's shape independent of the number of leaf pairs.
				var u=rnd.randf()
				for m in 11:
					var turn=a1+2.39996*m+u*TAU
					var start_leaf=top.lerp(tip,.08+.083*m)
					var rise=.054*cos(turn+.6)-.089-.096*pow(m*.1,2.)
					var blade=off*sin(turn)*.163+outward*(.105+.092*cos(turn))+Vector3.UP*rise
					var width=Vector3(-blade.z,0,blade.x).normalized()*(.016+.009*cos(turn+u*13.))
					var tint=leaf.lightened(.028+.084*u).darkened(.13+.121*sin(turn))
					_leaf(start_leaf,start_leaf+blade,width,tint,u)
	_shallows()

# Open six-sided waterside pavilion with a steep finial. The two roof tiers
# rise at their corners. The middle bay stays empty so the river shows through.
func _pavilion():
	var o=Vector3(.665,.0,.0)
	_lathe(o-Vector3.UP*.056,1.262,.224,1.199,STONE,4,6)
	_lathe(o+Vector3.UP*.157,1.246,.078,1.244,ASH,4,6)
	_lathe(o+Vector3.UP*.236,1.203,.032,.001,BROWN,0,6)
	for i in 6:
		var a=TAU*i/6.
		var b=a+PI/3.
		var u=Vector3(cos(a),.0,sin(a))
		var v=Vector3(cos(b),.0,sin(b))
		var p=o+u*.937+Vector3.UP*.269
		var q=o+v*.937+Vector3.UP*.269
		_lathe(p,.067,1.32,.055,WOOD)
		_lathe(p,.091,.104,.083,ASH)
		for k in [1.05,1.2,1.26]:
			_lathe(p+Vector3.UP*k,.07,.058,.074,GILT if k==1.05 else OX)
			_rod(p+Vector3.UP*k,q+Vector3.UP*k,.057,BROWN)
		if i!=1 and i!=4:_balustrade(p,q,.226,7)
		if i%2==1:_lamp(p+u*.212+Vector3.UP*1.299,.933)
		_rod(p+Vector3.UP*.857,p+u*.294+Vector3.UP*1.269,.063,WOOD)
		for tier in 2:
			var wide=[1.463,.955][tier]
			var neck=[.54,.04][tier]
			var h=[1.477,2.03][tier]
			var rise=[.514,.677][tier]
			for j in 7:
				var t=j/7.
				var t1=(j+1)/7.
				var x=lerpf(neck,wide,t)
				var x1=lerpf(neck,wide,t1)
				var y=h+rise*pow(1.-t,1.86)
				var y1=h+rise*pow(1.-t1,1.86)
				var p1=o+u*x+Vector3.UP*(y+.289*pow(t,4.))
				var p2=o+u*x1+Vector3.UP*(y1+.289*pow(t1,4.))
				_rod(p1,p2,.045,RIDGE)
				for k in 8:
					var f=k/8.
					var g=(k+1)/8.
					var vv=u.lerp(v,f)
					var ww=u.lerp(v,g)
					var yl=.289*pow(absf(1.-2.*f),2.4)
					var yr=.289*pow(absf(1.-2.*g),2.4)
					var l=o+vv*x+Vector3.UP*(y+yl*pow(t,4.))
					var r=o+ww*x+Vector3.UP*(y+yr*pow(t,4.))
					var l1=o+vv*x1+Vector3.UP*(y1+yl*pow(t1,4.))
					var r1=o+ww*x1+Vector3.UP*(y1+yr*pow(t1,4.))
					var tiles=3 if tier==0 else 2
					_face(l,r,r1,l1,TILE,1,.0,Vector4(k*tiles-.5,1.-t,k*tiles+tiles-.5,1.-t1))
					if j==6:
						_eave(l1,r1,(u+v).normalized(),tiles)
						if k==0:_finial(l1,u,.86 if tier==0 else .61)
	_lathe(o+Vector3.UP*1.723,.507,.437,.49,WOOD,0,6)
	_lathe(o+Vector3.UP*2.613,.206,.158,.095,RIDGE)
	_lathe(o+Vector3.UP*2.769,.07,.219,.0,GILT)

# Flowering crabapple and wind-shaped pine. An asymmetric sequence of
# scaffolds, then lateral twigs with individual bracts or needle fans.
func _orchard(pine:bool):
	var root=Vector3(.323,.0,.03)
	var knots=[root,Vector3(.419,.346,.16),Vector3(.176,.785,.136),
		Vector3(.214,1.069,-.031),Vector3(-.019,1.392,-.203),Vector3(.009,1.622,-.327)]
	if pine:
		knots=[root,Vector3(.41,.43,.0),Vector3(.272,.597,.024),
			Vector3(-.113,.816,-.054),Vector3(-.303,1.042,-.051),Vector3(-.22,1.318,-.191)]
	for j in 5:
		var r=.15-j*.02
		_twig(knots[j],knots[j+1],r+.009,r-.017)
	for j in 7:
		var a=TAU*j/7.
		var tip=root+Vector3(.512*cos(a),.025,.429*sin(a))
		_twig(knots[1],tip,.102,.017)
	for i in 13:
		var a=i*2.399+.81
		var d=Vector3(cos(a),.0,sin(a))
		var p=knots[2+i%4]
		var span=rnd.randf_range(.54,1.)*(.82 if pine else 1.)
		var h=rnd.randf_range(.086,.271) if pine else rnd.randf_range(.318,.643)
		var elbow=p+d*span*.439+Vector3.UP*(h*.583)
		var tip=elbow+Basis(Vector3.UP,rnd.randf_range(-.73,.56))*d*span*.54+Vector3.UP*h*.43
		_twig(p,elbow,.048,.025)
		_twig(elbow,tip,.029,.009)
		for j in 6:
			var yaw=a+j*2.44
			var stem=Vector3(cos(yaw),0,sin(yaw))
			var rise=rnd.randf_range(.033,.141 if pine else .308)
			var base=elbow.lerp(tip,.372+.124*j)
			var end=base+stem*rnd.randf_range(.104,.337)+Vector3.UP*rise
			_twig(base,end,.013,.003)
			_bloom(end,stem,pine,rnd.randf())

func _sprig(p:Vector3,tip:Vector3,half:Vector3,fold:Vector3,tag:int,seed:float):
	# Small bent surfaces on the real branches. The shaded side of the
	# midrib has its own normal. Only the edges carry transparent pigment.
	var shade=Color.WHITE
	for j in 2:
		var v0=j*.5
		var v1=(j+1)*.5
		var a=p.lerp(tip,v0)
		var b=p.lerp(tip,v1)
		var c=fold*(1.-.7*v0)
		var d=fold*(1.-.7*v1)
		_face(a-half-c,a,b,b-half-d,shade,tag,seed,Vector4(.0,v0,.5,v1))
		_face(a,a+half-c,b+half-d,b,shade,tag,seed,Vector4(.5,v0,1.,v1))

func _bloom(p:Vector3,stem:Vector3,pine:bool,seed:float):
	var n=8 if pine else 6
	for i in n:
		var a=i*2.4+seed*4.
		var dir=Vector3(cos(a),.0,sin(a))
		var cross=Vector3(-dir.z,.0,dir.x)
		var len_=rnd.randf_range(.257,.437) if pine else rnd.randf_range(.16,.316)
		var rise=rnd.randf_range(.038,.119) if pine else rnd.randf_range(-.081,.253)
		var q=p+dir*len_+Vector3.UP*rise
		var half=cross*len_*(.54 if pine else .461)+Vector3.UP*(.051*cos(i*3.11))
		if not pine and i%3==0:
			half=Vector3.UP*len_*.371+cross*.083
		_sprig(p,q,half,Vector3.UP*len_*.112,34 if pine else 36,seed)
	# Silhouette-breaking tips, sparsely spaced against the sky.
	if seed>.59:
		var off=stem*.327+Vector3.UP*(.11 if pine else .257)
		_twig(p,p+off,.008,.002)
		for j in 5:
			var a=p+off*(.662+.083*j)
			var d=Vector3(cos(j*2.),.19,sin(j*2.))
			_leaf(a,a+d*.108,Vector3(-d.z,.43,d.x)*.027,Color("35543a") if pine else Color("852438"),seed)

func _shoal(pine:bool):
	for i in 14:
		var p=Vector3(rnd.randf_range(-.131,.811),.0,rnd.randf_range(-.875,.762))
		var r=rnd.randf_range(.143,.491)
		_stone(p,Vector3(.93*r,r*(.741+.61*p.x),r),Color("42465a"))
	if pine:
		_orchard(true)
		_shallows()
	else:
		_orchard(false)
		for i in 14:
			var pos=Vector3(rnd.randf_range(-.138,.641),.173,rnd.randf_range(-.76,.81))
			_bloom(pos,Vector3.LEFT,true,rnd.randf())

# A real circular opening between two whitewashed garden walls. The
# nearer tiled rim, soffit and distant jamb separate when flying low.
func _moon_gate():
	var lime=Color("a1a3a4")
	var base=Vector3(.0,.672,.0)
	var deep=Vector3.RIGHT*.162
	for j in 40:
		var a=TAU*j/40.
		var b=TAU*(j+1)/40.
		var u=Vector3(0,cos(a),sin(a))
		var v=Vector3(0,cos(b),sin(b))
		var oa=base+u*.67/maxf(absf(u.y),absf(u.z))
		var ob=base+v*.67/maxf(absf(v.y),absf(v.z))
		var inner=base+u*.567
		var near=base+v*.567
		_face(inner,near,ob,oa,lime,17)
		_face(inner+deep,near+deep,ob+deep,oa+deep,lime,17)
		_face(inner,near,near+deep,inner+deep,STONE,12)
		_rod(inner,near,.053,RIDGE,12)
		_rod(inner+deep,near+deep,.054,STONE,12)
		_rod(base+u*.615,base+v*.615,.019,ASH,12)
	for s in [-1.,1.]:
		var center=Vector3(.083,.604,1.019*s)
		_box(center,Vector3(.162,1.189,.704),lime,17)
		_box(center+Vector3.DOWN*.47,Vector3(.213,.266,.724),STONE,4)
		_box(center+Vector3.DOWN*.319,Vector3(.23,.039,.746),RIDGE,11)
		_box(center+Vector3.UP*.641,Vector3(.188,.217,.703),SHADE)
		_box(Vector3(.092,.611,1.361*s),Vector3(.241,1.244,.104),ASH,12)
		var p=Vector3(-.041,.0,s*.731)
		_lathe(p,.062,1.302,.045,BROWN)
		_lathe(p,.084,.138,.071,STONE,12)
		_bracket(p+Vector3.UP*1.192,-1.,.0)
		_lamp(p+Vector3(-.166,1.188,.0),.88)
	_box(Vector3(.046,.05,.0),Vector3(.576,.1,1.416),STONE,4)
	_box(Vector3(.089,1.291,.0),Vector3(.277,.071,2.841),OX)
	_roof(Vector3(.071,1.338,0),.416,1.525,.223)
	for i in 8:
		_box(Vector3(.51+.194*i,.013,.0),Vector3(.19,.033,.986),ASH.darkened(.186*rnd.randf()),12)

func _stone_lamp():
	_shallows()
	var p=Vector3(.17,.0,.192)
	_stone(p,Vector3(.326,.192,.321),STONE)
	_lathe(p,.133,.201,.116,RIDGE,12,6)
	_lathe(p+Vector3.UP*.197,.141,.058,.122,EDGE,12,6)
	_lathe(p+Vector3.UP*.251,.071,.312,.055,ASH,12,6)
	_lathe(p+Vector3.UP*.552,.061,.036,.159,ASH,12,6)
	_lathe(p+Vector3.UP*.584,.162,.043,.166,EDGE,12,6)
	_lathe(p+Vector3.UP*.627,.111,.21,.111,PAPER,20,6)
	for j in 6:
		var a=j*TAU/6.
		var b=(j+1)*TAU/6.
		var n=Vector3(cos(a),0,sin(a))
		var m=Vector3(cos(b),0,sin(b))
		var q=p+n*.112+Vector3.UP*.582
		_rod(q,q+Vector3.UP*.291,.019,DARK)
		var rim=p+Vector3.UP*.862
		_face(rim+n*.219,rim+m*.219,rim+m*.052+Vector3.UP*.114,rim+n*.052+Vector3.UP*.114,RIDGE,11)
		_rod(rim+n*.219,rim+m*.219,.022,ASH,12)
		_rod(rim+n*.219,rim+n*.052+Vector3.UP*.114,.018,ASH,12)
	_lathe(p+Vector3.UP*.966,.054,.087,.011,EDGE,12)
