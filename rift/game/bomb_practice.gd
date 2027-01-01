extends RefCounted
## A short practice pattern, run by the normal Duel input path. The first
## stock can be spent by pressing X immediately. Otherwise the preview spends
## it once, a moment before contact. No direct damage or cast calls here.
const D=preload("res://rift/game/duel.gd")
const FIRE_AT=41
var pending=true

func _init(game):
	# No idle auto-fire crossing the close-up while this staged group
	# dissolves. Movement, stock use and charging remain fully interactive.
	game.pilots[0].fire_timer=3.52
	for row in 3:
		for i in 4:
			var pt=Vector2(124.+184.*i,135.+row*96.+absf(1.5-i)*22.)
			var enemy=game.make(0,D.FOE,pt)
			enemy.variant=(i+row)%3
			enemy.style=1
			enemy.phase=33.*(1.-2.*(row%2))
			enemy.velocity.y=80.
			enemy.scale_hp(2)
	for j in range(-3,4):
		var pt=Vector2(400.+j*115.,446.-26.*abs(j))
		var orb=game.make(0,D.RETURN if abs(j)==2 else D.ORB,pt)
		orb.owner=1
		orb.style=game.pilots[1].hero
		# Show both outcomes of the same sweep. Gold returns for its
		# third exchange, the blue-white core releases this hero's EX.
		orb.rally=2 if j==-2 else (D.LAST_RETURN if j==2 else 0)
		orb.radius=D.BASE_RADIUS+orb.rally*D.RADIUS_GAIN
		orb.velocity=Vector2(-34.*j,276.)
		orb.scale_hp(3)
	for j in range(-4,5):
		if j==0:continue
		var bolt=game.make(0,D.BOLT,Vector2(400.+76.*j,317.-12.*abs(j)))
		bolt.style=game.pilots[1].hero
		bolt.owner=1
		bolt.radius=12.
		bolt.velocity=Vector2(j*23.,268.)

func input(game,cmd:Dictionary):
	if not pending:return
	if cmd.bomb or game.tick>=FIRE_AT:
		cmd.bomb=true
		pending=false
