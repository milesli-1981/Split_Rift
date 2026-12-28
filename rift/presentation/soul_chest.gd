extends Node3D
## The sealed wooden pendant stays on the belt, including in flight.
## A returning soul lifts it off the hip. Only the rite raises a full bier.
const Party=preload("res://rift/presentation/wedding_procession.gd")
var guests
const SOURCE=preload("res://rift/models/wedding_chest.glb")
const PAINT=preload("res://rift/presentation/cedar.gdshader")
const Duel=preload("res://rift/game/duel.gd")
const BRIDE=preload("res://rift/game/roster.gd").BRIDE
const CONTACT=Duel.CONTACT[BRIDE]*Duel.STEP
const CLOSE=Duel.ACCENTS[BRIDE][3]*Duel.STEP
const HINGE=Vector3(-.198,.104,.048)
const CLASP=Vector3(.0,.127,.212)
const EYE=Vector3(.0,.626,-.036)
const LOCKED=.216
const RECEIVE=.558
const PROCESSION=1.861
const FIELD=Basis(Vector3.RIGHT,-PI*.25)
var case_:MeshInstance3D
var cover:MeshInstance3D
var lock:MeshInstance3D
var cord:MeshInstance3D
var return_cord:MeshInstance3D
var gate=0.
var release=0.
var prod=0.
var float_out=0.
var shine=0.
var untie=0.
var height=.0
var knee=Vector3.ZERO
var hook=Vector3.ZERO
var exit=Vector3.ZERO
var to_field=false
# The inspection camera may orbit 360 degrees. The charm stays on the
# same hip. Only the flight course can tilt the entire belt in combat.
var field_plane=Basis(Vector3.UP,PI)*FIELD
var limit_at=400.
var rail_y=710.
var rite_start=Vector2(400.,710.)
# Signed seconds relative to a returning soul entering the open box.
var home_age=10.
var handoff_age=10.
var answer=0.
var rattle=0.
var intake=0.
var waiting=0.
var soul_light=.0
var mouth=Vector3.ZERO

func _init():
	name="SoulChest"
	var src=SOURCE.instantiate()
	var finish=ShaderMaterial.new()
	finish.shader=PAINT
	for obj in src.get_children():
		obj.owner=null
		src.remove_child(obj)
		add_child(obj)
		obj.layers=256
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		obj.material_override=finish
		obj.extra_cull_margin=1.24
		match obj.name:
			"Casket":case_=obj
			"Cover":cover=obj
			"Clasp":lock=obj
			"Braid":cord=obj
	src.free()
	return_cord=cord.duplicate()
	add_child(return_cord)
	guests=Party.new(false)
	add_child(guests)

func span(t,a,b,c,d):
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func follow_course(rotation:Basis):
	field_plane=rotation.orthonormalized().transposed()*FIELD

func pose(a,move,t:float):
	var rite:float=a.rite_age
	var f=a.repose.t
	var quiet=a.repose.amount
	var flick=quiet*(span(f,1.463,1.603,1.633,1.866)+.68*span(f,1.811,1.903,1.994,2.188))
	# Two little knocks, a look down. The souls stay inside until X.
	var bid=quiet*span(f,1.244,1.916,2.357,3.041)
	prod=flick
	float_out=span(rite,.015,.316,1.184,1.866)
	untie=span(rite,.144,.301,1.30,CLOSE)
	gate=span(rite,.269,.509,1.012,1.334)
	release=span(rite,.328,.643,.946,1.259)
	var jump=span(rite,.391,.533,.534,.704)
	var slam=span(rite,1.226,1.335,1.357,1.483)
	var pulse=span(rite,.074,.348,.648,1.285)
	var catch_age=handoff_age if rite<.51 else home_age
	var caught=span(catch_age,-.64,-.164,.206,.576)
	var receive=caught
	intake=span(home_age,-.446,-.173,.013,.164)
	var slack=span(home_age,-.529,-.406,.14,.255)
	# Interrupting a catch must not snap the prop back under the dress.
	# Carry its interrupted arc into the invocation, before the latch opens.
	if rite<.51:
		receive*=1.-float_out
		intake=span(handoff_age,-.446,-.173,.013,.164)*(1.-gate)
		slack=span(handoff_age,-.529,-.406,.14,.255)*(1.-untie)
	waiting=receive
	answer=span(home_age,-.024,.049,.083,.343)*(.58 if a.reduced else 1.)
	# The thread stirs, the mouth glows, then the seal takes the last light.
	# Pass the interrupted ember to the rite without replaying the knock.
	var breath=span(catch_age,-.47,-.114,.026,.333)
	var contact=span(catch_age,-.054,.019,.058,.245)
	var after=1.-smoothstep(.0,.263,rite) if rite<.51 else 1.
	soul_light=(.58*breath+.42*contact)*after*(.59 if a.reduced else 1.)
	# Catch the wisp, then bounce once as the lid settles on its stop.
	rattle=span(home_age,-.008,.04,.05,.119)+.39*span(home_age,.134,.173,.186,.276)
	if a.reduced:rattle*=.52
	shine=clampf(.08*flick+.64*pulse+.61*span(rite,.62,CONTACT,.842,1.174)+.63*slam,0.,1.35)
	var radius=1. if not a.reduced else .77
	var grow=smoothstep(.46,.99,float_out)
	height=LOCKED+radius*(.018*bid+.694*grow+.054*jump)
	var aim=a.place("Coffin_Pivot")
	var sway=-.093+.102*move.wind-.21*move.sidestep+.395*(a.slide.x-a.carry.x)+.323*move.turn-.254*move.lift+.273*move.settle
	var nudge=.025*move.breath+.097*move.shock+.085*move.casting+.036*move.drop
	var hang=Basis.from_euler(Vector3(-.188-nudge-.22*move.strain,.256+.204*move.wind,sway))
	var anchor=aim+Vector3(.008,.006,.045)
	var idle=anchor+hang*Vector3(.0,-.065,.045)
	var at=idle-hang*EYE*height
	at.x=clampf(at.x,a.body.position.x+.043,a.body.position.x+.121)
	# In the front close-up let the little knot hang below the fingertips
	# even when the hand bends over it for the two knocks.
	at+=Vector3(-.026,-.017,.021)+Vector3(.073,-.113,.028)*bid+Vector3(.009,.025,.021)*flick
	var pitch=-.201-.256*gate
	var open=Basis.from_euler(Vector3(pitch,-.246-.093*jump,-.16+.154*gate-.036*slam))
	# Defeat scales the entire pivot. Its scale must stay out of the roll.
	var actor_spin=a.pivot.basis.orthonormalized().inverse()
	var focus=Vector3(.938+.103*jump,1.639+.223*jump-.24*move.bowed,.548+.092*move.bowed)
	focus+=a.body.position
	var orbit=sin(PI*float_out)
	# Clear the hanging cuff in front before crossing the outside of her
	# wrist. At the boundary rise above the veil before turning inboard.
	var lower=a.body.position+Vector3(-.087,.743,.728)
	var outer=Vector3(1.009,1.165,.988)+a.body.position
	at=at.bezier_interpolate(lower,outer,focus,float_out)
	# This explicit roll keeps the turn direction fixed across camera cuts.
	var facing=hang.slerp(open,float_out)
	if to_field:
		# One local unit is 68 px at duel scale. Attach to the visible
		# side of the sash, just outside the hit core, through banks and turns.
		var screen=actor_spin*field_plane
		var center=actor_spin*(Vector3.UP*1.10-a.pivot.position)
		var waist=screen.transposed()*(anchor-center)
		var hip=Vector3(-.196+clampf(.22*(waist.x+.125),-.048,.033),
			.032+clampf(.39*(waist.y-.31),-.076,.064),.498)
		anchor=center+screen*hip
		var wind=sin(1.93*t+.47*sin(2.81*t))+.34*cos(t*3.79)
		var lag=clampf(a.carry.x*.68+.8*(a.slide.x-a.carry.x),-1.,1.)
		# Pick the open side once at invocation. Only cross to the other
		# side if the rider subsequently steers into the occupied rail.
		var edge=1.-smoothstep(52.,204.,limit_at)
		if rite_start.x<218.:edge=1.-smoothstep(600.,750.,limit_at)
		var lift=span(rite,.0,.392,1.184,1.828)
		var roll=-.219-.078*wind-.196*lag+.089*move.turn
		var lean=lerpf(roll,-.147+.049*wind,receive)
		lean=lerpf(lean,-.062+.171*gate,grow)+.106*rattle
		lean*=1.-1.76*edge*lift
		var pitch_=-.283+.086*wind+.063*move.lift
		var yaw=-.489+.079*wind+.132*lag
		facing=screen*Basis.from_euler(Vector3(lerpf(pitch_,-.164,maxf(receive,grow)),lerpf(yaw,-.334,grow),lean))
		# The trailing cord settles on its own. Don't shrink a lifted
		# casket before growing it into the full procession.
		var open_scale=smoothstep(.18,.966,caught)
		height=lerpf(LOCKED,LOCKED+radius*(RECEIVE-LOCKED+.027*rattle),open_scale)
		height=lerpf(height,LOCKED+radius*(PROCESSION-LOCKED+.079*jump),grow)
		var knot=hip+Vector3(-.052-.013*wind-.027*lag,-.082-.012*wind+.029*flick,.108)
		var small=knot-screen.transposed()*facing*EYE*LOCKED
		# First swing the pendant clear of her sleeve, then enlarge it.
		# Near a wall it lifts up the same side, never through the hit core.
		var catch_x=maxf(-.994-.047*wind-.045*lag,(25.-limit_at)/68.)
		var wall=1.-smoothstep(47.,95.,limit_at)
		var raised=Vector3(catch_x,.077+.044*wind+.324*wall+.039*rattle,.72+.341*wall)
		var position_=small.lerp(raised,caught)
		position_+=Vector3(-.044*(1.-wall),-.179,.48)*sin(PI*caught)
		# The procession still needs its own wide clearance and full size.
		var left=-1.866-.102*wind-.153*lag
		var right=2.327+.107*wind-.153*lag
		var crossing=sin(PI*edge)
		var up=.773+.105*wind-.132*a.carry.y+.13*jump-.16*edge
		up+=crossing*(1.42 if rite_start.y>=422. else -2.62)
		up=minf(up,maxf(1.35,(rail_y-68.)/68.))
		var full=Vector3(lerpf(left,right,edge),up,1.91+.69*crossing)
		var lift_arc=sin(PI*lift)
		position_=position_.lerp(full,lift)+Vector3(.0,-.544,.65)*lift_arc
		var floor_y=lerpf(835.,884.,smoothstep(358.,422.,limit_at+position_.x*68.))
		position_.y=maxf(position_.y,(rail_y-floor_y)/68.+.62*height)
		at=center+screen*position_
	elif receive>0.:
		var nook=a.body.position+Vector3(.63,1.10,.59)
		var turn=Basis.from_euler(Vector3(-.32,-.36,-.23))
		at=at.lerp(nook,receive)+Vector3(.12*sin(PI*receive),.037*rattle-.175*sin(PI*receive),.37*sin(PI*receive))
		facing=facing.slerp(turn,receive)*Basis(Vector3.BACK,.104*rattle)
		height=lerpf(height,LOCKED+radius*(RECEIVE-LOCKED),receive)
	arrange(at,facing,height,gate+.646*intake,untie+.91*slack)
	if a.face:
		a.face.material_override.set_shader_parameter("casket_light",shine*gate)
		a.face.material_override.set_shader_parameter("soul_light",soul_light)
		if a.is_inside_tree() and (shine>0. or soul_light>0.):
			a.face.material_override.set_shader_parameter("casket_source",a.pivot.to_global(mouth if soul_light>0. else exit))
	guests.near_lid(a,self,move)
	hook=anchor.lerp(a.place("LeftHandMiddle2"),span(rite,.045,.188,.611,1.18))
	knee=case_.transform*EYE
	var width=(.351 if to_field else .276)+.018*bid+.205*float_out+.083*receive
	var dip=.024+.11*receive+.128*float_out if to_field else .044
	_braid(cord,knee,hook,width,.11*orbit,.27*orbit-dip)
	_braid(return_cord,hook,anchor,.227,.07*float_out,-.247)
	for mesh in [case_,cover,lock]:
		mesh.set_instance_shader_parameter("burial",Vector4(shine,rite,answer,.0))
		mesh.set_instance_shader_parameter("catch_fire",soul_light)
		mesh.set_instance_shader_parameter("vigil",Vector4(t,clampf(intake+.56*answer+.19*flick,.0,1.),gate,move.wind))

func _braid(strand:MeshInstance3D,one:Vector3,two:Vector3,width:float,depth:float,dip:float):
	var link=two-one
	strand.visible=link.length_squared()>.00004
	if not strand.visible:return
	var cross_section=Vector3(width,link.length(),width)
	var spin=Basis(Quaternion(Vector3.UP,link.normalized()))
	strand.transform=Transform3D(spin.scaled_local(cross_section),one)
	strand.set_instance_shader_parameter("burial",Vector4(shine,depth,dip,1.))

func arrange(at:Vector3,facing:Basis,size:float,opening:float,clasp:float):
	case_.transform=Transform3D(facing.scaled_local(Vector3.ONE*size),at)
	var swing=Basis(Vector3.UP,-opening*2.105-rattle*.084-prod*.111)
	cover.transform=case_.transform*Transform3D(swing,HINGE-swing*HINGE)
	var pivot=Basis(Vector3.BACK,.55*clasp)*Basis(Vector3.UP,-clasp*1.255)
	lock.transform=cover.transform*Transform3D(pivot,CLASP-pivot*CLASP)
	exit=case_.transform*Vector3(.012,.047,.105)
	mouth=case_.transform*Vector3(.026,.052,.038)
