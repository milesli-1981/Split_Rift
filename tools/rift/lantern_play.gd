extends SceneTree
## Regenerate the 12 cut-paper poses with
## godot --headless --script res://tools/rift/lantern_play.gd -- --bake
## One 2112 x 256 circuit per stride sample. Red blocks the light, green
## is the openwork and blue is ghost fire. Keep a clear gutter on each edge.
const OUTPUT="res://rift/models/lantern_play.svg"
const INK="#ff0000"
const CUT="#00ff00"
const FLAME="#0000ff"
const STRIDE=12
var svg=""

func path(d:String,pigment:=INK):
	svg+='<path d="%s" fill="%s"/>\n'%[d,pigment]

func group(x:float,y:float,angle:=.0):
	svg+='<g transform="translate(%.2f %.2f) rotate(%.2f)">\n'%[x,y,angle]

func end():
	svg+="</g>\n"

# A foot plants, travels back with the ground, lifts and swings forward.
# The two legs cross under a hanging coat. Feet have separate toe angles.
func leg(phase:float,rear:bool,bounce:float):
	var p=fposmod(phase+(.5 if rear else .0),1.)
	var high=maxf(.0,-sin(TAU*p))
	var x=lerpf(48.,-48.,2.*p) if p<.5 else -48.*cos(TAU*(p-.5))
	var y=100.-24.*high-bounce
	var knee=Vector2(x*.48+6.+21.*high,lerpf(42.,y,.49)-4.*high)
	var tint="#cb0000" if rear else INK
	path("M-14 36 L%.1f %.1f L%.1f %.1f L%.1f %.1f L%.1f %.1f L14 35 Z"%
		[knee.x-12.,knee.y,x-8.,y,x+8.,y+1.,knee.x+11.,knee.y-1.],tint)
	group(x,y,-13.*sin(TAU*p)-14.*high)
	path("M-9 -5 L7 -6 Q13 1 23 -2 L26 -6 Q29 7 19 8 H-9 Z",tint)
	end()

func hat():
	path("M-16 -35 L17 -39 L18 -26 L24 -20 L18 -18 L18 -9 L10 -8 L9 1 L-8 -1 L-8 -12 Q-17 -15 -16 -35 Z")
	path("M-39 -30 Q-17 -41 -6 -54 L-6 -58 L3 -58 L5 -53 Q15 -43 38 -36 L38 -33 Q-4 -26 -38 -26 Z")
	path("M-16 -35 L-4 -48 L-7 -37 L-2 -39 L-2 -35 Z M7 -23 L15 -25 L15 -21 L8 -19 Z",CUT)

func walker(x:float,bob:float,p:float,job:String):
	var wave=sin(TAU*p)
	group(x,124.+bob)
	leg(p,true,bob)
	leg(p,false,bob)
	# The hem floats a moment behind the feet.
	var tail=sin(TAU*(p-.12))*9.
	path("M-10 -7 Q-29 -6 -25 28 L-31 42 L-46 %.1f Q-41 68 -21 63 L-27 69 Q2 75 30 57 L19 45 L10 11 L13 -4 Z"%(62.+tail))
	path("M-8 36 L-25 59 L-13 56 Z M0 40 L-5 63 L4 59 Z",CUT)
	if job=="porter":
		# Rest the curved yoke on the shoulder. One hand hooks over
		# the yoke while the opposite sleeve swings behind the body.
		path("M-13 -3 Q-32 -4 -34 17 L-50 26 L-36 41 L-21 27 L-12 4 Z")
		path("M5 2 L21 14 L33 -10 L43 -11 L45 -2 L40 1 L34 31 L19 43 L4 26 Z")
		path("M14 12 L20 24 L30 12 L20 32 Z M-20 0 L-3 14 L5 5 L-3 23 Z",CUT)
		hat()
	else:
		# The two attendants wear topknots and long trailing streamers.
		path("M-12 2 L-11 -11 Q-34 -40 1 -43 Q16 -43 17 -25 L22 -19 L17 -18 L16 -10 L8 -9 L6 4 Z")
		path("M-14 -37 C-38 -50 -11 -65 -1 -54 Q6 -48 1 -37 Z M-26 -45 L8 -36 L6 -32 L-29 -41 Z")
		path("M-9 -30 Q-20 -21 -25 4 Q-33 %.1f -62 %.1f Q-40 %.1f -33 -9 Q-38 -32 -9 -36 Z"%[16.+tail,-3.+tail,16.+tail])
		path("M-2 -2 L36 8 L39 -7 L47 -6 L46 5 L40 43 L20 33 L-4 14 Z M-28 11 L-55 35 L-48 46 L-15 28 Z")
		path("M-11 -4 L17 16 L0 10 Z M29 13 L39 15 L36 30 Z M6 -23 L14 -25 L13 -20 L7 -20 Z",CUT)
		if job=="light":
			group(39.,.0,-3.+wave*3.)
			path("M-3 32 V-85 H4 V32 Z M-9 -76 L44 -84 L44 -77 L-9 -70 Z")
			group(36.,-80.,-6.*wave)
			path("M-2 0 H3 V19 H15 L20 28 V48 L12 55 H-12 L-20 48 V28 L-14 19 H-2 Z M-3 52 H3 L6 73 L0 80 L-5 74 Z")
			path("M-11 25 H11 Q24 37 11 49 H-11 Q-23 36 -11 25 Z",FLAME)
			path("M-3 24 H3 V50 H-3 Z",CUT)
			end()
			end()
		else:
			group(39.,-21.,3.2+wave*1.8)
			path("M-4 68 V-83 L0 -91 L4 -83 V68 Z")
			path("M1 -83 Q-25 -65 -60 -78 Q-79 -84 -97 %.1f L-81 -61 L-94 %.1f Q-70 -65 -48 -48 Q-23 -33 1 -42 Z"%[-75.+tail,-54.+tail])
			path("M-13 -68 L-6 -64 L-15 -50 L-29 -54 Z M-35 -66 L-47 -59 L-58 -70 Z",CUT)
			path("M-2 -47 Q-35 %.1f -54 -49 Q-83 -59 -99 %.1f Q-85 -52 -62 -41 Q-24 %.1f -2 -43 Z"%[-36.+tail*.51,-44.+tail,-27.+tail*.45])
			end()
	end()

func sedan(p:float,dy:float):
	var sway=sin(TAU*(p-.09))
	group(364.,123.+dy,1.35*sway)
	svg+='<g transform="scale(.89 1)">\n'
	# Peaked canopy with two raised eaves, finial and pendants.
	path("M-102 -49 Q-64 -39 -7 -88 Q-17 -95 -1 -107 Q14 -99 7 -88 Q54 -48 102 -49 L128 -59 Q120 -30 92 -27 V52 H-92 V-27 Q-124 -31 -128 -59 Z")
	path("M-89 -46 Q-42 -43 -10 -78 Q-26 -50 -59 -43 L56 -43 Q22 -47 11 -78 Q46 -44 89 -46 L66 -36 H-69 Z",CUT)
	path("M-12 -55 L0 -75 L12 -55 L0 -48 Z",CUT)
	path("M-95 36 H95 L111 55 H-109 Z M-92 56 L-85 66 L-71 56 M91 56 L84 66 L69 56 Z")
	path("M-76 -28 H76 V31 H-76 Z",CUT)
	# Inside the open curtains a veiled bride sits facing the lantern.
	path("M-70 -30 H-20 Q-37 1 -61 8 L-42 32 H-70 L-63 7 Z M70 -30 H20 Q34 -3 58 8 L39 32 H70 L63 7 Z")
	path("M-35 32 Q-28 17 -18 12 L-12 -10 Q-1 -21 10 -11 L19 11 L11 10 Q25 13 32 32 Z")
	path("M-13 17 L-3 9 L-9 20 Z M-8 -4 L-6 -7 L-8 4 Z",CUT)
	path("M-87 -26 H-82 V32 H-87 Z M82 -26 H87 V32 H82 Z M-84 41 H84 V46 H-84 Z",CUT)
	path("M-5 44 L0 37 L6 44 L0 51 Z M-3 -62 L0 -68 L4 -62 L0 -57 Z",FLAME)
	for side in [-1.,1.]:
		group(110.*side,-37.,-6.+6.*sway)
		path("M-3 0 H3 V11 Q17 24 3 31 L6 56 L0 50 L-6 57 L-3 31 Q-18 22 -3 11 Z")
		path("M-6 18 H6 V26 H-6 Z",FLAME)
		end()
	end()
	end()

# A paper maid floats between the walking porters. The long sleeve and
# veil bob out of phase with the carried umbrella or incense burner.
func maid(x:float,p:float,parasol:bool):
	var wind=sin(TAU*p)
	group(x,124.+5.*cos(TAU*p),1.4*wind)
	path("M-16 -24 Q-14 -42 5 -32 L18 -22 L14 -15 L19 -10 L13 -9 L11 -4 L4 -3 L6 9 L-11 8 L-9 -3 Q-22 -7 -16 -24 Z")
	path("M-18 -12 Q-39 -37 -9 -43 C-20 -68 19 -67 7 -43 Q25 -34 14 -20 L-4 -22 L1 -27 Z")
	path("M-23 -37 L19 -42 L20 -39 L-21 -33 Z M-14 -37 Q-34 -23 -28 -3 Q-38 -21 -21 -39 Z")
	path("M-12 1 Q-37 9 -24 27 Q-31 56 -59 80 L-28 77 L-33 87 Q-5 78 23 92 L16 67 L5 33 L18 9 L2 2 Z")
	path("M-16 7 Q-38 21 -70 %.1f Q-56 54 -61 61 Q-30 57 -10 26 Z M-23 50 Q-53 76 -92 %.1f Q-59 100 -15 70 Z"%[28.+wind*8.,75.-11.*wind])
	path("M-2 4 Q17 8 34 -7 L48 -8 L48 -2 L38 1 L42 34 L31 32 L27 45 L7 34 Z")
	path("M-14 2 L-3 20 L11 5 L-2 24 Z M-25 55 Q-21 68 -50 72 Z M23 19 L32 5 L33 25 Z M-29 83 L-5 68 L8 84 L-6 74 Z",CUT)
	if parasol:
		group(36.,2.,-7.+wind*3.)
		path("M-3 18 V-104 H3 V18 Z M-97 -51 Q-79 -84 -8 -95 L-2 -107 L6 -96 Q84 -86 96 -54 L69 -50 L57 -54 Q44 -48 32 -50 L-29 -49 L-47 -55 L-65 -49 Z")
		path("M-8 -92 L-74 -57 L-63 -58 Z M-5 -91 L-35 -56 L-28 -56 Z M5 -91 L26 -56 L34 -55 Z M9 -92 L65 -57 L72 -57 Z",CUT)
		path("M-87 -54 H-83 V-36 Q-72 -29 -82 -22 L-85 -8 L-88 -22 Q-98 -28 -87 -36 Z M83 -55 H87 V-29 L92 -14 L79 -17 L83 -29 Z")
		path("M-90 -30 L-85 -35 L-80 -29 L-85 -23 Z",FLAME)
		end()
	else:
		group(43.,-4.,6.*wind)
		path("M-5 2 L16 46 H12 L-7 8 L-19 47 H-23 L-8 2 Z M-30 42 H25 Q20 66 2 66 L7 71 H-17 L-12 65 Q-25 61 -30 42 Z")
		path("M-19 48 L-12 50 L-8 59 L-14 56 Z M-6 50 L6 50 L0 60 Z",CUT)
		path("M-9 39 Q-23 28 -10 21 Q-15 30 -9 31 Q-1 27 -3 14 Q11 29 5 38 Z",FLAME)
		end()
	end()

func offering(x:float,y:float,p:float):
	group(x,y+14.*sin(TAU*p),21.+38.*cos(TAU*p))
	path("M-15 -10 L4 -14 L14 -5 L12 9 L-6 14 L-15 2 Z")
	path("M-6 -4 L2 -6 L5 3 L-4 5 Z",CUT)
	end()

func paint(k:int):
	var p=float(k)/STRIDE
	var rise=3.5*cos(2.*TAU*p)
	var lag=3.8*cos(2.*TAU*(p-.058))
	group(.0,k*256.)
	walker(75.,3.*cos(2.*TAU*(p+.17)),p+.17,"banner")
	walker(203.,rise,p,"porter")
	walker(531.,lag,p-.058,"porter")
	walker(658.,4.*cos(2.*TAU*(p+.36)),p+.36,"light")
	path("M154 %.1f Q369 %.1f 585 %.1f V%.1f Q370 %.1f 154 %.1f Z"%[117.+rise,132.+lag,117.+lag,124.+lag,141.+lag,124.+rise])
	sedan(p,4.6*cos(2.*TAU*(p-.08)))
	# One litter in the whole circuit. Break up the rest of the line
	# with an incense offering, lanterns, floating paper and a parasol.
	offering(836.,92.,p+.22)
	offering(896.,148.,p-.07)
	maid(1034.,p-.24,false)
	walker(1190.,3.*cos(2.*TAU*(p+.61)),p+.61,"light")
	offering(1358.,82.,p+.47)
	maid(1548.,p+.13,true)
	offering(1734.,173.,p+.75)
	offering(1780.,106.,p+.27)
	walker(1920.,4.*cos(2.*TAU*(p+.77)),p+.77,"light")
	end()

func _initialize():
	if not OS.get_cmdline_user_args().has("--bake"):
		quit(2)
		return
	svg='<svg xmlns="http://www.w3.org/2000/svg" width="2112" height="3072" viewBox="0 0 2112 3072">\n'
	svg+='<!-- Built by tools/rift/lantern_play.gd -->\n<rect width="2112" height="3072" fill="black"/>\n'
	for k in STRIDE:paint(k)
	var writer=FileAccess.open(OUTPUT,FileAccess.WRITE)
	if not writer:
		quit(3)
		return
	writer.store_string(svg+"</svg>\n")
	writer.close()
	print("Lantern play ",STRIDE," poses, ",svg.length()," chars")
	quit()
