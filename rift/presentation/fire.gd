extends MeshInstance3D
## A single plume per hazard. Local Y runs back along the trajectory. One
## unit of the material is one collision radius, including in a banked turn.
const D=preload("res://rift/game/duel.gd")
const F=preload("res://rift/presentation/form.gd")
const R=preload("res://rift/game/roster.gd")
const FLAME=preload("res://rift/presentation/cinder.gdshader")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
static var shared:ShaderMaterial
static var stamp_ink:ShaderMaterial
static var ink:ShaderMaterial
static var ribbon:QuadMesh
var wake:MeshInstance3D
var active_fuel:=Vector4(-1.,0.,0.,0.)

func cool(amount:float):
	set_instance_shader_parameter("burnout",amount)
	if wake:wake.set_instance_shader_parameter("burnout",amount)

func _init(transfer=false):
	if transfer and not stamp_ink:
		stamp_ink=ShaderMaterial.new()
		stamp_ink.shader=preload("res://rift/presentation/transfer.gdshader")
		stamp_ink.render_priority=12
	if not shared:
		shared=ShaderMaterial.new()
		shared.shader=FLAME
		shared.render_priority=12
	mesh=F.primitive("quad")
	material_override=stamp_ink if transfer else shared
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# A short section of the actual flight history, in the camera-facing XY
# plane. This also works on the frame immediately after seeking a replay.
func _sample(q:D.Piece,t:float)->Vector2:
	var at=q.pos-q.velocity*t
	if q.flight>0.:
		var local=q.age-t if q.transit<=0. else -q.transit-t
		if local<.0:at=q.cross(maxf(.0,1.+local/q.flight))
		elif q.fall_to.y>.0:at=q.ember_at(local)
		else:at=q.pos-q.velocity*minf(t,q.age)
	return (at-q.pos)*Vector2(.01,-.01)

func _plume(q:D.Piece,r:float,t:float,hue:int,rush:float,age:float):
	if not wake:
		if not ribbon:
			ribbon=QuadMesh.new()
			ribbon.subdivide_depth=31
			ink=ShaderMaterial.new()
			ink.shader=preload("res://rift/presentation/ember_wake.gdshader")
			ink.render_priority=10
		wake=F.put(self,ribbon,ink,Vector3.ZERO)
		wake.extra_cull_margin=6.
	wake.show()
	wake.transform=transform.affine_inverse()*Transform3D(FACE,Vector3.ZERO)
	var reach=.51+.021*mini(q.rally,3)
	if q.flight>0.:
		var sky=clampf(q.flight*271./maxf(100.,q.home.distance_to(q.target)),.088,.355)
		reach=lerpf(sky,reach,smoothstep(.0,.53,q.age) if q.transit<=0. else .0)
	var dt=minf(age,reach)*.125
	for i in 4:
		var a=_sample(q,(2*i+1)*dt)
		var b=_sample(q,(2*i+2)*dt)
		wake.set_instance_shader_parameter(TRACKS[i],Vector4(a.x,a.y,b.x,b.y))
	wake.set_instance_shader_parameter("plume",Vector4(r,t,hue,mini(q.rally,3)))
	wake.set_instance_shader_parameter("breath",Vector2(rush,smoothstep(.0,.105,age)))

const TRACKS=[&"trail0",&"trail1",&"trail2",&"trail3"]

func carry(q:D.Piece,low:bool):
	var incoming=q.transit>.0
	var t=q.flight-q.transit if incoming else q.flight+q.age
	var tangent=q.heading(1.-q.transit/q.flight) if incoming else q.velocity.normalized()
	var rot=FACE*Basis(Vector3.BACK,tangent.angle_to(Vector2.DOWN))
	var size=1.34+.16*smoothstep(.0,.12,t)
	transform=Transform3D(rot.scaled_local(Vector3(size,size,1.)),Vector3.ZERO)
	var dye:Color=R.COLORS[q.style].srgb_to_linear()
	var power=.71 if low else 1.
	# The Bride has a real silk tether and her own moving fire core.
	# Keep the short transfer accents behind the bud, without a second wake.
	if q.style==R.BRIDE:power*=.22*smoothstep(.07,.22,t)*smoothstep(.0,.16,q.transit)
	if not incoming:power*=1.-smoothstep(.0,.155,q.age)
	set_instance_shader_parameter("owner_tint",Vector4(dye.r,dye.g,dye.b,power))
	set_instance_shader_parameter("phase",t+fmod(q.uid*.217,TAU))
	if not low and t>.012 and incoming and q.style!=R.BRIDE:
		_plume(q,.19,t+q.uid*.017,4,.76,t)
		wake.set_instance_shader_parameter("inheritance",Vector3(dye.r,dye.g,dye.b))
		wake.set_instance_shader_parameter("breath",Vector2(.76,smoothstep(.0,.071,t)*smoothstep(.0,.093,q.transit)))
	elif wake:wake.hide()

func fly(q:D.Piece,low:bool):
	var bolt=q.kind==D.BOLT
	var hue=3 if bolt else (2 if q.kind==D.RETURN else q.owner)
	var age:float=q.age
	var tangent:Vector2=q.velocity.normalized()
	var bend=.0
	var crossing=.0
	if bolt:
		# The bell and lantern shots curve. Orient them to the derivative,
		# not the initial direction shared by the rest of their volley.
		var before:=D.bolt_path(q.start,q.velocity,q.style,q.variant,maxf(.0,age-.054))
		var after:=D.bolt_path(q.start,q.velocity,q.style,q.variant,age+.016)
		tangent=before.direction_to(after)
	elif q.flight>0.:
		var arc=1.-q.transit/q.flight
		var entry:Vector2=q.heading(arc)
		if q.transit>0.:
			tangent=entry
			var older:Vector2=(q.pos-q.cross(maxf(.0,arc-.109))).normalized()
			if older.length_squared()>.5:bend=-older.angle_to(entry)
			crossing=1.
			age=q.flight-q.transit
		else:
			var turn=entry.angle_to(tangent)
			var u=smoothstep(.0,.116,q.age)
			tangent=entry.rotated(turn*u)
			bend=-turn*sin(PI*u)*.76
			crossing=1.-u
			age+=q.flight
	if tangent.length_squared()<.5:tangent=Vector2.DOWN
	var r:float=q.radius*.01

	var rot:=FACE*Basis(Vector3.BACK,tangent.angle_to(Vector2.DOWN))
	transform=Transform3D(rot.scaled_local(Vector3(5.6*r,8.6*r,1.)),rot.y*(1.6*r))
	var impact=clampf(q.flash/.095,.0,1.)
	# Compress only the flame along its tangent, keeping the hit centre fixed.
	if impact>0. and not bolt:
		var squeeze=impact*impact
		scale_object_local(Vector3(1.+.18*squeeze,1.-.22*squeeze,1.))
		position-=rot.y*(1.6*r*.22*squeeze)
	var seed=fposmod(q.uid*.61803399,1.)*9.71
	set_instance_shader_parameter("flow",Vector4(age+seed,smoothstep(.0,.152,age),bend,impact))
	var rush=.0
	if not bolt:
		rush=lerpf(smoothstep(265.,940.,q.velocity.y),.33,crossing)
	var fractures=1.-float(q.hp)/maxi(1,q.max_hp)
	set_instance_shader_parameter("temper",Vector3(mini(q.rally,3),rush,fractures))
	if not bolt and not low and age>.012 and r>.14:
		_plume(q,r,age+seed,hue,rush,age)
	elif wake:wake.hide()
	var fuel:=Vector4(hue,q.owner,float(low),crossing)
	if active_fuel!=fuel:
		active_fuel=fuel
		set_instance_shader_parameter("fuel",fuel)
