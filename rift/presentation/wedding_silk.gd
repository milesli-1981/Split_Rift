extends MeshInstance3D
## Real 3D fabric strips. Advance only from the simulated parasol's age
## so pause, slow motion and a freshly restored tape give the same fold.
const D=preload("res://rift/game/duel.gd")
const CLOTH=preload("res://rift/presentation/wedding_silk.gdshader")
static var cloth:ShaderMaterial
var strips=ImmediateMesh.new()
var tips=[]
const AFTER=.405

func _init():
	if not cloth:
		cloth=ShaderMaterial.new()
		cloth.shader=CLOTH
		cloth.render_priority=6
	mesh=strips
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	basis=Basis(Vector3.RIGHT,-PI*.25)
	hide()

func unfurl(q:D.Piece,low:bool):
	var age=q.age-q.phase
	var level=clampi(q.variant,1,3)
	tips.clear()
	if q.step==0 or age<D.silk_launch(0) or age>1.12:
		hide()
		return
	strips.clear_surfaces()
	var count=D.SILK_SPREAD[level].size()
	var points=13 if low else 24
	var any=false
	for i in count:
		var sec=age-D.silk_launch(i)
		if sec<0. or sec>=D.SILK_TIME+AFTER:continue
		var head=minf(1.,sec/D.SILK_TIME)
		if sec<=D.SILK_TIME:tips.append(D.silk_point(q.pos,level,i,head))
		var tail=maxf(.0,(sec-AFTER)/D.SILK_TIME)
		if head-tail<.001:continue
		any=true
		var a=smoothstep(.0,.045,sec)*(1.-smoothstep(D.SILK_TIME,D.SILK_TIME+AFTER,sec))
		var side:float=D.SILK_SPREAD[level][i]
		var last=D.silk_point(q.pos,level,i,tail)
		strips.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,cloth)
		for j in range(points+1):
			var u=j/float(points)
			var t=lerpf(tail,head,u)
			var p=D.silk_point(q.pos,level,i,t)
			var next=D.silk_point(q.pos,level,i,minf(1.,t+.018))
			var ray=next-last
			if ray.length_squared()<.001:ray=Vector2.UP
			last=p
			var normal=Vector2(-ray.y,ray.x).normalized()
			var twist=TAU*(1.42*t-.72*age+.29*i)
			var drift=sin(PI*u)*(10.+8.*absf(side))*sin(twist*1.63)
			var width=(20.+4.*sin(twist))*(.39+.61*pow(maxf(.0,sin(PI*u*.922)),.46))
			var fold=.74+.26*cos(twist)
			for edge in [-1,1]:
				var pt=p+normal*(drift+edge*width*fold)-q.pos
				pt.x=clampf(pt.x,3.-q.pos.x,D.WIDTH-3.-q.pos.x)
				var depth=.37+.116*sin(twist)+.086*edge*sin(twist+.56)
				strips.surface_set_uv(Vector2(u,.5+.5*edge))
				strips.surface_set_color(Color(.5+.5*cos(twist),float(low),.49+.45*sin(twist*2.),a))
				strips.surface_add_vertex(Vector3(.01*pt.x,-.01*pt.y,depth))
		strips.surface_end()
	visible=any
