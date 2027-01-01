extends Node3D
const Epilogue=preload("res://rift/presentation/epilogue.gd")
const Flourish=preload("res://rift/presentation/flourish.gd")
const R=preload("res://rift/game/roster.gd")
const Realm=preload("res://rift/stages/realm.gd")
const Actor=preload("res://rift/presentation/fighter.gd")
var stage
var actor
var hero=-1
var clock=0.0
var changing=0.0
var spin=0.0
var target_yaw=.0
var spin_time=0.0
var demo_age=100.0
var rest_age=.0
var rest_mix=.0
var demo_effect
var easy=false
var celebration=false
var ending:Epilogue
var victorious=true
var finish_reason:StringName
var page_home:Transform3D

func _init(index:int,who:int,reduced=false,winner=false,won=true,reason:=&"ko"):
	victorious=won
	finish_reason=reason
	celebration=winner
	easy=reduced
	stage=Realm.new(index,true,true)
	add_child(stage)
	page_home=stage.backdrop.transform
	stage.env.glow_enabled=not easy
	stage.paper.set_shader_parameter("center",5.28 if celebration else 6.92)
	pick(who)

func pick(who:int):
	if actor:actor.free()
	stage.camera.size=9.
	stage.backdrop.transform=page_home
	stage.paper.set_shader_parameter("wake_offset",Vector2.ZERO)
	hero=who
	actor=Actor.new(hero)
	actor.reduced=easy
	add_child(actor)
	demo_effect=Flourish.new(actor)
	actor.add_child(demo_effect)
	actor.scale=Vector3.ONE*[2.68,2.135,2.36,1.93,2.15,2.54][hero]
	changing=0.0
	rest_age=.0
	rest_mix=.0
	demo_age=100.0
	target_yaw=[.52,.22,.36,.30,.34,.47][hero]
	spin=target_yaw-(1.12 if celebration else .37)
	spin_time=0.0
	if celebration:ending=Epilogue.new(self,victorious,finish_reason)
	update_pose(0.0)

func orbit(angle:float):
	spin+=angle
	spin_time=4.0

func update_pose(dt:float):
	clock+=dt
	demo_age+=dt
	spin_time-=dt
	changing+=dt
	stage.drift(clock)
	if ending:
		ending.present(self,dt)
		return
	if spin_time<=0:spin=lerp_angle(spin,target_yaw+sin(clock*.69)*.118,1.-exp(-dt*3.2))
	actor.rotation.y=spin
	var ramp=smoothstep(.0,.38,changing)
	var lift=sin(clock*1.67)*.045
	# Leave room for the underside of the cloud when it tilts towards the page.
	var down=[-2.32,-2.31,-2.226,-2.11,-1.87,-2.37][hero]
	var center=-2.72 if celebration else (-1.394 if hero==R.BEAST else -1.08)
	actor.position=Vector3(center-.42*(1-ramp),down+lift-.22*(1-ramp),0)
	var prep=R.CHARGE[hero]
	var beat=demo_age
	if hero==R.BRIDE:
		var release=prep+R.RELEASE[hero]
		beat=release+Actor.Grip.rehearsal(demo_age-release)
	var held=smoothstep(.0,.88,beat)*(1.-smoothstep(prep,prep+.14,beat))
	var cast=beat-prep if beat>=prep else 10.
	if not celebration:
		var return_at=prep+(2.87 if hero==R.BRIDE else 1.04)
		if beat<return_at:
			rest_mix=maxf(.0,rest_mix-dt*3.8)
			if rest_mix<=.0:rest_age=.0
		else:
			rest_age+=dt
			rest_mix=minf(1.,rest_mix+dt*1.83)
		actor.repose.sample(hero,rest_age,smoothstep(.0,1.,rest_mix))
	actor.pose(clock,Vector2.ZERO,held,cast,0,0,10,dt,clock if celebration else -1.)
	if hero==R.SWORD:_keep_blade_in_view()
	demo_effect.perform(beat,prep)
	if hero==R.BRIDE:actor.prop.visible=actor.show_scale>.005

func _keep_blade_in_view():
	# Measure the rigid steel in camera space. Orbiting the whole model
	# keeps the feet welded to the same full-size blade at every angle.
	var cam:Camera3D=stage.camera
	var view=Transform3D(cam.basis,stage.origin).affine_inverse()
	var deck:Transform3D=view*actor.transform*actor.pivot.transform*actor.mount.transform
	var tip=deck*Actor.Jian.TIP
	var end_=deck*Actor.Jian.END
	var span=absf(tip.x-end_.x)
	var broad=smoothstep(4.42,7.62,span)
	var fit=1.-(.09 if celebration else .16)*broad
	var center_x=(tip.x+end_.x)*.5
	var lo=.51 if celebration else 3.55
	var hi=7.78 if celebration else 10.19
	var mid=lerpf(8.+center_x*fit,(hi+lo)*.5,broad)
	mid=clampf(mid,lo+.5*span*fit,hi-.5*span*fit)
	var pan=center_x-(mid-8.)/fit
	var lower_limit=7.40 if celebration else 7.68
	var rise=maxf(.0,4.50-minf(tip.y,end_.y)*fit-lower_limit)
	var shift=cam.basis.x*pan-cam.basis.y*rise/fit
	cam.size=9./fit
	cam.position=stage.origin+shift
	var page=page_home.scaled_local(Vector3(1./fit,1.,1./fit))
	page.origin+=shift
	stage.backdrop.transform=page
	var shadow=Vector2(8.+(deck.origin.x-pan)*fit,4.87-deck.origin.y*fit-rise)
	stage.paper.set_shader_parameter("wake_offset",shadow-(Vector2(ending.center,7.41) if ending else Vector2(6.92,7.21)))
