extends MeshInstance3D
## Camera-plane strokes in the 3D stage. The first blow lands on actual gear.
## The second motion (a spool, a returning hammer etc.) follows that gear in
## camera space. This node never owns a combat piece or advances a simulation.
const R=preload("res://rift/game/roster.gd")
const FRONT=-17.5
const IVORY=Color("fff4c5")
var ink=ImmediateMesh.new()
var role:int
var shade:Color
var target:Vector3
var source:StringName
var contact:Vector3
var touched=false
var drawing=false

func _init(id:int,why:StringName):
	role=id
	source=why
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh=ink
	custom_aabb=AABB(Vector3(-8.,-4.5,-27.),Vector3(8.,9.,12.))
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority=9
	material_override=m
	shade=Color("ffab57")
	match why:
		&"fiend":shade=Color("b181e8")
		&"bolt",&"boss":shade=Color("deaffc")
		&"ex":shade=Color("9adfee")
		&"foe":shade=Color("e76244")
		&"orb",&"return":shade=Color("ff7a2c")

func _vertex(pos:Vector3,c:Color):
	ink.surface_set_color(c)
	ink.surface_add_vertex(Vector3(minf(-.62,pos.x),pos.y,pos.z))

# A tapered calligraphic line, widened perpendicular to the camera.
func _line(a:Vector3,b:Vector3,w:float,k:float,c:Color,d:Color):
	if maxf(c.a,d.a)<=.002 or a.distance_squared_to(b)<.000002:return
	if not drawing:
		ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		drawing=true
	var n=Vector3(a.y-b.y,b.x-a.x,.0).normalized()
	_vertex(a-n*w,c)
	_vertex(a+n*w,c)
	_vertex(b-n*k,d)
	_vertex(b-n*k,d)
	_vertex(a+n*w,c)
	_vertex(b+n*k,d)

func _ray(a:Vector3,b:Vector3,wide:float,thin:float,c:Color,alpha:float,core=.73):
	var tint=Color(c,clampf(alpha,.0,1.))
	_line(a,b,wide,thin,tint,tint)
	var bright=tint.lerp(Color(IVORY,tint.a),core)
	_line(a,b,wide*.39,thin*.36,bright,bright)

func _burst(at:Vector3,u:float,size:float,hue:Color):
	if u<0. or u>=1.:return
	var k=1.-u
	for j in 7:
		var a=2.4*j+.26
		var n=Vector3(cos(a),sin(a),.0)
		var d=size*(.5+.28*cos(j*18.17)+.31*float(j%2))
		_ray(at+n*d*(.045+.67*u),at+n*d*(.38+.71*(1.-k*k)),.084*size*k,.002,hue,k,.88)

func begin(at:Vector3,clock:float,hit:float):
	drawing=false
	ink.clear_surfaces()
	at.z=FRONT
	if not touched:
		contact=at
		if clock>=hit:touched=true
	var u=(clock-hit+.41)/.41
	var travel=Vector3([-1.,.78,-.14,-.52,-.69,.81][role],-1.,.0).normalized()
	if role!=R.SEAL and u>=.0 and u<=1.29:
		var b=contact+travel*(8.*(minf(1.,u)-1.))
		var s=Vector3(-travel.y,travel.x,.0)
		var a=1.-smoothstep(1.,1.29,u)
		# The shared light on collision is an impression of the final hit,
		# never a second projectile spawned after the match has finished.
		for j in range(-1,2):
			var start=b-travel*(3.78-.71*abs(j))+s*(j*.18+.083*sin(11.*u+j))
			var tip=b+s*.071*j-travel*(j*j*.119)
			_ray(start,tip,.003,.121 if j==0 else .052,shade,a/(1.+.36*abs(j)))
		if source in [&"orb",&"return"]:
			for j in 7:
				var spin=8.*u+j*.898
				var ring=s*cos(spin)+travel*sin(spin)
				_ray(b-.11*travel+.24*ring,b+.118*travel,.108,.04,shade,a)
	_burst(contact,(clock-hit+.016)/.32,1.68,shade if role!=R.SEAL else Color("deb5ff"))

func end():
	if drawing:ink.surface_end()

# One loose loop tumbles off the handle. Her recovery step lands inside
# it after the rescue loop slips past her open hand.
func spool(spindle:Vector3,body:Transform3D,ankles:Array[Vector3],axes:Array[Vector3],u:float,palm:Vector3):
	var cast=smoothstep(.075,.179,u)
	if cast<=.0:return
	var drop=smoothstep(.207,.36,u)
	var snag=smoothstep(.288,.369,u)
	var step_in=smoothstep(.346,.468,u)
	var tension=smoothstep(.457,.578,u)
	var heel=ankles[0].lerp(ankles[1],.5*step_in)
	var axis=axes[0].lerp(axes[1],.5*step_in).normalized()
	var side=Vector3.RIGHT.slide(axis).normalized()
	var front=side.cross(axis)
	var width=lerpf(.223,.096,snag)+step_in*(.5*absf(ankles[1].x-ankles[0].x)+.012)-.038*tension
	var depth=lerpf(.133,.066,snag)+step_in*.061-.052*tension
	var free=spindle.lerp(palm+Vector3(-.23,.068,.39),cast)
	free+=Vector3(-.52*sin(PI*drop),-3.84*drop,.0)
	var spread=cast*(.64+.36*drop)
	var last=spindle
	for j in 73:
		var k=j/72.
		var angle=TAU*(1.17+.16*tension)*k
		# The trailing end lags the falling strand; only the heel gives it shape.
		var lag=sin(k*PI)*(1.-snag)*cast
		var loose=free+Vector3(-.63*cos(angle),.23*sin(angle+.58)+.16*cos(angle),.48*sin(angle))*spread
		loose.x+=lag*(.18*sin(2.*angle-6.*u)-.42*(1.-drop))
		loose.y+=lag*((.22+.27*drop)*cos(angle+9.*u)-.34*drop)
		var at=heel+axis*(.048+.071*k-.052*sin(PI*step_in))
		at+=front*(depth*sin(angle))-side*(width*cos(angle))
		var p=loose.lerp(body*at,snag)
		if j==0:
			var bow=spindle.lerp(p,.54)+Vector3(-1.26,-1.24,.19)*spread*(1.-tension)
			for n in range(1,29):
				var f=n/28.
				var point=spindle.lerp(bow,f).lerp(bow.lerp(p,f),f)
				_cord(last,point,.029)
				last=point
		else:
			_cord(last,p,.032)
			last=p
	# A short trailing end sags below the snag instead of a magic burst.
	for j in range(1,13):
		var k=j/12.
		var p=last+Vector3(.023*cos(5.*k+u*13.),-.029,.012)
		_cord(last,p,.025-.014*k)
		last=p

func _cord(a:Vector3,b:Vector3,width:float):
	_line(a,b,width,width,Color("8c0b22"),Color("aa1027"))
	_line(a,b,width*.66,width*.66,Color("ff3531"),Color("ed1926"))
	_line(a,b,width*.19,width*.19,Color("ffb179"),Color("ff8254"))

func ring(bell:Vector3,u:float):
	var chime=bell
	chime.z=FRONT
	var beat=(u-.468)/.213
	if beat<.0 or beat>=1.:return
	for side in [-1.,1.]:
		var last=Vector3.ZERO
		for n in 12:
			var angle=(n-5.5)*.118
			var w=.54+.57*beat
			var p=chime+Vector3(side*w*cos(angle),w*.79*sin(angle),.0)
			if n:_line(last,p,.03,.03,Color("a35423",1.-beat),Color("b26724",1.-beat))
			last=p

func arc(trail:PackedVector3Array):
	var last=Vector3.ZERO
	for j in trail.size():
		var p=trail[j]
		var k=j/float(trail.size())
		if j>0:_ray(last,p,.068*k,.071*k,Color("236786"),k,.46)
		last=p

# Each snapped string reaches his cheek a little later than the one before.
func lash(crack:Vector3,face:Vector3,u:float):
	crack.z=FRONT
	face.z=FRONT
	_burst(crack,(u-.38)/.287,1.01,IVORY)
	for j in 3:
		var age=clampf((u-.412-.09*j)/.31,.0,1.18)
		if age<=.0:continue
		var w=clampf(age,.0,1.)
		var root=crack+Vector3.LEFT*(.054*j)
		var goal=face+Vector3(1.49-.071*j,.61-.114*j,.0)
		var c1=crack+Vector3(-1.06+.11*j,1.2,.0)
		var c2=face+Vector3(-1.36+.097*j,.09-.074*j,.0)
		var last=root
		for i in range(1,23):
			var k=w*i/22.
			var p=root.bezier_interpolate(c1,c2,goal,k)
			p.x+=sin(12.*k+31.*u)*.21*(1.-k)*sin(PI*w)
			_ray(last,p,.029,.022,Color("885030"),.97,.94)
			last=p
		_burst(face,(age-.63)*3.,.42,IVORY)
