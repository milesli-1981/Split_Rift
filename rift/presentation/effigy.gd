extends Node3D
## Hold the centre fixed on the health marker. Only the hanging ornaments
## follow through after a volley. Previews, replay and live share this pose.
const F=preload("res://rift/presentation/form.gd")
const R=preload("res://rift/game/roster.gd")
const O=preload("res://rift/presentation/ornament.gd")
const FACE=Basis(Vector3.RIGHT,-PI*.25)
const Peak=preload("res://rift/presentation/sword_peak.gd")
const Lord=preload("res://rift/presentation/leigong.gd")
const MoonFox=preload("res://rift/presentation/moon_fox.gd")
const Lantern=preload("res://rift/presentation/mourning.gd")
const SkyQin=preload("res://rift/presentation/sky_qin.gd")
var zither:SkyQin
var seat:Node3D
const Mirror=preload("res://rift/presentation/bronze_mirror.gd")
const D=preload("res://rift/game/duel.gd")
var reflector:Mirror
var style:int
var mountain:Peak
var thunder_lord:Lord
var moon_fox:MoonFox
var lantern:Lantern

func _init(who:int):
	style=who
	basis=FACE
	if who==R.SWORD:
		mountain=Peak.new()
		add_child(mountain)
		seat=mountain.seat
		return
	if who==R.BRIDE:
		lantern=Lantern.new()
		add_child(lantern)
		seat=lantern.seat
		return
	if who==R.SEAL:
		thunder_lord=Lord.new()
		add_child(thunder_lord)
		seat=thunder_lord.seat
		return
	if who==R.BEAST:
		moon_fox=MoonFox.new()
		add_child(moon_fox)
		seat=moon_fox.seat
		return
	if who==R.FORGE:
		reflector=Mirror.new()
		add_child(reflector)
		seat=reflector.seat
		return
	if who==R.QIN:
		zither=SkyQin.new()
		add_child(zither)
		seat=zither.seat

func watch(q,low:bool):
	if lantern:
		lantern.watch(q,low,basis.inverse()*FACE)
		return
	if reflector:
		reflector.watch(q,low)
		return
	if mountain:
		mountain.watch(q,low)
		return
	if thunder_lord:
		thunder_lord.watch(q,low)
		return
	if moon_fox:
		moon_fox.watch(q,low,basis.inverse()*FACE)
		return
	if zither:zither.watch(q,low)
