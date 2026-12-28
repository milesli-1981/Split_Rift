extends SceneTree
## Render real animation, cloth and sound. Camera changes use the same six
## viewer angles. Pass --fixed-fps 60 --write-movie FILE.avi before --script
## and --test after --. Use --snaps --out DIR for a frame proof.
const Game=preload("res://rift/Rift.tscn")
const D=preload("res://rift/game/duel.gd")
const R=preload("res://rift/game/roster.gd")
const CLIPS=[
	[0,480, [0,43,96,173,227,293,368,446]],
	[1,342, [0,63,102,155,198,237,265,315]],
	[2,360, [0,49,87,106,157,229,291,346]],
	[3,241, [0,43,54,62,81,114,138,162]],
	[4,155, [0,30,44,53,73,105,126,141]],
	[5,223, [0,45,72,99,118,138,174,213]]]
var m
var s
var snaps=false
var out=""
var rendered=0
var sheet
var shot=0
var detail=false

func _initialize():go.call_deferred()

func camera(take,k):
	var angle=0
	var zoom=1.
	if detail:
		match take:
			0:
				angle=5 if k<177 else (4 if k<264 else 2)
				zoom=1.23 if k<177 else (.92 if k<264 else 1.09)
			1:
				angle=3 if k<135 else 4
				zoom=1.08 if angle==3 else .94
			2:
				angle=4 if k<133 or k>=281 else 2
				zoom=.874 if angle==4 else 1.076
			3:
				angle=4 if k<88 or k>=171 else 3
				zoom=.887 if angle==4 else .936
			4:
				angle=5
				zoom=.831
			5:
				angle=1 if k<99 else 5
				zoom=1.012
	else:
		match take:
			0:
				angle=0
				zoom=1.025
			1:
				angle=1 if k<135 else 3
				zoom=1.052 if angle==1 else 1.
			2:
				zoom=.981
			3:
				angle=0
				zoom=.95
			4:angle=0
			5:angle=0
	if angle!=s.view or not is_equal_approx(zoom,s.zoom):
		s.zoom=zoom
		s.point(angle)

func proof(take,k):
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.save_jpg(out+"/p%d-%03d.jpg"%[take,k],.986)
	var sub=im.get_region(Rect2i(260,0,1080,900))
	sub.resize(225,187,Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(sub,Rect2i(0,0,225,187),Vector2i(shot%8*225,shot/8*187))
	shot+=1

func go():
	var opts=OS.get_cmdline_user_args()
	if not opts.has("--test"):quit(2);return
	snaps=opts.has("--snaps")
	detail=opts.has("--detail")
	if snaps:
		out=opts[opts.find("--out")+1]
		DirAccess.make_dir_recursive_absolute(out)
		sheet=Image.create(1800,1122,false,Image.FORMAT_RGB8)
	seed(83029)
	m=Game.instantiate()
	root.add_child(m)
	m.set_process(false)
	m.set_process_input(false)
	m.left=R.BRIDE
	m.right=R.QIN
	m.stage=1
	m.mode=0
	m.menu()
	m.action("study")
	m.fade=.0
	m.ui.visible=false
	s=m.world
	s.clean=true
	if s.tracks.size()!=12:quit(3);return
	for spec in CLIPS:
		var take=spec[0]
		s.select(take)
		print("Scene ",take," at ",rendered)
		for k in spec[1]:
			camera(take,k)
			m._process(D.STEP)
			rendered+=1
			if not snaps or k in spec[2]:
				await process_frame
				if snaps:await proof(take,k)
	if snaps:sheet.save_jpg(out+"/proof.jpg",.966)
	print("Frames ",rendered," score ",m.audio.score.music.selected())
	m.audio.silence()
	var until=Time.get_ticks_msec()+435
	if snaps:
		while Time.get_ticks_msec()<until:await process_frame
	else:
		for i in 5:await process_frame
	m.free()
	for i in 4:await process_frame
	quit(0 if rendered==1801 else 4)
