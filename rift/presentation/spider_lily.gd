extends Node3D
## 赤线劫. Rank two flies from the bride, rank three opens at the gates.
## A stolen flame splits at the break. Only the flower hearts deal damage.
const D=preload("res://rift/game/duel.gd")
const F=preload("res://rift/presentation/form.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const FLOWER=preload("res://rift/presentation/lycoris.gdshader")
const KNOT=preload("res://rift/presentation/red_knot.gdshader")
const SILK=preload("res://rift/presentation/fate_silk.gdshader")
static var cluster:ArrayMesh
static var pigment:ShaderMaterial
static var light:ShaderMaterial
static var cord:ShaderMaterial
var petals:MeshInstance3D
var knot:MeshInstance3D
var thread:MeshInstance3D
var ribbon=ImmediateMesh.new()

# Drawn in view-plane pixels at the reference size. Each row gives the
# inlet, two Bezier controls, recurved tip, half-width and shade. Split
# the head into unequal flowers sharing one foot, not radial copies.
const PETALS=[
	[-2,16,-32,6,-17,-16,-36,-17,6,.18],
	[3,18,29,2,13,-17,34,-15,6,.28],
	[-5,10,-8,-7,-1,-30,-18,-34,5,.26],
	[-1,-7,-16,-30,-26,-31,-27,-7,5,.43],
	[-1,-5,-11,-37,7,-46,13,-23,5,.64],
	[2,-6,23,-35,38,-22,32,-8,5,.44],
	[2,-4,18,-22,4,-32,24,-38,4,.74],
	[-12,2,-21,-22,-48,-17,-42,1,6,.55],
	[-11,2,-42,10,-38,27,-25,26,7,.34],
	[13,-2,42,-17,55,3,39,11,6,.51],
	[13,-2,43,6,35,22,23,26,7,.36],
	[-13,2,-22,-18,-36,-20,-51,-16,5,.88],
	[-13,1,-46,-5,-52,14,-37,18,6,.87],
	[-11,0,-24,-1,-15,23,-36,28,5,.72],
	[12,-3,28,-23,47,-12,49,-3,5,.93],
	[12,-3,32,-4,32,12,49,15,6,.81],
	[11,-3,25,8,10,23,34,31,5,.66],
	[0,9,-10,-16,-26,-2,-25,13,6,.63],
	[0,8,13,-16,30,-4,25,7,6,.92],
	[0,6,-26,2,-28,23,-12,32,7,.88],
	[0,6,6,27,25,14,20,36,6,.57],
	[0,7,-2,25,-13,29,-4,40,5,.73],
]
# Rising filaments bend out above the recurved petals. Do not rotate
# the anthers about the hit point when the snake changes direction.
const STAMENS=[
	[-13,2,-30,3,-60,4,-62,-13],
	[-12,2,-35,3,-55,-11,-55,-31],
	[-12,1,-24,-9,-47,-19,-40,-46],
	[-14,2,-27,6,-50,16,-62,9],
	[-2,-7,-18,-19,-29,-33,-23,-53],
	[0,-6,-1,-29,-13,-35,-7,-62],
	[0,-6,7,-30,26,-38,24,-57],
	[0,-5,0,-20,10,-34,7,-49],
	[12,-3,30,-7,44,-26,39,-43],
	[11,-3,35,-1,57,-21,56,-33],
	[12,-2,34,1,60,8,64,-13],
	[13,-2,39,14,44,5,60,16],
	[0,7,-27,8,-23,-11,-30,-22],
	[1,7,9,-2,18,-7,16,-23],
	[0,8,-13,10,-18,28,-30,34],
	[0,7,8,13,19,32,10,41],
]

class Garden:
	var positions=PackedVector3Array()
	var folded=PackedVector2Array()
	var paint=PackedColorArray()
	var uv=PackedVector2Array()
	var indices=PackedInt32Array()

	func add(row:Array,index:int,kind:int):
		var a=Vector2(row[0],row[1])
		var b=Vector2(row[2],row[3])
		var c=Vector2(row[4],row[5])
		var d=Vector2(row[6],row[7])
		var steps=[22,16,6][kind]
		var shade=row[9] if kind==0 else .8
		var phase=fposmod(.618034*index,1.)
		var turn=phase*TAU
		var spread=cos(turn)
		var delay=clampf(.17+row[1]*.009+.35*phase,.0,1.)
		var width=row[8] if kind==0 else 1.39
		var depth=.031*index+kind
		for i in range(steps+1):
			var u=i/float(steps)
			var tangent=a.bezier_derivative(b,c,d,u).normalized()
			var p=a.bezier_interpolate(b,c,d,u)
			var height=u
			var sway=sin(14.*u+turn)
			var bell=pow(maxf(.0,sin(PI*u)),.64)
			var w=width
			if kind==0:
				w*=.048+bell*(.92+.115*sway)
				p+=tangent.orthogonal()*(.83*sway*bell)
			elif kind==2:
				tangent=a.bezier_derivative(b,c,d,1.).normalized().rotated(1.03)
				p=d+tangent*(u-.5)*6.7
				w=2.07*pow(bell,.64)
				height=1.
			for edge in [-1.,1.]:
				var at=p+tangent.orthogonal()*(w*edge)
				var v=positions.size()
				var petal=kind==0
				var h=sin(PI*height)
				var x=spread*(4.+10.*h)+3.*sin(height*3.6+turn)
				x+=edge*(.26+6.1*bell) if petal else edge*w
				var y=23.-height*(49.+9.*cos(turn)) if petal else 3.-height*6.
				positions.append(Vector3(at.x,-at.y,depth+edge*sway*1.3)*.01)
				folded.append(Vector2(x,-y)*.01)
				uv.append(Vector2(u,.5+edge*.5))
				paint.append(Color(kind*.5,shade,phase,delay))
				if i and edge>0:
					indices.append_array(PackedInt32Array([v-3,v-2,v-1,v-1,v-2,v]))

	func bake()->ArrayMesh:
		for i in PETALS.size():add(PETALS[i],i,0)
		for kind in [1,2]:
			for i in STAMENS.size():add(STAMENS[i],i,kind)
		var surface=[]
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX]=positions
		surface[Mesh.ARRAY_TEX_UV]=uv
		surface[Mesh.ARRAY_TEX_UV2]=folded
		surface[Mesh.ARRAY_COLOR]=paint
		surface[Mesh.ARRAY_INDEX]=indices
		var result=ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
		return result

static func material(shader:Shader,order:int)->ShaderMaterial:
	var result=ShaderMaterial.new()
	result.shader=shader
	result.render_priority=order
	return result

func _init():
	if not cluster:
		cluster=Garden.new().bake()
		pigment=material(FLOWER,14)
		light=material(KNOT,13)
		cord=material(SILK,11)
	basis=FACE
	knot=F.put(self,F.primitive("quad"),light,Vector3.ZERO,Vector3(2.22,2.22,1.))
	petals=F.put(self,cluster,pigment,Vector3.ZERO)
	petals.extra_cull_margin=.55
	thread=F.put(self,ribbon,cord,Vector3.ZERO)

static func timing(q:D.Piece,low:bool)->Vector4:
	if q.twin_flower():return Vector4(q.age,q.opening_age(),float(q.reflected_extra),float(low))
	var local= -q.transit if q.transit>.0 else q.age
	return Vector4(q.flight+local,local,float(q.reflected_extra),float(low))

func bloom(q:D.Piece,low:bool):
	var state=timing(q,low)
	var side=1. if q.side==1 else -1.
	var paired=q.twin_flower()
	if paired:
		var slip=smoothstep(q.bloom_time(),q.bloom_time()+.23,q.age)
		var lean=clampf(q.velocity.y/1190.,-.55,.55)
		if q.reflected_extra:
			petals.rotation.z=side*(.22*q.variant+.056*sin(7.4*q.age)-slip*(.19+.44*lean))
		else:
			# A light roll around the flower's heart, out of phase between stems.
			var drift=.16*sin(5.3*q.age+.85*q.variant)
			petals.rotation.z=side*(.17*q.variant+drift-slip*(.09+.55*lean))
	else:
		var flight=smoothstep(.04,.23,state.x)*(1.-smoothstep(-.19,.08,state.y))
		var sway=sin(5.*maxf(.0,state.y-.40))
		petals.rotation.z= -side*flight*1.21+.143*sway
	var size=.866 if paired else 1.
	petals.scale=Vector3.ONE*size
	knot.scale=Vector3(2.22*size,2.22*size,1.)
	petals.set_instance_shader_parameter("bloom",state)
	knot.set_instance_shader_parameter("claim",state)
	_silk(q,state,side,low)

# Rebuild from positions on the actual path, never from accumulated frame
# history. At the stationary warning the slack end falls under its own weight.
func _silk(q:D.Piece,state:Vector4,side:float,low:bool):
	ribbon.clear_surfaces()
	var age=state.x
	var local=state.y
	thread.visible=age>.015 and q.flight>.0
	if not thread.visible:return
	var steps=20 if low else 36
	var paired=q.twin_flower()
	var thrown=1.-smoothstep(-.04,.19,local)
	if paired:thrown=.32+.68*smoothstep(q.bloom_time(),q.bloom_time()+.18,age)
	var falling=smoothstep(.40,.84,local)
	var span=minf(age,.176 if local<.0 else .176+.36*falling)
	var last=Vector2.ZERO
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in range(steps+1):
		var s=k/float(steps)
		var then=local-span*s
		var reach=sin(s*PI)
		var p=Vector2.ZERO
		if paired:
			p=q.flower_thread(s)-q.pos
			var ripple=14. if q.reflected_extra else 5.*smoothstep(q.bloom_time(),q.bloom_time()+.16,age)
			p+=Vector2(side*q.variant*cos(3.*s-age*7.),sin(5.*s-age*7.))*reach*ripple
		elif then<.0:
			p=q.cross(clampf(1.+then/q.flight,.0,1.))-q.pos
		else:
			p=D.extra_path(q,maxf(.0,then-.40))-q.pos
		if not paired:
			var loose=1.-thrown-falling
			p+=Vector2(-side*(75.*s+24.*reach*sin(s*6.-age*4.)),105.*s)*loose
			p+=Vector2(9.*sin(s*6.-age*6.),15.*cos(s*5.-age*6.))*reach
		var ray=(p-last).normalized()
		if k==0 or ray.length_squared()<.001:
			ray= -q.velocity.normalized() if paired and q.velocity.length_squared()>.1 else Vector2(-side,0.)
		var normal=ray.orthogonal()
		var width=(10.+11.*thrown)*(1.-.44*s)
		if paired and not q.reflected_extra:width*=.76
		for edge in [-1.,1.]:
			var pos=p+normal*width*edge
			ribbon.surface_set_uv(Vector2(s,.5+edge*.5))
			ribbon.surface_add_vertex(Vector3(pos.x,-pos.y,-1.)*.01)
		last=p
	ribbon.surface_end()
	thread.set_instance_shader_parameter("braid",Vector3(age,thrown,float(low)))
