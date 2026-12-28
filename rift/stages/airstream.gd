extends MultiMeshInstance3D
## Wind made visible by passing pollen and condensation. The two layers share
## one draw call. The first is carried by the scenery, the second is shed
## into the air at the pilot's *previous* position, even after a replay seek.
const F=preload("res://rift/presentation/form.gd")
const R=preload("res://rift/game/roster.gd")
const Course=preload("res://rift/stages/course.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const SKY=[Color(.86,.96,1.),Color(.65,.854,1.09),Color(.81,.977,.87),Color(1.03,.80,.56)]
const DUST=[Color(1.08,.91,.56),Color(1.20,.718,.31),Color(.856,1.03,.45),Color(1.26,.363,.129)]
const SPAN=[30.,46.,35.,43.,42.,37.]
const DEPTH=30
const COUNT=48
var c:Course
var start_x:float
var drawn=0
var passing=0
var shed=0
var last_tick=-1
var last_gain=-1.
var last_soft=false

func _init(route:Course):
	c=route
	start_x=8.*(c.side-1.)
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.use_custom_data=true
	mm.mesh=F.primitive("quad")
	mm.instance_count=COUNT+DEPTH
	mm.visible_instance_count=0
	mm.custom_aabb=AABB(Vector3(start_x-1.,-3.,-11.),Vector3(10.,6.,23.))
	multimesh=mm
	var brush=ShaderMaterial.new()
	brush.shader=preload("res://rift/stages/airstream.gdshader")
	brush.render_priority=-9
	brush.set_shader_parameter("bank_x",start_x)
	material_override=brush
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

# Stable random phases; no gameplay RNG, frame-rate dependence or timers.
static func _seed(k:int)->float:
	var x=(k*1597334677+41581)&0x7fffffff
	x=((x^(x>>14))*1103515245)&0x7fffffff
	return float((x^(x>>17))&65535)/65535.

func _stroke(pt:Vector2,angle:float,width:float,length_:float,dye:Color,opacity:float,mode:float,arc:float,seed:float):
	if opacity<.008 or pt.x< -16. or pt.x>816. or pt.y< -103. or pt.y>1003.:return
	var rot=FACE*Basis(Vector3.BACK,angle)
	var pos=Vector3(start_x+.01*pt.x,-.41,(pt.y-450.)*.01414213562-.41)
	var tr=Transform3D(rot.scaled_local(Vector3(.01*width,.01*length_,1.)),pos)
	multimesh.set_instance_transform(drawn,tr)
	multimesh.set_instance_color(drawn,dye)
	multimesh.set_instance_custom_data(drawn,Color(mode,arc,seed,opacity*c.gain))
	drawn+=1

# A changing mixture of thin nearby streaks and short, slower grains. Both
# diverge slightly as they pass. The middle is kept clear for enemy shots.
func _pass():
	var top=249. if c.touring else -65.
	var height=554. if c.touring else 1030.
	var speed=c.wind
	var strength=(.61+.39*speed)*(.98 if c.touring else .68)
	if c.soft:strength*=.57
	for i in range(0,COUNT,3 if c.soft else 1):
		var k=i+97*c.side+179*c.level
		var s=_seed(143*k+9)
		var d=1. if i%2 else -1.
		var deep=i%4<2
		var layer=2.13+s*1.72 if deep else 4.03+2.37*s
		var pass_id=c.view.x*layer/height+_seed(712*k+3)
		var u=fposmod(pass_id,1.)
		var seed=k+1031*floori(pass_id)
		var r=_seed(97*seed+73)
		var a=_seed(263*seed+4)
		var rim=105.+r*205. if deep else 154.+r*201.
		var edge=smoothstep(.0,.136,u)*(1.-smoothstep(.841,1.,u))
		var y=top+height*(.831*u+.169*u*u)
		var x=400.+d*(rim*(.827+.297*u)+7.*sin(6.*a+3.1*u))
		var angle=d*atan2(.297*rim+21.7*cos(6.*a+3.1*u),height*(.831+.338*u))
		var w=2.4+4.7*a
		var size=(4.2+16.*s if deep else 27.+77.*s*s)*(.485+.875*speed)*(.71+.54*u)
		var tint=DUST[c.level] if deep and a>.57 else SKY[c.level]
		var alpha=(.36+.436*a if deep else .169+.27*a)*strength*edge
		_stroke(Vector2(x,y),angle,w,size,tint,alpha,.0,.0,a)
	passing=drawn

# The luff at each sleeve splits the flow. Particles accelerate past the hem
# and roll outwards, leaving the actual pilot's line free of bright sparks.
func _slip(p):
	var sky:Color=SKY[c.level]
	var hue=sky.lerp(R.COLORS[p.hero],.37 if p.hero!=R.BRIDE else .24)
	var power=(1. if c.touring else .68)*(.52 if c.soft else 1.)
	for i in mini(DEPTH,c.count):
		var frame=c.step-i
		if c.soft and frame%3==2:continue
		var k=frame+1943*c.side
		var a=_seed(k)
		var b=_seed(233*k+4)
		var r=_seed(161*k+31)
		var d=1. if k%2 else -1.
		var long_=k%7<2
		var at=p.at_age(i)
		var f:Vector4=p.bearings[at]
		var u=i/(17.+12.*b)
		if u>=1.:continue
		var alpha=smoothstep(.0,.14,u)*(1.-smoothstep(.39,.98,u))
		var lift=(f.w-.48)*(.39 if c.soft else 1.)
		var offset=Vector2(-10.*f.y,7.+24.*r-lift*(33.94 if c.touring else 6.01))
		var x0=SPAN[p.hero]*(.73+.645*a)
		var y0=(c.view.x-f.x)*(1.92+.78*b+.66*u)
		var curl=sin((u*1.8+r*.87)*PI)
		var x=x0+(25.+38.*r)*u+(3.+10.*b)*u*curl
		var pt:Vector2=p.track[at]+offset+Vector2(d*x,y0)
		var w=10.+6.*r if long_ else 2.7+5.*a
		var size=(38.+56.*b if long_ else 5.+21.*b)*(.42+.83*f.z)*(.56+.96*minf(.66,u))
		var gain=(.38+.57*a)*(.57+.52*f.z)*power*alpha
		var tangent=d*(.25+.153*r+.183*curl-.161*u)-.126*f.y
		_stroke(pt,tangent,w,size,hue.lerp(sky,r),gain,1. if long_ else .0,d*(.26+.13*a),r)
	shed=drawn-passing

func flow(p):
	if c.step==last_tick and c.gain==last_gain and c.soft==last_soft:return
	last_tick=c.step
	last_soft=c.soft
	last_gain=c.gain
	visible=c.count>1 and c.gain>.014
	drawn=0
	passing=0
	shed=0
	if visible:
		_pass()
		_slip(p)
	multimesh.visible_instance_count=drawn
