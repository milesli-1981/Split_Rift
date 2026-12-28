extends SceneTree
## Structural checks for projective scenery in both lanes. Deliberately
## vary camera pitch, weather and character altitude independently.
const C=preload("res://rift/stages/course.gd")
const Passage=preload("res://rift/stages/passage.gd")
const H=preload("res://rift/stages/highlands.gd")
const Street=preload("res://rift/stages/street.gd")
var n=0
var faults=0
var peak=.0
var error=.0

func _initialize():run.call_deferred()

func check(value:bool,label:String):
	n+=1
	if not value:
		if faults<12:printerr("FAIL ",label)
		faults+=1

func _optics():
	# A ray that passes through the centre of an actor's body must
	# become the combat camera's forward axis at *every* screen position.
	for stage in 4:
		for lane in 2:
			var c=C.new(stage,lane)
			for mode in 4:
				c.touring=mode>=2 and lane==0
				c.soft=mode%2==1
				for h in [.035,.39,.965]:
					c._orient(351.,h)
					for at in [Vector2(27,22),Vector2(756,99),C.PIVOT,Vector2(12,806),Vector2(735,891)]:
						var delta=(at-C.PIVOT)*c.bend.x
						var ray=Vector3(-delta.x,(c.pitch.x+delta.y*c.pitch.y)*sqrt(.5),(c.pitch.y-delta.y*c.pitch.x)*sqrt(.5))
						var axes=c.attitude(at)
						check((axes*ray.normalized()).distance_to(C.VIEW)<.0007,"sight direction at "+str(at))
						check(absf(axes.determinant()-1.)<.00001 and axes.is_equal_approx(axes.orthonormalized()),"no anisotropic scale")
						for depth in [-337.,-225.,-95.,-58.]:
							var den=c.pitch.x+delta.y*c.pitch.y
							var x=(at.x-C.PIVOT.x)*(c.pitch.x/c.view.z-2.*depth*c.bend.x)/den
							var row=((at.y-C.PIVOT.y)/c.view.z+depth*(c.pitch.y-delta.y*c.pitch.x))/den
							check(c.space(x,row,depth).distance_to(at)<.002,"cloud plane round trip")
			c.gain=.0
			check(c.attitude(Vector2(89.,51.))==Basis.IDENTITY,"no camera offset while covered")

func _fixtures():
	var hills=H.FIELD
	check(hills.planes.size()==160 and hills.planes[0].get_size()==Vector2i(160,208),"ridge volume dimensions")
	check(hills.emitters.size()==H.FORMS.size() and hills.emitters[H.SHRINE].size()==3,"two fires and an offering lamp")
	check(hills.volume()==hills.volume(),"single volume throughout the passes")
	var river=C.new(1,0)
	river.active=true
	river.altitude=.045
	river.lamplight(Vector2(456.,518.),.83)
	check(river.light_at(Vector2(512.,518.)).x<-.28 and river.light_at(Vector2(412.,518.)).x>.28,"lamp illuminates opposite cheeks on opposite sides")
	check(river.light_at(Vector2(89.,71.))==Vector3.ZERO,"a distant lamp leaves the mask alone")
	var field=Street.SKY
	check(field.planes.size()==264,"three depth blocks")
	check(field.emitters.size()==Street.FORMS.size(),"light lists per mesh")
	check(field.volume()==field.volume(),"one volume for both pilots")
	for i in Street.FORMS.size():
		var lamps=field.emitters[i]
		check(lamps.size()==[3,2,4,2,10,1,0,3,0,2,0,1][i],"lamp count "+str(i))
		for p in lamps:
			var texel=(Vector3(p.x,p.y,p.z)+Vector3(2.,.36,2.2))*20.
			var x=floori(texel.x)+(i%2)*88
			var y=floori(texel.y)+(i/2%2)*72
			var z=floori(texel.z)+i/4*88
			var q=field.planes[z].get_pixel(x,y)
			check(q.b>.14 and q.a>.02,"emitter inside own light field "+str(i))
	var data=Street.FORMS[Street.WILLOW].surface_get_arrays(0)
	var dark=0
	var leaves=0
	var tips=0
	for i in data[Mesh.ARRAY_TEX_UV2].size():
		var tag=roundi(data[Mesh.ARRAY_TEX_UV2][i].x)
		if tag==10:dark+=1
		if tag==8:
			var u=data[Mesh.ARRAY_COLOR][i].a
			if u<.001:leaves+=1
			if u>.84:tips+=1
	check(dark>100 and leaves>500 and tips>80,"wood distinct from willow hinges and leaf tips")
	for model in [2,4]:
		var t=Passage.MODEL[model].surface_get_arrays(0)
		var wood=0
		var pivots=0
		var leaf=0
		for flags in t[Mesh.ARRAY_TEX_UV2]:
			match roundi(flags.x):
				0:wood+=1
				10:leaf+=1
				14:pivots+=1
		check(wood>200 and pivots>90 and leaf>960,"solid wood, hinged shoots and independent leaves")

func _lamps():
	var tree=Passage.new(1)
	root.add_child(tree)
	for lane in 2:
		var c=C.new(1,lane)
		c.active=true
		for j in 4:
			var slot=j+4*lane
			for entry in Passage.BOUGHS[j]:
				var edges=C.River.banks(entry.x)
				var root_x=(edges.x if entry.y<.0 else edges.y)+entry.y
				var frame=Transform3D.IDENTITY
				for mode in 4:
					c.touring=mode>=2 and lane==0
					c.soft=mode%2==1
					for h in [.035,.44,.965]:
						c.altitude=h
						for row in [-139.,.0,179.]:
							c._orient(entry.x+row,h)
							c.count=0
							tree._lamp(c,slot,.417)
							var maple=tree.props[slot+8]
							var lamp=tree.props[slot]
							var base:Vector3=maple.get_instance_shader_parameter("socket")
							if frame==Transform3D.IDENTITY:frame=maple.transform
							check(maple.visible and lamp.visible,"both parts visible")
							check(signf(base.x)==signf(entry.y) and absf(base.x)>76.,"room to read the rider under a still lamp")
							check(maple.transform.is_equal_approx(frame),"no stretch with view angle")
							var stem=maple.transform*Passage.ROOT
							var root_location=base+Vector3(stem.x*100.,stem.z*70.710678,stem.y*70.710678)
							check(absf(root_location.x-root_x-c.line(row))<.002 and absf(root_location.y-row)<.002 and absf(root_location.z+1.)<.002,"fixed roots")
							var contact=Vector2(base.x-c.line(base.y),base.y-c.view.x)
							c.count=45
							c.track.fill(contact-Vector2(76.,-28.))
							c.force.fill(1.)
							c.hull=Rect2(c.track[0],Vector2.ONE)
							var old=lamp.transform
							tree._lamp(c,slot,2.147)
							peak=maxf(peak,absf(tree.swings[slot]))
							check(not lamp.transform.is_equal_approx(old),"gust swings lamp")
							check(maple.transform.is_equal_approx(frame),"no stretch with swing")
							var pin=maple.transform*Passage.KNOT
							var hook=lamp.transform*Passage.CORD
							check(pin.distance_to(hook)<.000004,"knot coincident in 3D")
							check(base.is_equal_approx(lamp.get_instance_shader_parameter("socket")),"single socket")
							var p=lamp.position
							var point=c.space(base.x+100.*p.x,base.y+70.710678*p.z,base.z+70.710678*p.y)
							var delta=point.distance_to(tree.lamps[slot])
							error=maxf(error,delta)
							check(delta<.002,"projection of actual swinging shade")
							if row==.0 and h==.44:
								tree.curtain[lane]=.36
								var swung=lamp.transform
								tree._lamp(c,slot,2.147)
								check(lamp.transform.is_equal_approx(swung) and maple.transform.is_equal_approx(frame),"casting never stretches the tree or the lamp")
								tree.curtain[lane]=.0
	tree.free()

func _grove():
	var tree=Passage.new(2)
	root.add_child(tree)
	var c=C.new(2,0)
	for j in H.TREES.size():
		var item=H.TREES[j]
		for row in [-156.,-17.,222.]:
			c._orient(item[0]+row,.09)
			tree._bank(c,j,1.4)
			var graft=H.graft(H.station(c,item),item)
			var bough=tree.props[j]
			check(graft.is_equal_approx(bough.get_instance_shader_parameter("socket")),"branch linked to a real laurel")
			check((bough.transform*Vector3(-.082,.018,.008)).length()<.00001,"branch heel stays at socket")
			check(absf(graft.y-row)<16.,"no second travel speed")
	tree.free()

func _airspace():
	var birds=Passage.new(0)
	root.add_child(birds)
	for lane in 2:
		var c=C.new(0,lane)
		var slot=lane*5
		c._orient(609.,.037)
		birds._flight(c,3.29)
		var b=birds.props[slot]
		var shape=b.basis
		var low:Vector3=b.get_instance_shader_parameter("socket")
		var view:Vector4=b.get_instance_shader_parameter("lens")
		var p=c.space(low.x,low.y,low.z)
		c._orient(609.,.937)
		birds._flight(c,3.29)
		var high:Vector3=b.get_instance_shader_parameter("socket")
		check(low.is_equal_approx(high) and low.z>20.,"same flight path above the valley")
		check(b.basis.is_equal_approx(shape),"camera pitch cannot roll or resize the bird")
		check(b.get_instance_shader_parameter("lens")!=view and p.distance_to(c.space(high.x,high.y,high.z))>9.,"bird projected through the route lens")
	birds.free()

func _basalt():
	var cliffs=H.new(3)
	var chain=Passage.new(3)
	root.add_child(cliffs)
	root.add_child(chain)
	check(cliffs.shapes.size()==12 and cliffs.footings.size()==24,"basalt shadow slots per half")
	for lane in 2:
		var c=C.new(3,lane)
		c.active=true
		for i in H.EMBERS.size():
			var entry=H.EMBERS[i]
			var ground_phase=Vector2.ZERO
			var closest=Vector2.ZERO
			for lap in [0,1,2,6,10]:
				c._orient(entry[0]+lap*4.*C.BASALT_RUN,.47)
				cliffs.flow(c)
				var site=H.station(c,entry)
				var base=cliffs.footings[lane*12+i]
				check(absf(site.y)<.003 and absf(base.y)<.003,"same route as the floor at lap "+str(lap))
				check(base==cliffs.groups[lane][i].get_instance_shader_parameter("base"),"rock and contact share position")
				var phase=c.terrain(Vector2(entry[1],site.y-c.view.x))
				var pylons=Vector2.ZERO
				for j in 2:
					var slot=j+2*lane
					chain._chain(c,slot,1.04)
					var link=chain.links[slot]
					var x=signf(entry[1])*Passage.Markers.POST_SPAN
					var delta=Vector3(x,.0,.03*sin(x*1.4)).rotated(Vector3.UP,link.z)
					pylons[j]=link.y+delta.z*70.710678-site.y
					if entry[2]==H.SHRINE:check(absf(pylons[j])>137.,"shrine clear of the chain tower")
				if lap==0:
					ground_phase=phase
					closest=pylons
				check(phase.distance_to(ground_phase)<.0001 and pylons.distance_to(closest)<.01,"chain and crater stay in phase")
	cliffs.free()
	chain.free()

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	_optics()
	_fixtures()
	_lamps()
	_grove()
	_airspace()
	_basalt()
	for x in range(-557,558,7):
		check(C.Terrain.bank(x,C.Terrain.SECTIONS[1]).y==.0,"flat water")
	print("Landscape checks ",n," failures ",faults," peak swing ",peak," max anchor error in pixels ",error)
	quit(1 if faults else 0)
