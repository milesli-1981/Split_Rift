extends MeshInstance3D
## Camera-plane strokes in the 3D stage. The first blow lands on actual gear.
## The second motion (a spool, a returning hammer etc.) follows that gear in
## camera space. This node never owns a combat piece or advances a simulation.
const R=preload("res://rift/game/roster.gd")
const FRONT=-17.5
const BACK=-24.45
const IVORY=Color("fff4c5")
const SILK=Color("e02a37")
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

# The line pays out from the rotating hub and catches the ankles.
# Both loops are perpendicular to her shins throughout the fall.
func spool(spindle:Vector3,ankles:Vector3,u:float):
	var spin=smoothstep(.078,.465,u)
	if spin<.001:return
	var tight=smoothstep(.4,.574,u)
	var angle=-2.18*smoothstep(.536,.997,u)
	var side=Vector3(cos(angle),sin(angle),.0)
	var up=Vector3(-side.y,side.x,.0)
	var radius=lerpf(1.17,.682,tight)
	var center=ankles+up*.216
	var start=center-side*radius
	var guide=spindle.lerp(start,.5)+Vector3(-1.48*(1.-tight),-.52*(1.-tight),.0)
	var last=spindle
	last.z=FRONT
	var feed=smoothstep(.0,.29,spin)
	for j in range(1,23):
		var k=j/22.*feed
		var p=spindle.lerp(guide,k).lerp(guide.lerp(start,k),k)
		p.z=FRONT
		_line(last,p,.036,.036,Color("a01a21"),SILK)
		last=p
	var loops=smoothstep(.24,1.,spin)
	for j in int(100.*loops):
		var x=(j+1)*.01
		var theta=TAU*2.28*x
		var p=center-side*radius*cos(theta)+up*(.325*x-.068*sin(theta+.37))
		p.z=FRONT if sin(theta)>0. else BACK
		if p.z==FRONT or absf(cos(theta))>.77:_line(last,p,.045,.045,SILK,Color("a01a21"))
		last=p
	_burst(start,(u-.466)/.15,.72,SILK)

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
