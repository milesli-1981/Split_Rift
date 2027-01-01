extends SceneTree
## Drive hold, cap, release and cancellation through Duel, not the VFX.
## Run with Godot 4.5.1 --script tests/duel/sword_focus.gd -- --test
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const Battle=preload("res://rift/presentation/battle.gd")
const Sound=preload("res://rift/presentation/sound.gd")
const Tape=preload("res://rift/game/tape.gd")
const Board=preload("res://rift/network/board.gd")
const PRESS={"hold":true,"fire":false}
const UP={"fire":false}
var tests=0
var errors=0

func _initialize():run.call_deferred()

func check(ok,label):
	tests+=1
	if not ok:
		errors+=1
		if errors<=12:printerr("FAIL ",label)

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	var sim=D.new(R.SWORD,R.SWORD,1,19)
	sim.waves=false
	var a=sim.pilots[0]
	var b=sim.pilots[1]
	a.energy=30
	b.energy=0
	a.pos=Vector2(411,515)
	b.pos=Vector2(411,515)
	var field=Battle.new(sim,1)
	root.add_child(field)
	var audio=Sound.new()
	root.add_child(audio)
	audio.follow(sim)
	var tape=Tape.new(sim)
	var ring=Sound.BANK.jian_hum
	check(ring.loop_mode==AudioStreamWAV.LOOP_DISABLED and ring.get_length()>1.,"one-shot glint is separate from the hold")
	var frames={}
	var lengths=[.0,.0,.0]
	var first=roundi(R.CHARGE[R.SWORD]/D.STEP)
	var start=7
	var sound_ticks=[]
	var release_at=first*2+13
	for f in range(1,release_at+12):
		var command=PRESS if f<=release_at else UP
		var other=PRESS if f>start else UP
		tape.record(sim,command,other,field.local_clock)
		var slot=audio.head
		sim.advance([command,other])
		while slot!=audio.head:
			if audio.voices[slot].stream==ring:
				sound_ticks.append([sim.tick,audio.voices[slot].bus])
			slot=(slot+1)%audio.voices.size()
		field.present(D.STEP)
		var blades=field.gathered[0]
		if f>=4 and f<=first:
			for j in 3:
				check(blades[j].visible and blades[j].length_last>=lengths[j]-.0002,"growing visible steel "+str(f))
				lengths[j]=blades[j].length_last
		if f==12:
			check(lengths.max()<.19 and blades[0].wisps.visible,"qi before steel")
		if f==first:
			check(lengths.min()>.58 and a.tier==1,"three swords formed by the first tier")
			check(not field.aura[0].visible,"no surrounding charge effect")
			check(blades[0].position.z<blades[1].position.z and blades[0].position.z<blades[2].position.z,"rear blade")
		if f==first/2:
			check(blades[0].position.z>blades[2].position.z,"same blade passes the front")
		if f==first+start:
			check(Board.snapshot(sim,true).me.blades==[1000,0],"phone and PC share first note")
		if f in [52,first+start,first+start+22,release_at+5]:
			frames[f]=[blades[0].global_transform,field.gathered[1][0].global_transform]
		if f==first+start+22:
			check(b.tier==1 and b.meter()==1. and Board.snapshot(sim,true).me.blades[0]>1000,"orbit after clamp")
			check(frames[f][1].origin.distance_to(frames[first+start][1].origin)>.49,"unfrozen at cap")
		if f<=release_at:
			check(sim.pieces.is_empty(),"no early damage")
		elif a.cast_level>0:
			check(blades[0].visible and is_equal_approx(a.held_time(sim.tick),release_at*D.STEP),"freeze phase only at key-up")
			if a.cast_age>R.RELEASE[R.SWORD]-D.STEP:
				var offsets=[]
				for blade in blades:
					var pos=blade.global_position
					offsets.append(100.*pos.x+800.-a.pos.x)
					check(absf(450.+(pos.z-pos.y)*70.710678-a.pos.y+33.)<2.,"ready at release point")
				offsets.sort()
				for j in 3:check(absf(offsets[j]-95.*(j-1))<2.,"release lane "+str(j))
		else:
			check(not blades[0].visible and sim.pieces.filter(func(o):return o.kind==D.SWORD).size()==3,"single handoff")
	check(sound_ticks==[[first,&"Lane0"],[first+start,&"Lane1"]],"one first-tier sound per player: "+str(sound_ticks))
	var head=audio.head
	for f in [release_at+5,52,first+start+22,first+start]:
		tape.seek(sim,f)
		field.jump_to(sim.time)
		for i in 2:
			check(field.gathered[i][0].global_transform.is_equal_approx(frames[f][i]),"reconstruct orbit on seek")
	check(audio.head==head,"scrubbing is silent")
	field.reduced=true
	for p in sim.pilots:
		p.pos.x=46. if p.side==0 else 754.
		p.pos.y=D.BOTTOM
	for i in 52:
		sim.advance([PRESS,PRESS])
		field.present(D.STEP)
		for lane in 2:
			for n in field.gathered[lane]:
				var x=n.global_position.x*100.+800.-lane*800.
				check(n.visible and x>10. and x<790.,"low effects, inside lane")
	sim._hurt(a,1,D.BOLT)
	field.present(.0)
	for n in field.gathered[0]:check(not n.visible,"hit interrupts all three")
	check(field.gathered[1][1].visible,"second player unaffected")
	sim.advance([UP,UP])
	field.present(D.STEP)
	check(Board.snapshot(sim,true).me.blades[0]>1000,"mobile handoff")
	for i in 10:sim.advance([UP,UP])
	check(not Board.snapshot(sim,true).me.has("blades"),"no mobile prop after release")
	audio.rewind()
	audio.ids=[R.BRIDE,R.SEAL]
	for i in 2:
		var slot=audio.head
		audio.cue(&"tier",i,Vector2.ZERO,{"level":1})
		check(audio.voices[slot].stream==(Sound.BANK.soul_bell if i==0 else Sound.BANK.rank),"bride bell and normal rank cue")
	audio.ids=[R.SWORD,R.SWORD]
	audio.mix(.6,.0)
	head=audio.head
	audio.cue(&"tier",0,Vector2.ZERO,{"level":1})
	check(audio.head==head,"respects effects mute")
	audio.silence()
	var until=Time.get_ticks_msec()+280
	while Time.get_ticks_msec()<until:await process_frame
	audio.free()
	field.free()
	await process_frame
	print("Sword focus ",tests," checks, ",errors," errors, cues ",sound_ticks)
	quit(int(errors>0))
