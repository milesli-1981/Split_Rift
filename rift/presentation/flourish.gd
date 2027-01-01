extends Node3D
## The lobby shows a circulating version of each combat technique. All offsets
## are local to the fighter so that orbiting the view preserves contact.
const R=preload("res://rift/game/roster.gd")
const F=preload("res://rift/presentation/form.gd")
const O=preload("res://rift/presentation/ornament.gd")
const Fighter=preload("res://rift/presentation/fighter.gd")
const SwordFocus=preload("res://rift/presentation/sword_focus.gd")
var actor
var hero
var orbits=[]
var cubs=[]
var blades=[]
var trails=[]
const Slipstream=preload("res://rift/presentation/slipstream.gd")
var light
var takeoff=Transform3D.IDENTITY
const Thunder=preload("res://rift/presentation/thunder.gd")
var clouds=[]
var leaves=[]
var fan
var guide
var strings=[]
const Duel=preload("res://rift/game/duel.gd")
const Forge=preload("res://rift/presentation/forge.gd")

func _init(fighter):
	actor=fighter
	hero=actor.hero
	var c=R.COLORS[hero]
	light=O.rune(self,Vector3(0,1.,0),c,1.8,0 if hero==R.SWORD else 2,.0)
	for i in [3,1,5,4,1,3][hero]:
		var n=F.anchor(self)
		orbits.append(n)
		match hero:
			R.SWORD:
				var steel=SwordFocus.new()
				n.add_child(steel)
				steel.show()
				steel.measure(1.395,.117)
				blades.append(steel)
				var wind=Slipstream.new(true)
				steel.steel.add_child(wind)
				trails.append(wind)
			R.BRIDE:
				fan=Fighter.PARASOL.instantiate()
				n.add_child(fan)
				fan.scale=Vector3.ONE*2.39
				var shell=fan.find_children("*","MeshInstance3D",true,false)[0]
				shell.layers=actor.canopy.layers
				shell.material_override=actor.canopy.material_override
				shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				guide=Fighter.GuideLights.new(shell)
			R.SEAL:
				var page=O.paper(n,c)
				page.rotation.x=PI*.5
				leaves.append(page)
				var bolt=Thunder.new(false,false)
				add_child(bolt)
				clouds.append(bolt)
			R.BEAST:cubs.append(F.familiar(n))
			R.FORGE:Forge.bronze(n,Forge.HAMMER)
			R.QIN:
				var song=ShaderMaterial.new()
				song.shader=preload("res://rift/presentation/strings.gdshader")
				song.render_priority=4
				var silk=F.put(n,F.primitive("quad"),song,Vector3(0,-.235,0))
				silk.scale=Vector3(1.53,.79,1.)
				strings.append(silk)
	hide()

func perform(t,prep):
	var hit=t-prep-R.RELEASE[hero]
	visible=t<prep+2.78
	actor.show_scale=1.
	if not visible:return
	var focus=smoothstep(.03,prep-.12,t)*(1.-smoothstep(.0,.49,hit))
	var blink=1.-smoothstep(.0,.37,absf(hit))
	light.position=Vector3(.0,1.0,.26)
	light.scale=Vector3.ONE*(.21+.37*focus+1.22*blink)
	if hero==R.SWORD:
		light.position=actor.pivot.transform*actor.mount.transform*Vector3(.0,.02,-.526)
		O.bright(light,.21*focus+.44*blink,t*5.)
	elif hero==R.QIN:
		light.position=actor.qin_player.contact_position(actor)
		O.bright(light,.21*focus+.36*blink,t*3.)
	else:O.bright(light,.37*focus+.73*blink,t*5.)
	for j in orbits.size():
		var n=orbits[j]
		var d=j*2-1
		var theta=TAU*j/orbits.size()+t*1.51
		var k=hit-j*.08
		var lift=smoothstep(.0,.58,t-.106*j)
		var flash=1.-smoothstep(.11,.57,k)
		var size=lift*flash
		match hero:
			R.SWORD:
				size=_summon(n,j,t,hit)
			R.BRIDE:
				# Pose owns the hand up to release. The same grip position is
				# used to catch the prop after the overhand return.
				if hit<0:
					takeoff=actor.pivot.transform*actor.prop.transform
					takeoff.basis=takeoff.basis.orthonormalized()
					n.visible=false
					continue
				if hit>=Fighter.Grip.STUDIO_CATCH:
					n.visible=false
					continue
				var s=clampf(hit/Fighter.Grip.STUDIO_CATCH,0,1)
				var out=smoothstep(.0,.39,hit)
				var catch=smoothstep(.74,1.,s)
				var dest=actor.pivot.transform*actor.prop.transform
				dest.basis=dest.basis.orthonormalized()
				var path=Vector3(-1.01+.13*sin(6.*s),.935+.11*sin(11*s),.33+.602*sin(PI*s))
				if actor.defer_sleeves:
					var base=takeoff.interpolate_with(Transform3D(Basis(Vector3.RIGHT,.235),path),out)
					n.transform=base.interpolate_with(dest,catch)
					n.position+=Vector3(-.196,.267,.055)*sin(PI*catch)
				else:
					# Follow the palm until the fingertips clear the cylinder.
					# Meet the hand on that same open side during the catch.
					# The ring and little fingers open last. Let the grip ride
					# the palm through the first few frames of the throw.
					var release=smoothstep(.127,.566,hit)
					var approach=1.-smoothstep(1.542,2.196,hit)
					var gap=smoothstep(.092,.226,hit)*(1.-smoothstep(2.075,2.27,hit))
					var travel=release*approach
					var near=dest
					near.origin+=actor.pivot.basis*actor.changes["RightHand"].z*(.174*gap)
					# Round the fingertips on the front of the hand. An arc
					# through the wrist would also swing the rim into her veil.
					var under=smoothstep(.29,.525,hit)*(1.-smoothstep(.89,1.28,hit))
					path+=Vector3(-.126,-.208,.214)*under
					var crest=sin(PI*travel)
					n.position=near.origin.lerp(path,travel)+Vector3(.024,.224,.441)*crest
					var axis=dest.basis.y.slerp(Basis(Vector3.RIGHT,.235).y,travel)
					n.basis=Basis(Quaternion(dest.basis.y.normalized(),axis.normalized()))*dest.basis
					var turn=smoothstep(.0,1.,s)
					n.rotate_object_local(Vector3.UP,2.1*(smoothstep(.04,.46,hit)-turn))
				# A single winding turn. Pause in mid-air, let the
				# canopy lean towards the missing escort, then drift back.
				var listen=smoothstep(.53,1.07,hit)*(1.-smoothstep(1.29,1.78,hit))
				n.rotate(Vector3.FORWARD,.272*listen)
				n.rotate_object_local(Vector3.UP,TAU*(.62*smoothstep(.0,.86,hit)+.38*smoothstep(1.32,2.26,hit)))
				actor.show_scale=0.
				size=1.+.073*out*(1.-catch)
			R.SEAL:
				var age=hit-.22-.107*j
				var u=smoothstep(-.66,-.063,age)
				var pos=Vector3(.99*cos(theta),1.33+.323*sin(theta*2.),sin(theta)*.952)
				var mark=Vector3([-.96,.87,-.64,1.12,-1.05][j],.21+.185*(j%3),.78-sin(2.*j)*.46)
				n.position=pos.lerp(mark,u)+Vector3.UP*.49*sin(u*PI)
				n.rotation=Vector3(-.23,.37*cos(theta),.31*sin(theta))
				size=lift*(.91+.35*u)*(1.-smoothstep(.0,.166,age))
				leaves[j].set_instance_shader_parameter("breeze",Vector3(t,j*2.,u))
				clouds[j].position=mark
				clouds[j].rotation.x=-.265
				clouds[j].scale=Vector3.ONE*.63
				clouds[j].discharge(age,j*2.17+3.1,actor.reduced,.89)
			R.BEAST:
				cubs[j].set_instance_shader_parameter("flight",Vector4(t+j*.47,.0,.0,.8))
				var ang=theta+2.*smoothstep(-.12,.7,k)
				n.position=Vector3(cos(ang)*.98,.5+.66*lift+.4*sin(ang*2.)+maxf(.0,k)*1.4,sin(ang)*.93)
				n.rotation=Vector3(-.22,ang+PI*.5,.18)
				size*=.61
			R.FORGE:
				var u=clampf(hit/1.22,.0,1.)
				var out=sin(PI*u)
				n.position=Vector3(-.486*(1.-u)+1.06*u,1.713+.43*out,.711+2.48*out)
				n.rotation=Vector3(.42+u*TAU*2.,.37*sin(t*8.),.457+out*1.98)
				size=.908*smoothstep(-.039,.084,hit)*(1.-smoothstep(.839,1.,u))
				Forge.heat(n.get_child(0),t,u)
			R.QIN:
				# The studio demonstrates three finger strokes at a fixed tempo.
				var phase=hit-j*Duel.QIN_INTERVAL
				var u=clampf(phase/.81,.0,1.)
				var origin=actor.qin_player.contact_position(actor)
				n.position=origin.lerp(Vector3(.0,origin.y+.026,origin.z+.18),smoothstep(.0,.16,phase))
				n.position+=Vector3(0,-.156*u,1.94*u)
				n.rotation.x=.621-.25*u
				size=(.18+1.41*sqrt(u))*(1.-smoothstep(.45,.81,phase)) if phase>=.0 else .0
				strings[j].set_instance_shader_parameter("song",Vector4(phase,j,1.25+1.55*u,float(actor.reduced)))
		n.visible=size>.005
		n.scale=Vector3.ONE*maxf(.001,size)
		if hero==R.BRIDE and n.visible:
			var pose=n.transform*fan.transform
			var local=pose.affine_inverse()*actor.pivot.transform
			var clear=local*(actor.place("Head")+Vector3.UP*.082)
			var hand=local*actor.place("RightHandMiddle1")
			var pulse=smoothstep(.0,.473,hit)*(1.-smoothstep(1.57,2.26,hit))
			guide.paper.set_blend_shape_value(0,actor.canopy.get_blend_shape_value(0)*(1.-pulse))
			guide.light(pose.basis,actor.guide.clock,lerpf(actor.tow.strike,.94,pulse),blink*.73,1.,actor.reduced,clear,hand)

# The viewer can be rotated and scrubbed. Use the same physical orbit as
# combat in actor space, then clear the bun before the lead sword departs.
func _summon(n:Node3D,j:int,t:float,hit:float)->float:
	var side=[.0,-1.,1.][j]
	var phase=hit-.08*absf(side)
	var held=minf(t,SwordFocus.FIRST)
	var lift=SwordFocus.growth(held,j)
	var align=smoothstep(-SwordFocus.DELAY,.022,hit)
	var surge=smoothstep(-.057,.105,phase)
	var go=maxf(.0,phase)
	var fade=1.-smoothstep(.193,.386,go)
	var ring=SwordFocus.orbit(held,j,actor.reduced)
	var p=Vector3(-ring.x*1.19,1.123+ring.y,-ring.z*1.19)
	var dest=Vector3(-.975*side,[2.222,.857,1.086][j],.17)
	p=p.lerp(dest,align)
	if j==0:p.y+=.28*sin(PI*align)
	p.z+=go*(2.71+20.2*go)
	var heading=Vector3(-.32*ring.x+.56*ring.z,1.,.61-.21*ring.z).normalized()
	heading=heading.slerp(Vector3(.0,-.042*surge,1.).normalized(),align)
	var bank=.23+.46*sin(t*3.86+j*2.4)+.69*align+.293*surge
	n.position=p
	n.basis=Basis.looking_at(heading,Vector3.UP)*Basis(Vector3.BACK,bank)
	var pressure=.28+.26*align+.436*surge
	var size=lerpf(.1+.526*lift,.99-.097*absf(side),align)*smoothstep(.0,.069,t-.017*j)*fade
	blades[j].shine(t+.313*j,pressure,.289*cos(5.1*t+j))
	blades[j].temper(t,j,align,actor.reduced)
	trails[j].flow(t+.216*j,pressure,.24*side,.126*sin(t*3.+j),align*fade,actor.reduced)
	return size
