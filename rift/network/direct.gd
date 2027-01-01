extends "res://rift/network/duel_peer.gd"
## Only this assembly knows how a phone discovers the host and loads its UI.
const Browser = preload("res://addons/duet/browser_link.gd")
const QR = preload("res://addons/duet/qr.gd")
const Ink = preload("res://rift/ui/ink.gd")
const Realm = preload("res://rift/stages/realm.gd")
const Actors = preload("res://rift/network/actors.png")
const PaperCut = preload("res://rift/models/paper_cut.svg")
const ThunderCharm = preload("res://rift/ui/talisman.png")
const Attendant = preload("res://rift/network/attendant.png")
const ThunderLord = preload("res://rift/network/leigong.png")
const MoonFox = preload("res://rift/network/moon_fox.png")
const Forge = preload("res://rift/network/forge.png")
const Lantern = preload("res://rift/network/mourning.png")
const FIRST_PORT := 8787
const WEB := "res://rift/network/web/"
const FILES := {
	"/qin_duet.webp":["image/webp", WEB + "qin_duet.webp"],
	"/epilogue.css":["text/css; charset=utf-8", WEB + "epilogue.css"],
	"/epilogue.js":["text/javascript; charset=utf-8", WEB + "epilogue.js"],
	"/sedan.webp":["image/webp", WEB + "sedan.webp"],
	"/sword_peak.webp":["image/webp", WEB + "sword_peak.webp"],
	"/":["text/html; charset=utf-8", WEB + "index.html"],
	"/duet.js":["text/javascript; charset=utf-8", "res://addons/duet/browser.js"],
	"/game.js":["text/javascript; charset=utf-8", WEB + "game.js"],
	"/board.js":["text/javascript; charset=utf-8", WEB + "board.js"],
	"/mobile.css":["text/css; charset=utf-8", WEB + "mobile.css"]
}

var addresses := Browser.addresses()
var index := 0
var url := ""
var qr: ImageTexture
var problem := ""
var _assets := {}
var _local_only := false

func open(local_only := false) -> void:
	_local_only = local_only
	if local_only:
		addresses.assign(["127.0.0.1"])
	if not _load_assets():
		problem = "手机页面缺失，请检查导出文件"
		return
	bind_address(0)

func next_address() -> void:
	if room.online:
		return
	if not _local_only:
		var current := addresses[index]
		addresses = Browser.addresses()
		index = addresses.find(current)
	bind_address(index + 1)

func bind_address(n: int) -> void:
	if room.online or _assets.is_empty():
		return
	room.close()
	url = ""
	qr = null
	index = posmod(n, addresses.size())
	for port in range(FIRST_PORT, FIRST_PORT + 20, 2):
		var provider := Browser.new(addresses[index], port, _assets)
		if host(provider) == OK:
			problem = ""
			url = provider.url()
			qr = ImageTexture.create_from_image(QR.image(url + "#" + room.pin))
			return
	problem = "无法在该地址开房，请切换网卡或重试"

func _load_assets() -> bool:
	var assets := {}
	for path in FILES:
		var file := FileAccess.get_file_as_bytes(FILES[path][1])
		if file.is_empty():
			return false
		assets[path] = [FILES[path][0], file]
	for i in Ink.PORTRAITS.size():
		var idle := FileAccess.get_file_as_bytes(WEB + "idle%d.webp" % i)
		if idle.is_empty():return false
		assets["/idle%d.webp" % i] = ["image/webp",idle]
		var ending := FileAccess.get_file_as_bytes(WEB + "verdict%d.webp" % i)
		if ending.is_empty():return false
		assets["/verdict%d.webp" % i] = ["image/webp",ending]
		var fall := FileAccess.get_file_as_bytes(WEB + "tumble%d.webp" % i)
		if fall.is_empty():return false
		assets["/tumble%d.webp" % i] = ["image/webp",fall]
		assets["/p%d.png" % i] = ["image/png", Ink.PORTRAITS[i].get_image().save_png_to_buffer()]
	var scene: Image = Realm.BACKS[_info.stage].get_image()
	if scene.is_compressed():
		scene.decompress()
	scene.resize(720, roundi(scene.get_height() * 720.0 / scene.get_width()))
	assets["/stage.jpg"] = ["image/jpeg", scene.save_jpg_to_buffer(.83)]
	assets["/actors.png"] = ["image/png", Actors.get_image().save_png_to_buffer()]
	assets["/paper.png"] = ["image/png", PaperCut.get_image().save_png_to_buffer()]
	assets["/charm.png"] = ["image/png", ThunderCharm.get_image().save_png_to_buffer()]
	assets["/attendant.png"] = ["image/png", Attendant.get_image().save_png_to_buffer()]
	assets["/leigong.png"] = ["image/png", ThunderLord.get_image().save_png_to_buffer()]
	assets["/moon_fox.png"] = ["image/png", MoonFox.get_image().save_png_to_buffer()]
	assets["/forge.png"] = ["image/png", Forge.get_image().save_png_to_buffer()]
	assets["/mourning.png"] = ["image/png", Lantern.get_image().save_png_to_buffer()]
	_assets = assets
	return true
