extends SceneTree
## Check the actual imported rig, the six shots, and the pose sent over LAN.
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Idol=preload("res://rift/presentation/effigy.gd")
const Fox=preload("res://rift/presentation/moon_fox.gd")
const Board=preload("res://rift/network/board.gd")
const STILL={"fire":false}
var checks=0
var errors=0

func check(ok:bool,label:String):
	checks+=1
	if ok:return
	errors+=1
	if errors<9:printerr("FAIL ",label)

func _initialize():run.call_deferred()

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	var s=D.new(R.BEAST,R.SEAL,1,858)
	s.waves=false
	s.practice=true
	s.passive=true
	s.summon(s.pilots[0])
	var q=s.pieces[0]
	var idol=Idol.new(q.style)
	root.add_child(idol)
	var fox=idol.moon_fox
	var other=Fox.new()
	root.add_child(other)
	check(idol.zither==null and fox.seat==idol.seat and fox.lights.size()==2,"one fox with two flames")
	check(other.fox!=fox.fox and other.fox.mesh==fox.fox.mesh,"independent poses share the mesh")
	check(fox.plumes.size()==9 and fox.layers.size()==13,"body, coat, nine plumes, moon and haze")
	var tags={}
	var tips={}
	check(fox.fox.material_override.get_shader_parameter("pelt")==Fox.PAINT,"painted coat bound on body")
	check(fox.crescent.material_override.get_shader_parameter("pelt")==Fox.PAINT,"ivory crescent uses painted source")
	var stack=[]
	var roots=[]
	for part in [fox.fox,fox.silver,fox.crescent]+fox.plumes:
		var data=part.mesh.surface_get_arrays(0)
		var coords=data[Mesh.ARRAY_TEX_UV]
		check(coords.size()==data[Mesh.ARRAY_TEX_UV2].size(),"continuous fur coordinates "+part.name)
		var tail=fox.plumes.find(part)
		var expected=tail+9
		if tail>=0:
			check(part.material_override.get_shader_parameter("pelt")==Fox.PAINT,"paint on plume %d"%tail)
			var uv2=data[Mesh.ARRAY_TEX_UV2]
			var comb=data[Mesh.ARRAY_COLOR]
			var solid=false
			var veil=false
			var fine=false
			var mapped=comb.size()==uv2.size()
			for j in comb.size():
				var seed=roundi(comb[j].b*16.)
				var uv=uv2[j]
				if uv.y>1.5:uv.y-=2.
				if uv.x<.0 or uv.x>1. or uv.y<.0 or uv.y>1.:mapped=false
				if seed>=9 and seed<=13:fine=true
			check(mapped and fine,"independent comb and painted coordinates %d"%tail)
			for pair in uv2:
				if pair.y<1.5:solid=true
				else:veil=true
			check(veil and solid==(tail==8),"one full brush, eight wisps")
		var branch={}
		var base=Vector3.ZERO
		var samples=0
		for j in coords.size():
			var uv=coords[j]
			var k=roundi(uv.x)
			tags[k]=true
			branch[k]=true
			if uv.y>.94:tips[k]=true
			if uv.y<.001:
				base+=data[Mesh.ARRAY_VERTEX][j]
				samples+=1
		if tail<0:continue
		check(branch.size()==1 and branch.has(expected) and tips.has(expected),"attached tip %d"%tail)
		check(samples>0,"root %d"%tail)
		if samples:roots.append(base/samples)
		stack.append(part.material_override.render_priority)
		check(part.mesh==other.plumes[tail].mesh and part!=other.plumes[tail],"independent plume %d"%tail)
	for p in roots:check(p.distance_to(Vector3(.52,-.11,-.053))<.42,"root inside haunch")
	for k in [1,2,6,7,8,18,19,21,22,24,25,26]:check(tags.has(k),"limbs, eyes, ears, blaze, moon, motes, nose and jaw %d"%k)
	var mid=fox.crescent.material_override.render_priority
	check(stack.size()==9 and stack[2]<mid and mid<stack[3],"crescent between two moving layers")
	check(fox.silver.material_override.render_priority>stack[-1],"mantle in front of the tails")
	var frames={}
	var gathered=false
	var seen=0
	var total=0
	var locked=[]
	for i in 610:
		s.advance([STILL,STILL])
		if q.dead:break
		var state=s.rng.state
		idol.basis=Basis.from_euler(Vector3(.03,.08,-.13)*sin(.032*i))*Idol.FACE
		idol.watch(q,false)
		other.watch(q,true)
		check(fox.seat.transform.is_equal_approx(other.seat.transform),"same pose under reduced FX")
		check(s.rng.state==state and q.radius==53 and q.max_hp==0,"unchanged gameplay")
		var entries=Board.snapshot(s,true).pieces.filter(func(item):return item[0]==q.uid)
		check(entries.size()==1 and entries[0].size()==8 and entries[0][6][2]==R.BEAST,"one fox in network snapshot")
		if entries.size()!=1:break
		var frame=entries[0][7]
		check(frame==Board.volley_frame(q) and frame>=0 and frame<60,"correct pose on LAN")
		frames[frame]=true
		var beat=(q.step if not q.salvo.is_empty() else maxi(0,q.step-1))%3
		check(floori(frame/20.)==beat,"wind-up and launch agree on the gesture")
		if DisplayServer.get_name()!="headless":
			var cue=fox.fox.get_instance_shader_parameter("beat")
			check(cue[beat]==1. and is_equal_approx(cue.x+cue.y+cue.z,1.),"one active gesture on the mesh")
			var wake=fox.plumes[7].get_instance_shader_parameter("wake_pose")
			check(wake.is_equal_approx(Fox.gesture(q,.143)),"seekable tail follow-through")
		var act=Fox.gesture(q)
		if act.x>.99:gathered=true
		for j in 2:
			var light=fox.lights[j]
			check(light.visible==(q.salvo.size()==6),"flame only during wind-up")
			if not light.visible:continue
			if DisplayServer.get_name()!="headless":
				check(light.get_instance_shader_parameter("dart").w==2.,"cold foxfire on both anchors")
			# .258 is the centre of the emitted light in dart.gdshader.
			var local=light.transform*Vector3(.0,.258,.0)
			var screen=Idol.FACE.inverse()*(idol.basis*local)
			var pos=q.pos+Vector2(screen.x,-screen.y)*100.
			check(pos.distance_to(q.salvo[j*3][0])<.001,"banked view matches locked origin")
			for m in 3:check(pos.distance_to(q.salvo[3*j+m][0])<.001,"three paths per flame")
		if not q.salvo.is_empty():
			if locked.is_empty():locked=q.salvo.duplicate(true)
			check(locked==q.salvo and entries[0][6].size()==9,"six stable paths")
		if q.step!=seen:
			var born=s.pieces.filter(func(p):return p.kind==D.BOLT and p.age==0. and p.style==R.BEAST)
			check(gathered and act.y>.99 and frame%20==15 and floori(frame/20.)==seen%3,"crouch then pounce on release")
			check(born.size()==6 and locked.size()==6,"six shots on takeoff")
			for j in mini(born.size(),locked.size()):
				check(born[j].pos==locked[j][0] and born[j].velocity==locked[j][1],"origin and heading on cue")
			total+=born.size()
			locked.clear()
			gathered=false
			seen=q.step
		if i%100==0:await process_frame
	check(frames.size()==60 and seen>=6 and total==seen*6,"all poses and volleys")
	idol.free()
	other.free()
	await process_frame
	if OS.get_cmdline_user_args().has("--moon-fox"):
		var game=load("res://rift/Rift.tscn").instantiate()
		root.add_child(game)
		game.set_process(false)
		check(game.showing_ultimate and game.left==R.BEAST and game.auto_tier==3,"shortcut starts the third charge")
		check(game.moon_preview and not game.moon_close and not game.moon_framed,"start in split view")
		check(game.sim.pieces.all(func(p):return p.kind!=D.FOE),"no dummy enemies in the gallery take")
		game._key(KEY_V)
		check(game.moon_close and not game.moon_framed and game.world.stage.camera.size==9.,"wait for the actual entrance")
		var guardian
		var framed=false
		for i in 520:
			game._process(D.STEP)
			if guardian==null:
				for piece in game.sim.pieces:
					if piece.kind==D.BOSS and piece.style==R.BEAST:guardian=piece
			if guardian!=null and game.moon_framed and not framed:
				var cam=game.world.stage.camera
				var pos=game.world.views[guardian.uid].position
				check(cam.size<3. and absf((cam.position-pos).dot(cam.basis.x))<.001,"camera follows the actual fox")
				var tick=game.sim.tick
				game.action("moon_lens")
				check(not game.moon_framed and cam.size==9. and cam.position==game.world.stage.origin,"return to split view")
				game._key(KEY_V)
				check(game.moon_framed and game.sim.tick==tick,"lens never advances the spell")
				framed=true
			if guardian!=null and guardian.step>=3:break
		check(framed,"view the first pounce up close")
		check(guardian!=null and guardian.side==1 and guardian.step>=3,"three volleys in the right lane")
		game.action("auto3")
		check(game.moon_close and not game.moon_framed and game.world.stage.camera.size==9.,"replay waits for entrance")
		game.action("auto1")
		check(not game.moon_preview and not game.moon_close and game.sim.pieces.any(func(p):return p.kind==D.FOE),"tier one retains target wave")
		game.action("menu")
		check(game.screen=="menu" and not game.moon_framed,"gallery exits cleanly")
		game.audio.silence()
		game.free()
		await process_frame
	print("Moon fox ",checks," checks, ",errors," failures. Poses ",frames.size()," | volleys ",seen," | bolts ",total)
	quit(int(errors>0))
