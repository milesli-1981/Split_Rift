extends SceneTree
## Projection, state reuse and scrubbing checks for the live presentation.
## No render loop is required. The optional GPU run checks instance data too.
const D=preload("res://rift/game/duel.gd")
const Battle=preload("res://rift/presentation/battle.gd")
const Item=preload("res://rift/presentation/piece.gd")
const Study=preload("res://rift/presentation/study.gd")
const Jian=preload("res://rift/presentation/jian.gd")
const Relic=preload("res://rift/presentation/relic.gd")
const R=preload("res://rift/game/roster.gd")
var tests=0
var errors=0
var largest=.0
var gpu=false

func _initialize():run.call_deferred()
func check(v,label):
	tests+=1
	if not v:
		errors+=1
		if errors<=12:printerr("FAIL ",label)

# Inverse of Realm.lane and the 45-degree orthographic camera. Vertical
# compensation should remain exact, regardless of spell height.
func plane(side:int,v:Vector3)->Vector2:
	return Vector2(800.-800*side+v.x*100.,450.+(v.z-v.y)*70.710678119)

func near(a:Vector2,b:Vector2,what:String):
	var error=a.distance_to(b)
	largest=maxf(largest,error)
	check(error<.004,what+" / "+str(error))

func point(q,view,where:Vector3)->Vector2:
	return plane(q.side,view.blade.steel.global_transform*where)

func projected_steel():
	for lane in 2:
		for j in [-1,0,1]:
			var q=D.Piece.new(2+j,lane,D.SWORD,Vector2(302.74+95*j,677.5))
			q.variant=j
			q.radius=48
			var view=Item.new(q)
			root.add_child(view)
			for i in range(-4,58):
				q.age=i*D.STEP
				q.velocity=Vector2.UP*D.charge_speed(q.age)*(D.PEAK_SPEED if j else 1.)
				q.pos+=q.velocity*D.STEP if i>0 else Vector2.ZERO
				var keep=q.pos
				view.sync(q,.1,i%2==0)
				check(view.visible and view.blade.wake.visible,"preparation and flight")
				check(q.pos==keep,"render moved weapon")
				near(point(q,view,Jian.TIP),q.pos+Vector2.UP*42.,"skill tip")
				near(point(q,view,Jian.END),q.pos+Vector2.DOWN*clampf(q.age*630.,.0,180.),"active span")
			view.free()
		var ex=D.Piece.new(202,lane,D.EXTRA,Vector2(388,414))
		ex.radius=30
		ex.style=R.SWORD
		var sword=Item.new(ex)
		check(sword.blade.tint==Jian.GLINT,"pursuit shares the sword cultivator’s jade finish")
		root.add_child(sword)
		for i in 72:
			var axis=Vector2.DOWN.rotated(i*TAU/72.)
			ex.age=.4+i*D.STEP
			ex.velocity=axis*D.PURSUIT_SPEED*(D.PEAK_SPEED if i%2 else 1.)
			sword.sync(ex,ex.age)
			var tip=point(ex,sword,Jian.TIP)
			var end=point(ex,sword,Jian.END)
			near(tip,ex.pos+axis*59.2,"pursuit tip")
			near(end,ex.pos-axis*56.0,"pursuit hilt")
			check(tip.distance_to(ex.pos)<33.+ex.radius and end.distance_to(ex.pos)<33.+ex.radius,"outside capsule")
		sword.free()

func forge_trails():
	for lane in 2:
		for beat in 3:
			var q=D.Piece.new(42+beat,lane,D.SHOT,Vector2(338,712))
			q.style=R.FORGE
			q.variant=beat
			q.velocity=Vector2.UP*817.
			q.age=.24
			q.pos.y-=q.age*817.
			var v=Item.new(q)
			root.add_child(v)
			for hot in [false,true,false]:
				q.tempered=hot
				for enabled in [true,false]:
					v.paint_trail(q,enabled,hot)
					v.sync(q,q.age,hot)
					check(v.trail.visible==enabled and v.tool.wake.visible!=enabled,"no stacked or missing wakes")
					check(v.tool.body.mesh==(Item.Forge.HAMMER if beat==2 else Item.Forge.CHISEL),"matching bronze mesh")
					if gpu and enabled:
						var pigment=v.trail.get_instance_shader_parameter("pigment")
						check((pigment.x>pigment.z)==hot,"quench and reset trail colour")
			v.free()

func projected_fire():
	var game=D.new(0,1,0,14)
	game.waves=false
	for p in game.pilots:p.fire_timer=20.
	var q=game.send(game.pilots[0],D.ORB,Vector2(665.25,417.52))
	var view=Item.new(q)
	root.add_child(view)
	var last:Vector3
	for k in 93:
		if k:game.advance([{},{}])
		view.sync(q,game.time)
		var tf:Transform3D=view.fire.global_transform
		near(plane(q.side,tf*Vector3(.0,-1.6/8.6,.0)),q.pos,"fire centre")
		near(plane(q.side,tf*Vector3(1./5.6,-1.6/8.6,.0)),q.pos+Vector2(tf.basis.x.x,(tf.basis.x.z-tf.basis.x.y)*.70710678).normalized()*q.radius,"fire radius")
		if k:
			check(last.angle_to(tf.basis.y)<.47,"abrupt change at transfer")
		last=tf.basis.y
		if k==30 or k==51 or k==69:
			var before=view.fire.get_instance_shader_parameter("flow") if gpu else null
			view.sync(q,game.time+72.)
			check(view.fire.global_transform.is_equal_approx(tf),"pause changes plume")
			if gpu:check(before!=null and view.fire.get_instance_shader_parameter("flow")==before,"clock leak")
	view.free()

func returns_across_lanes():
	for hero in 6:
		for lane in 2:
			for depth in 4:
				var kind=D.ORB if depth==0 else D.RETURN
				var final=depth==3
				var sim=D.new(hero,hero,1,94)
				sim.pilots[1-lane].hero=(hero+1)%6
				sim.waves=false
				for pilot in sim.pilots:pilot.fire_timer=20.
				var pt=Vector2(315.,150. if lane==0 else 504.)
				var incoming=sim.make(lane,kind,pt)
				incoming.rally=depth
				incoming.owner=1-lane
				incoming.style=sim.pilots[1-lane].hero
				incoming.radius=D.BASE_RADIUS+D.RADIUS_GAIN*depth
				incoming.scale_hp(3)
				var shot=sim.make(lane,D.SHOT,pt)
				shot.damage=3
				shot.style=R.BRIDE
				sim.advance([{},{}])
				var p=sim.pilots[lane]
				var pair=final and hero==R.BRIDE
				check(incoming.dead and sim.pieces.size()==(2 if pair else 1) and p.returns==int(not final) and p.conversions==int(final),"one return or conversion")
				var q=sim.pieces[0]
				check(q.side==1-lane and q.kind==(D.EXTRA if final else D.RETURN) and q.rally==mini(depth+1,3),"correct receiver and tier")
				check(q.style==hero and q.owner==lane and q.reflected_extra==final,"breaker's art from the first frame")
				check(q.pos+Vector2(q.side*800,0)==pt+Vector2(lane*800,0),"continuous transfer point")
				var entry=q.heading(1.)
				var view=Item.new(q)
				root.add_child(view)
				for k in 62:
					view.sync(q,sim.time,k%2==0)
					var f=view.relay if final else view.fire
					if final and hero==R.BRIDE:
						check(view.lily and not view.thread and view.lily.petals.is_visible_in_tree(),"distinct blooming head")
						near(plane(q.side,view.lily.knot.global_position),q.pos,"fire, bud and lily share the danger centre")
						var state=Item.Lily.timing(q,k%2==0)
						check(is_equal_approx(state.x,q.age) and is_equal_approx(state.y,q.opening_age()) and state.z==1.,"one bloom clock")
						if k==7:check(q.pos.distance_to(q.home)<80.,"split at the impact")
						if k==29:check(q.pos.is_equal_approx(q.start) and state.y>.35,"opens before launch")
						if k==52:check(q.pos.distance_to(q.start)>80.,"already flying laterally")
						if gpu:
							check(view.lily.petals.get_instance_shader_parameter("bloom")==state,"real shader phase")
							view.sync(q,sim.time+71.,k%2==0)
							check(view.lily.knot.get_instance_shader_parameter("claim")==state,"pause cannot advance the bloom")
					if q.transit>0.:
						check(f.is_visible_in_tree() and q.pos.y>=(106. if pair else 114.99),"visible across the HUD")
						var core=f.global_position if final else f.global_transform*Vector3(.0,-1.6/8.6,.0)
						near(plane(q.side,core),q.pos,"unbroken moving core")
						if final:
							var hue=R.COLORS[hero].srgb_to_linear()
							var dye=f.get_instance_shader_parameter("owner_tint")
							check(dye!=null and Vector3(dye.x,dye.y,dye.z).is_equal_approx(Vector3(hue.r,hue.g,hue.b)),"specific transfer tint")
					if final and hero==R.SWORD:
						check(view.blade.is_visible_in_tree(),"sword already visible on the breaker's side")
					sim.advance([{},{}])
				check((q.transit>0.)==pair and not q.dead,"horizontal flight or normal landing")
				check(entry.is_equal_approx(q.heading(1.)) and q.cross(1.).is_equal_approx(q.target if pair else q.start),"aiming cannot bend the completed flight")
				if final:
					q.reflected_extra=false
					q.transit=.31
					view.sync(q,sim.time)
					check(not view.relay.visible,"ordinary pursuit has no return flame")
					if hero==R.SWORD:check(not view.blade.visible,"ordinary sword still waits for the rift")
					if hero==R.BRIDE:check(Item.Lily.timing(q,false).z==0.,"no borrowed cyan fire on a normal paired cast")
				view.free()

func reuse():
	var sim=D.new(0,1,2,642)
	sim.waves=false
	var scene=Battle.new(sim,0)
	root.add_child(scene)
	scene.prime(90)
	var reused={}
	for i in 72:
		var kind=[D.BOLT,D.RETURN,D.ORB,D.ORB][i%4]
		var q=sim.make(i%2,kind,Vector2(400,600))
		q.owner=i%2
		q.style=(i/4)%6
		if kind==D.BOLT and q.style==R.SWORD:q.variant=i%5
		q.radius=12. if kind==D.BOLT else 21.+i%9
		q.velocity=Vector2.DOWN*377.
		q.age=.342+i*.019
		if kind==D.BOLT and q.style==R.QIN:
			var take=floori(float(i)/24.)
			q.variant=[D.QIN_CUT,D.DIZI,D.RIPPLE][take]
			q.velocity=[Vector2(233,574),Vector2(-664,0),Vector2(.8,-.6)][take]
			q.age=.197+take*.11
			q.pos=D.bolt_path(q.start,q.velocity,q.style,q.variant,q.age)
		q.flash=.081 if i%3==2 else .0
		sim.tick+=1
		scene.reduced=i%3==1
		scene.present(.016)
		var item=scene.views[q.uid]
		var key=Item.slot(q)
		check(item.visible and key==item.type_key,"matching visible slot")
		if reused.has(key):check(reused[key]==item,"compatible pool reuse")
		reused[key]=item
		if kind==D.BOLT:
			if q.style==R.SWORD:
				check(item.relic and not item.dart and not item.fire,"old swords occupy their own slot")
				check(item.relic.steel.mesh==Relic.MODELS[q.variant],"reused blade has the right hilt")
				var world=item.relic.steel.global_transform
				near(plane(q.side,world.origin),q.pos,"summoned blade centre")
				near(plane(q.side,world*(Vector3.DOWN*Relic.TIP)),q.pos+Vector2.DOWN*Relic.TIP*100.,"summoned blade tip")
				if gpu:
					var flash=item.relic.wake.get_instance_shader_parameter("flight")
					check(flash.y==1. and is_equal_approx(flash.z,.46 if scene.reduced else 1.),"hostile edge and flash setting")
			elif q.style==R.BRIDE:
				check(item.thread and not item.fire,"lantern throws petals")
			elif q.style==R.SEAL:
				check(item.flutter and not item.fire,"tallies fall from the sky")
			elif q.style==R.FORGE:
				check(item.tool and not item.dart and not item.fire,"ding volleys use hot cinders")
				check(item.tool.core.visible and item.tool.wake.visible,"red rim and iron trail remain visible on reuse")
				if gpu:
					var molten=item.tool.core.get_instance_shader_parameter("flow")
					var alert=item.tool.wake.get_instance_shader_parameter("flow")
					check(molten.y==4. and molten.w==1. and alert.y==2. and alert.z>1.,"hostile ember and warning")
			elif q.style==R.QIN:
				check(item.crest and item.crest.visible and not item.dart and not item.fire,"duet has a dedicated ribbon")
				near(plane(q.side,item.crest.global_position),q.pos,"aligned tip or ring centre")
				var span=D.ripple_size(q.age)+42. if q.variant==D.RIPPLE else (131. if q.variant==D.QIN_CUT else 185.)
				check(is_equal_approx(item.crest.scale.x,span*.02),"reset ribbon bounds")
				if gpu:
					var stroke=item.crest.get_instance_shader_parameter("pluck")
					var mark=item.crest.get_instance_shader_parameter("state")
					var edge=item.crest.get_instance_shader_parameter("shape")
					var size=D.RIPPLE_GAP if q.variant==D.RIPPLE else D.qin_axis(q.velocity,q.variant).length()
					check(stroke.is_equal_approx(Vector4(q.age,q.variant,q.velocity.angle(),3.)),"beat, shape and bearing")
					check(mark.is_equal_approx(Vector4(float(scene.reduced),q.pos.x,q.pos.y,span)),"exact playfield bounds")
					check(is_equal_approx(edge.x,size),"same opening and length on GPU")
			else:
				check(item.dart and not item.fire,"school-specific volley")
				if gpu:
					var data=item.dart.arc.get_instance_shader_parameter("dart")
					check(data.z==q.style and data.w==(2. if q.style==R.BEAST else 1.),"fox fire and hostile tell")
		else:
			check(item.fire!=null,"reflectable plume")
			if gpu:
				var fuel=item.fire.get_instance_shader_parameter("fuel")
				var id=2 if kind==D.RETURN else q.owner
				check(fuel!=null and fuel==Vector4(id,q.owner,float(scene.reduced),0.),"pooled colour or effects mode")
		sim.tick+=1
		sim.pieces.clear()
		scene.present(.016)
		check(not item.visible and scene.views.is_empty(),"stale fire")
	for i in 9:
		sim.tell(&"reflect",0,Vector2(289,223),{"pursuit":i%4==3,"rally":mini(i%4+1,3)})
		scene.present(.024)
	check(not scene.accents.is_empty(),"missing parry cue")
	scene.jump_to(.8)
	check(scene.accents.is_empty() and scene.trails.is_empty(),"scrub left hit light")
	for flash in scene.spare:check(not flash.visible,"leftover hit light")
	sim.tell(&"reflect",0,Vector2(289,223),{"pursuit":false,"rally":1})
	scene.present(.41)
	check(scene.accents.is_empty(),"hit light not retired")
	scene.free()

func lights():
	var sim=D.new(R.SWORD,R.BRIDE,2,643)
	sim.waves=false
	var scene=Battle.new(sim,1)
	root.add_child(scene)
	var at=sim.pilots[0].pos
	var q=sim.make(0,D.ORB,at+Vector2(60,-30))
	q.owner=1
	q.radius=23.
	q.age=.41
	q.velocity=Vector2(86,333)
	var other=sim.make(0,D.RETURN,at+Vector2(-129,20))
	other.age=.55
	other.radius=23.
	other.velocity=Vector2(135,292)
	sim.tick+=1
	scene.present(.016)
	for mat in scene.actors[0].cells:
		var a=mat.get_shader_parameter("lamp_a")
		var b=mat.get_shader_parameter("lamp_b")
		check(a!=null and a.z==1. and a.w>.5,"missing violet reflection")
		check(b!=null and b.z==2. and b.w>0. and b.w<a.w,"secondary reflection")
	for mat in scene.actors[1].cells:
		check(mat.get_shader_parameter("lamp_a")==Vector4.ZERO,"reflection in opposite lane")
	scene.reduced=true
	scene.present(.0)
	for mat in scene.actors[0].cells:
		check(mat.get_shader_parameter("lamp_a")==Vector4.ZERO,"reflection still present on low")
	if gpu:check(scene.views[q.uid].fire.get_instance_shader_parameter("fuel").z==1.,"low switch in frozen frame")
	scene.reduced=false
	scene.present(.0)
	for mat in scene.actors[0].cells:
		check(mat.get_shader_parameter("lamp_a").z==1.,"reflection did not resume")
	sim.pieces.clear()
	scene.jump_to(.0)
	for mat in scene.actors[0].cells:
		check(mat.get_shader_parameter("lamp_a")==Vector4.ZERO,"scrub left reflection")
	scene.free()

func fading_embers():
	var sim=D.new(R.SWORD,R.BRIDE,1,841)
	sim.waves=false
	for pilot in sim.pilots:pilot.fire_timer=20.
	var scene=Battle.new(sim,1)
	root.add_child(scene)
	var centre=Vector2(328.,355.)
	# Same coordinates and tick: the event must identify a particular
	# incoming body. One becomes a return while the other becomes an art.
	for pass_ in 4:
		scene.reduced=pass_==3
		sim.pieces.clear()
		sim.tick+=1
		sim.pilots[0].course.w=.95 if pass_==1 else .12
		var bodies=[]
		for depth in [0,3]:
			var ball=sim.make(0,D.ORB if depth==0 else D.RETURN,centre)
			ball.rally=depth
			ball.owner=1
			ball.age=.516
			ball.radius=D.BASE_RADIUS+D.RADIUS_GAIN*depth
			ball.scale_hp(3)
			ball.velocity=Vector2(17.-depth*16.,318.+depth*102.)
			bodies.append(ball)
		scene.present(.0)
		var expected=Vector2i(2,0) if pass_ in [0,2] else Vector2i.ZERO
		check(scene.river_used==expected,"canal light only below descending flames in low flight")
		if expected.x>0:
			var src=scene.river_glints[0]
			check(src.y>centre.y and src.w>.0 and scene.river_glints[1].z==4.,"reflected heat below trajectory")
		var old=[]
		for q in bodies:
			var view=scene.views[q.uid]
			old.append(view)
			var tail=view.fire.wake
			check((tail!=null and tail.visible)==(not scene.reduced),"live wake / reduced mode")
			if gpu and pass_>0 and pass_<3:
				check(view.fire.get_instance_shader_parameter("burnout")==.0,"pooled flame is hot")
				check(tail.get_instance_shader_parameter("burnout")==.0,"pooled trail is hot")
		var blast=sim.make(0,D.BLAST,centre)
		blast.damage=7
		blast.radius=84.
		sim._collide(blast)
		sim._collide(blast)
		blast.dead=true
		sim.advance([{},{}])
		scene.present(D.STEP)
		check(sim.pieces.size()==2 and scene.views.size()==2,"no collision body attached to ash")
		check(scene.river_used==Vector2i.ZERO,"reflected source lingers in the water")
		check(scene.afterburn.size()==(0 if scene.reduced else 2),"one tail detached per fireball")
		for entry in scene.afterburn:
			check(entry[0] in old and entry[0].visible,"wrong tail retired")
			near(plane(0,entry[0].global_position),centre,"break point")
		if pass_==0:
			scene.present(.047)
			if gpu:
				for view in old:
					var fade=view.fire.get_instance_shader_parameter("burnout")
					check(fade>.0 and fade<1. and view.fire.wake.get_instance_shader_parameter("burnout")==fade,"plume splits")
					scene.present(.0)
					check(view.fire.get_instance_shader_parameter("burnout")==fade,"pause freezes dissipation")
			scene.present(Battle.AFTERBURN_TIME)
		elif pass_==1:
			scene.jump_to(.0)
		elif pass_==2:
			scene.reduced=true
			scene.present(.0)
		check(scene.afterburn.is_empty(),"embers linger after expiry, seek or effects change")
		for view in old:check(not view.visible,"dead hit centre still visible")
	scene.free()

func study():
	var s=Study.new(1,R.SWORD)
	root.add_child(s)
	s.select(2)
	for angle in 4:
		s.point(angle)
		s.seek(1.652)
		var frames=[]
		for n in s.effect.blades:frames.append(n.steel.global_transform)
		s.seek(.0)
		s.seek(2.64)
		s.seek(1.652)
		for j in 3:
			var blade=s.effect.blades[j]
			check(blade.steel.global_transform.is_equal_approx(frames[j]),"non-repeatable pose")
			check(blade.steel.mesh==s.actor.deck.mesh,"wrong prop")
	s.free()

func run():
	gpu=DisplayServer.get_name()!="headless"
	projected_steel()
	forge_trails()
	projected_fire()
	returns_across_lanes()
	reuse()
	lights()
	fading_embers()
	study()
	print("Projectile checks ",tests,", max projection error (px) ",largest,", GPU ",gpu,", errors ",errors)
	quit(1 if errors else 0)
