extends Node3D
## Hold the centre fixed on the health marker. Only the hanging ornaments
## follow through after a volley. Previews, replay and live share this pose.
const F=preload("res://rift/presentation/form.gd")
const R=preload("res://rift/game/roster.gd")
const O=preload("res://rift/presentation/ornament.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const Peak=preload("res://rift/presentation/sword_peak.gd")
const ORDER=[null,preload("res://rift/models/mourning_light.res"),preload("res://rift/models/storm_tally.res"),preload("res://rift/models/moon_fox.res"),null,preload("res://rift/models/old_bell.res")]
const MAT=preload("res://rift/presentation/effigy.gdshader")
const GLOW=preload("res://rift/presentation/aureole.gdshader")
static var enamel:ShaderMaterial
static var sky:ShaderMaterial
var soul:MeshInstance3D
var aura:MeshInstance3D
var seat:Node3D
var steel=[]
var style:int
var mountain:Peak

func _init(who:int):
	style=who
	basis=FACE
	if who==R.SWORD:
		mountain=Peak.new()
		add_child(mountain)
		seat=mountain.seat
		return
	if not enamel:
		enamel=ShaderMaterial.new()
		enamel.shader=MAT
		enamel.set_shader_parameter("script",O.WRITING)
		sky=ShaderMaterial.new()
		sky.shader=GLOW
		sky.render_priority=-6
	seat=F.anchor(self)
	aura=F.put(self,F.primitive("quad"),sky,Vector3(0,.0,-.64),Vector3(3.32,2.779,1.))
	if who!=R.FORGE:
		soul=F.put(seat,ORDER[who],enamel,Vector3(.0,.0,.0))
	match who:
		R.BRIDE:
			soul.rotation.x=-.14
		R.BEAST:
			soul.scale=Vector3.ONE*1.084
		R.FORGE:
			var dial=preload("res://rift/models/dial.glb").instantiate()
			seat.add_child(dial)
			dial.scale=Vector3.ONE*1.6
			dial.rotation.x=.756
			for d in [-1.,1.]:
				for i in 3:
					var holder=F.anchor(seat)
					holder.rotation.z=d*(i+.5)*PI/3.
					var guard=F.anchor(holder,Vector3(.16,.592,-.123))
					guard.basis=Basis(Vector3.BACK,.96)*Basis(Vector3.RIGHT,-PI*.5)
					var blade=O.sword(guard,R.COLORS[R.FORGE])
					blade.measure(.74,.106)
					steel.append(blade)
			F.piece(seat,"stone",Vector3(.0,.0,.239),Vector3.ONE*.246,Color("45c0c2"),.43)
		R.QIN:soul.rotation.x=-.225

func watch(q,low:bool):
	if mountain:
		mountain.watch(q,low)
		return
	var t=q.age
	var ready=smoothstep(-.48,.0,t-q.next_hit) if not q.salvo.is_empty() else .0
	var impulse=1.-smoothstep(.0,.461,t-q.next_hit+1.28) if q.step>0 else .0
	var f=1.0 if not low else .431
	var ink=Vector4(t,q.flash*7.*f,ready*f,impulse*f)
	var c=R.COLORS[style].srgb_to_linear()
	aura.set_instance_shader_parameter("spirit",Vector4(t,style,ready*f,impulse*f))
	aura.set_instance_shader_parameter("glow",Vector4(c.r,c.g,c.b,q.flash*12.*f))
	aura.scale=Vector3(3.42,2.94,1.)*(1.+.119*ready+.33*impulse)
	if soul:soul.set_instance_shader_parameter("breath",ink)
	var drift=.113*sin(t*2.63)
	seat.rotation=Vector3(.073*sin(t*3.),drift,.036*cos(t*2.83))
	seat.position.y=.029*sin(t*3.75)+.126*impulse
	seat.scale=Vector3.ONE*(1.+.092*ready-.06*impulse)
	match style:
		R.BRIDE:seat.rotation.z+=.137*cos(t*2.)+.121*impulse
		R.SEAL:seat.rotation.y*=1.87
		R.BEAST:seat.rotation.z+=.14*sin(t*2.37)
		R.FORGE:
			seat.rotation.z=t*1.31+.192*sin(t*4.91)
			for blade in steel:blade.shine(t,.61+.36*ready)
		R.QIN:
			seat.rotation.z+=.372*impulse-.263*ready
			seat.position.x=.122*sin(seat.rotation.z)
