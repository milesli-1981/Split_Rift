extends "res://rift/presentation/jian.gd"
## These three reflections use the rider's actual steel. No collision,
## independent clock or combat randomness. Lengths are in local world units.
const R=preload("res://rift/game/roster.gd")
const FIRST=R.CHARGE[R.SWORD]
const DELAY=R.RELEASE[R.SWORD]
const MIST=preload("res://rift/presentation/condense.gdshader")
static var mist:ShaderMaterial
var wisps:MeshInstance3D

func _init():
	super()
	if not mist:
		mist=ShaderMaterial.new()
		mist.shader=MIST
		mist.render_priority=2
	wisps=F.put(self,F.primitive("quad"),mist,Vector3.ZERO)
	wisps.extra_cull_margin=1.4
	hide()

static func growth(age:float,j:int)->float:
	return smoothstep(.0,1.,(age/FIRST-.027*j)/(1.-.027*j))

static func angle(age:float,j:int,low:bool)->float:
	# Finish one revolution on the first note, then coast instead of
	# parking at the charge limit. One blade high, two at the flanks.
	var t=age/FIRST-1.
	var phase=TAU*minf(t,.0)-.36*sin(TAU*minf(t,.0))+3.14*maxf(t,.0)
	return -.5*PI-TAU*j/3.+phase*(.51 if low else 1.)

static func orbit(age:float,j:int,low:bool)->Vector3:
	var a=angle(age,j,low)
	var form=growth(age,j)
	var r=.378+.302*smoothstep(.0,.48,age)+.181*form
	var drift=sin(age*3.87+2.16*j)
	# Tilt the physical orbit just enough to separate the front and
	# rear crossings, even on a shallow pass over the roofs.
	return Vector3(r*cos(a),.089+.146*sin(a)+.051*drift,r*sin(a))

func temper(age:float,j:int,release:float,low:bool,flash=.0):
	var form=growth(age,j)
	var pulse=(1.-smoothstep(.026,.225,age-FIRST)) if age+.000001>=FIRST else .0
	var gleam=maxf(pulse,flash)*(.48 if low else 1.)
	var strength=smoothstep(.0,.073,age-.017*j)*(1.-release)
	steel.set_instance_shader_parameter("forming",Vector2(1.-form,gleam)*strength)
	wisps.visible=strength>.004
	if not wisps.visible:return
	wisps.set_instance_shader_parameter("condense",Vector4(form,gleam,strength,float(low)))
	wisps.set_instance_shader_parameter("seed",Vector4(age,j*2.14,length_last,width_last))

func point(age:float,j:int,center:Vector3,pitch:float,span:float,width:float,align:float,low:bool,flash:float):
	var a=angle(age,j,low)
	var form=growth(age,j)
	var roll=.39*cos(a+.51)+.16*sin(6.2*age+j)
	if not low:
		var phase=TAU*(8.46+.19*j)*age+.41*j
		var strain=smoothstep(.38,FIRST,age)*(1.-align)
		pitch+=.039*strain*sin(phase)
		roll+=.068*strain*sin(phase+1.21)
	roll*=1.-align
	align_flight(Vector2.UP.rotated(pitch),.5*span,span,width,roll)
	position=center
	shine(age+.277*j,.39+.29*form+.29*align,roll)
	temper(age,j,align,low,flash)
