extends SceneTree
## Run with -- --test. Test the same UI, scene changes, tape and hand rigs
## as a real match, without persisting any records or progression.
const Main=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=D.R
const Board=preload("res://rift/network/board.gd")
const Lobby=preload("res://rift/presentation/lobby.gd")
var app
var total=0
var errors=0

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
	total+=1
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func paint():
	app.ui.queue_redraw()
	await process_frame
	await process_frame

func conclude(hero,mode,winner,watch=false,timed=false):
	app.spectator=watch
	app.mode=mode
	app.left=hero
	app.right=hero
	app._start_match()
	app.action("skip")
	for j in 5:app._step()
	var sim=app.sim
	sim.outcome=winner
	sim.ended_by=&"time" if timed or winner==2 else &"ko"
	for p in sim.pilots:
		p.score=70563-10237*p.side
		p.hp=2 if winner==2 or p.side==winner or timed else 0
		if p.hp==0:p.ko_by=[D.ORB,D.EXTRA,D.BOLT,D.RETURN,D.FOE,D.FIEND][hero]
		p.bonus_score=400+300*p.side
		p.best_depth=4+p.side
		p.conversions=2+p.side
	app._complete()

func inspect(hero,side):
	await paint()
	var world=app.world
	var win=app.sim.outcome==side
	var key=R.KEYS[hero]+str(side)
	check(app.result_side==side and world is Lobby and world.ending!=null,"visible "+key)
	check(world.hero==hero and world.victorious==win and world.ending.won==win,"seat "+key)
	check(app.ui.hit_at(Vector2(971,309))=="result0" and app.ui.hit_at(Vector2(1383,313))=="result1","selectable "+key)
	var plain=not win
	check(world.stage.paper.get_shader_parameter("plain")==plain,"studio backdrop "+key)
	if plain:
		check(world.stage.paper.get_shader_parameter("misfire")== (hero==R.SEAL),"only seal calls the bolt "+key)
		check(is_equal_approx(world.stage.paper.get_shader_parameter("card_scale"),0.92 if hero in [R.SEAL,R.FORGE,R.QIN] else 1.0),"caption clearance "+key)
	else:
		var pic=world.stage.paper.get_shader_parameter("painting")
		check(pic is Texture2D and pic.get_width()==pic.get_height()*2 and pic.get_width()>=1536,"loaded diptych "+key)
	check((world.ending.weather==null)==(app.reduced or plain),"effect budget "+key)
	var actor=world.actor
	var rest=actor.repose
	var start=.0
	for j in 216:
		world.update_pose(D.STEP)
		if j%12==0:
			check(actor.global_transform.is_finite() and rest.trunk.is_finite() and rest.gaze.is_finite(),"pose "+key)
		if not win:
			var done=(j+1)*D.STEP>=world.ending.impact
			check(world.ending.landed==done and actor.visible!=done,"frame accurate contact "+key)
			if j==30:
				var beats=world.ending.beats
				check(beats.touched and beats.source==app.sim.pilots[side].ko_by,"cause preserved "+key)
				check(beats.contact.x> -8. and beats.contact.x< -.54,"contact within painting "+key)
				if hero==R.SEAL:
					var point=Vector2(8.+beats.contact.x,4.5-beats.contact.y)
					check(point.is_equal_approx(world.stage.paper.get_shader_parameter("strike_at")),"bolt meets hairpin "+key)
			if hero==R.SWORD and j in [46,69,89,106,140,166]:
				var cam=world.stage.camera.global_transform.affine_inverse()
				var deck=cam*actor.mount.global_transform
				var slope=(deck*actor.Jian.TIP).y-(deck*actor.Jian.END).y
				if j==166:
					var head=cam*actor.pivot.to_global(actor.place("bone_5"))
					check(head.y<(deck*actor.Jian.MID).y,"rider falls below the loose sword")
				else:
					check(slope>.5 if j in [69,106] else slope< -2.,"blade pitches at "+str(j))
			if hero==R.BRIDE and j in [74,98]:
				var cloth=actor.face.material_override
				var feet=world.ending.feet
				var gap=feet[1].position-feet[0].position
				check(cloth.get_shader_parameter("barefoot") and feet.size()==2 and feet[0].mesh!=null and feet[1].mesh!=null,"bare feet match the landing")
				if j==74:
					check(gap.y<-.14 and gap.x>.36,"free foot reaches out after first catch")
				else:
					check(cloth.get_shader_parameter("crouch")>.78 and gap.x<.17,"both ankles drawn in before the fall")
					check(actor.position.y< -2.98,"low centre before tipping")
			if hero==R.BRIDE and j==147:
				var eye=world.stage.camera.global_transform.affine_inverse()
				var near_foot=eye*world.ending.feet[0].global_transform
				var far_foot=eye*world.ending.feet[1].global_transform
				check(near_foot.origin.z>far_foot.origin.z,"raised foot overlaps the trailing heel")
				check(near_foot.basis.z.normalized().y>.85 and far_foot.basis.z.normalized().x<-.73,"one foot upright, the other trailing left")
				check(near_foot.basis.y.z<0 and far_foot.basis.y.z<0,"both soles visible before the painted cut")
			if hero==R.BRIDE and j==143:
				var camera=world.stage.camera.global_transform.affine_inverse()
				var skull=camera*actor.pivot.to_global(actor.place("Head"))
				var feet=camera*actor.pivot.to_global(actor.place("LeftFoot"))
				check(skull.y<feet.y and skull.x>feet.x+1.7,"parasol trips the ankles before the cut")
			if j==90:
				if hero==R.BEAST:check(actor.pet.visible and world.ending.released.has(actor.pet),"one familiar follows the bell")
				if hero==R.BRIDE:check(actor.prop.visible and world.ending.beats.ink.get_surface_count()>0,"loose parasol cord")
			if j==ceili(world.ending.impact/D.STEP)+6:
				check(not world.ending.beats.visible,"freeze hides motion "+key)
				if hero==R.BRIDE:
					check(actor.prop.is_visible_in_tree() and actor.prop.get_parent()==world.stage.camera,"ceremonial parasol stays above the painting")
					check(actor.guide.lamps.size()==4 and actor.guide.clock>=world.ending.impact,"lanterns remain active on the card")
				var card=world.stage.paper.get_shader_parameter("defeat")
				check(card is Texture2D and card.get_width()>=1024 and card.get_height()>card.get_width(),"loaded close-up "+key)
			if j==66:
				check(world.ending.released.size()>=1,"prop flight "+key)
		if hero==R.BRIDE and not win and j==108:
			check(world.ending.party==null and rest.fold_back>.92,"bride and umbrella only")
		if hero==R.BRIDE and win and j in [72,106,151,198]:
			var party=world.ending.party
			if j==72:start=party.sedan.scale.x
			if j==198:check(party.sedan.scale.x-start>.18,"procession approaches")
			for k in 4:
				var grip=Vector3(-.184*(1. if k%2 else -1.),.856,.003)
				check(party.seats[k].distance_to(party.bearers[k].transform*grip)<.0001,"attached pole "+key)
	check(absf(rest.coda-(1. if win else -1.))<.0001,"resolved "+key)
	var state=rest.gaze
	var selected=app.world
	app.action("result"+str(side))
	check(selected==app.world,"no reset on active seat")
	app._press(7,Vector2(380,340),true)
	app._drag(7,Vector2(396,342),Vector2(16,2))
	app._press(7,Vector2(396,342),false)
	if win:check(world.spin_time>.0,"turn "+key)
	else:check(app.world!=world and app.world.hero==hero and not app.world.victorious,"repeat fall "+key)
	return state

# Use live collision / time accounting for the sword rider. Neither the
# winner nor the reason is written by this fixture. Both matches start
# with identical HP, full spiritual power and a losing score.
func sword_decision(hit:bool):
	app.mode=0
	app.spectator=false
	app.left=R.SWORD
	app.right=R.BRIDE
	app.stage=1
	app.auto_fire=false
	app.auto_tier=0
	app.reduced=false
	app._start_match()
	app.action("skip")
	app.bot=null
	var game=app.sim
	game.waves=false
	game.rng.seed=312
	game.tick=60*73 if hit else int(D.LIMIT*60)-144
	game.time=game.tick*D.STEP
	var sword=game.pilots[0]
	var foe=game.pilots[1]
	sword.pos=Vector2(403.,694.)
	foe.pos=Vector2(523.,610.)
	sword.energy=30
	sword.hp=3
	foe.hp=3
	sword.score=6860
	foe.score=7190
	if hit:game.send(foe,D.ORB,foe.pos,0)
	for frame in 165:
		app._process(1./30.)
		if app.screen=="result":break
	check(app.screen=="result" and game.outcome==1 and app.result_side==0,"live loss at full power")
	if app.screen=="result":
		check(sword.energy==30 and sword.hp==(0 if hit else 3),"power is independent of damage")
		check(game.ended_by==(&"ko" if hit else &"time"),"battle decided by contact or clock")
		var ending=app.world.ending
		check(ending.knockout==hit,"only lethal impact arms fall")
		if hit:
			check(sword.ko_by==D.ORB and ending.beats.source==D.ORB,"actual fireball reaches sword")
		else:
			check(ending.beats==null and sword.score<foe.score,"no fictional blow for a score loss")
		for tick in ceili(ending.impact/D.STEP)+6:app.world.update_pose(D.STEP)
		check(ending.landed==hit and app.world.actor.visible!=hit,"snow gag only on KO")
	app.menu()
	await paint()

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	app=Main.instantiate()
	root.add_child(app)
	app.set_process(false)
	seed(5460)
	var original=app.saved.encode_to_text()
	app._key(KEY_F8)
	check(app.screen=="album" and app.sim==null and not app.album_auto,"gallery without a match")
	for i in 6:
		app._key(KEY_1+i)
		check(app.world.hero==i,"number shortcut")
		app._key(KEY_LEFT)
		check(app.world.victorious and app.world.hero==i,"album victory")
		app._key(KEY_RIGHT)
		check(not app.world.victorious and app.world.hero==i,"album loss")
		await paint()
	app.action("roll")
	for k in 43:app._process(.12)
	check(app.album_auto and app.world.hero==0 and app.world.victorious,"wrap around")
	app._key(KEY_ESCAPE)
	check(app.screen=="menu" and app.saved.encode_to_text()==original and not app.album_auto,"leave gallery without progress")
	for hero in 6:
		app.reduced=hero%2==0
		conclude(hero,0,1)
		var game=app.sim
		var data=app.saved.encode_to_text()
		var tick=game.tick
		var snapshot=Board.snapshot(game,true,0)
		check(snapshot.me.bonus==400 and snapshot.foe.depth==5 and snapshot.foe.converted==3,"report")
		var lost=await inspect(hero,0)
		app._key(KEY_RIGHT)
		var won=await inspect(hero,1)
		check(lost.distance_to(won)>.1,"distinct expression "+str(hero))
		check(game==app.sim and tick==game.tick and snapshot==Board.snapshot(game,true,0),"immutable battle")
		app.action("review")
		check(app.screen=="review","review")
		app.action("review_done")
		check(app.sim==game and app.result_side==1 and app.world.victorious,"review preserves ending")
		app._key(KEY_LEFT)
		check(app.result_side==0 and not app.world.victorious and data==app.saved.encode_to_text(),"view only")
		app.action("again")
		check(app.screen=="intro" and not app.world is Lobby and app.sim!=game,"rematch")
		app.menu()
		await paint()
	# On a decision with both players alive, no hit or slapstick cut.
	for hero in 6:
		conclude(hero,0,1,false,true)
		var game=app.sim
		await paint()
		var lobby=app.world
		check(not lobby.victorious and not lobby.ending.knockout,"timed loss "+str(hero))
		for j in 137:lobby.update_pose(D.STEP)
		check(lobby.ending.beats==null and not lobby.ending.landed and lobby.actor.visible,"no fall on points "+str(hero))
		check(app.ui.hit_at(Vector2(338,306))=="turn" and lobby.actor.transform.is_finite(),"still standing "+str(hero))
		app.action("result1")
		app.action("result0")
		check(app.sim==game and app.sim.ended_by==&"time" and not app.world.ending.knockout,"switch time decision "+str(hero))
		app.menu()
		await paint()
	for mode in [0,1]:
		conclude(R.SWORD,mode,1,mode==0)
		check(app.world.victorious and app.result_side==1,"winner first in shared or observed battle")
		app.menu()
		await paint()
	app.round_no=4
	conclude(R.BRIDE,2,0)
	var saved=app.saved.encode_to_text()
	check(app.checkpoint==0 and app.world.victorious,"trial complete")
	await paint()
	app.action("result1")
	check(app.saved.encode_to_text()==saved and not app.world.victorious,"trial ending is read-only")
	app.action("again")
	check(app.round_no==0 and app.screen=="intro","trial restart")
	app.menu()
	conclude(R.QIN,1,2)
	await paint()
	var still=app.world
	app._key(KEY_LEFT)
	app.action("result1")
	check(app.sim.outcome==2 and still==app.world and not still is Lobby and app.ui.hit_at(Vector2(971,309))=="","tie")
	app.menu()
	await sword_decision(true)
	await sword_decision(false)
	app.audio.silence()
	await create_timer(.25).timeout
	app.queue_free()
	await process_frame
	print("Epilogue 6 x 3, ",total," checks, ",errors," failures")
	quit(1 if errors else 0)
