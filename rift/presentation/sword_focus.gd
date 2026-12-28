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

func temper(age:float,j:int,release:float,low:bool):
	var form=growth(age,j)
	var pulse=(1.-smoothstep(.026,.225,age-FIRST)) if age+.000001>=FIRST else .0
	var gleam=pulse*(.48 if low else 1.)
	var strength=smoothstep(.0,.073,age-.017*j)*(1.-release)
	steel.set_instance_shader_parameter("forming",Vector2(1.-form,gleam)*strength)
	wisps.visible=strength>.004
	if not wisps.visible:return
	wisps.set_instance_shader_parameter("condense",Vector4(form,gleam,strength,float(low)))
	wisps.set_instance_shader_parameter("seed",Vector4(age,j*2.14,length_last,width_last))

func circle(age:float,j:int,release_age:float,player_x:float,depth:float,low:bool):
	visible=age>.017*j
	if not visible:return
	var a=angle(age,j,low)
	var form=growth(age,j)
	var align=smoothstep(.0,DELAY,release_age)
	var span=.095+.556*form
	var width=.025+.070*sqrt(form)
	var center=orbit(age,j,low)
	# Keep the orbit on this side of the seam. Ease inward at the banks.
	var margin=minf(player_x,800.-player_x)
	var narrow=1.-smoothstep(46.,126.,margin)
	center.x=center.x*(1.-.43*narrow)+signf(400.-player_x)*.302*narrow
	var pitch=.27*cos(a)-.91*sin(a)
	var roll=.39*cos(a+.51)+.16*sin(6.2*age+j)
	if release_age>=.0:
		# Sort by lateral position at key-up so adjacent blades never
		# cross on the way to the actual three Duel.cast spawn points.
		var lane=-1
		for k in 3:
			if k==j:continue
			var other=cos(angle(age,k,low))
			if other<cos(a) or (other==cos(a) and k<j):lane+=1
		var dx=clampf(player_x+95.*lane,30.,770.)-player_x
		var target=Vector3(.01*dx,.22-depth,-.33*sqrt(2.)+.22-depth)
		center=center.lerp(target,align)
		span=lerpf(span,.42,align)
		width=lerpf(width,.073,align)
		pitch*=1.-align
		roll*=1.-align
	align_flight(Vector2.UP.rotated(pitch),.5*span,span,width,roll)
	position=center
	shine(age+.277*j,.39+.29*form+.29*align,roll)
	temper(age+maxf(.0,release_age),j,align,low)
