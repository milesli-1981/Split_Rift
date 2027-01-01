extends RefCounted
## Native client. Only server-confirmed frames advance the normal duel and tape.
const W=preload("res://rift/network/wire.gd")
const ERRORS={"lost":"对手离开或连接中断","left":"对方已离开","timeout":"等待超时，请重新连接","room":"房间不存在或已满","version":"对战版本不一致，请更新游戏","steam":"Steam 身份验证失败","duplicate":"此 Steam 账号已在线","rate":"发送过于频繁"}
var url=""
var auth="guest"
var state="choose"
var note=""
var code=""
var seat=-1
var match_info={}
var pending=[]
var socket:WebSocketPeer
var hello={}
var last=0
var ping=0
var seq=0
var received=0
var confirmed_at=0
var steam
var ticket_handle=0
static var steam_started=false

# GameArena's existing guest relay repeats the latest input from each player.
# Its clock starts before the intro. Wait for both peers on the same frame.
const RELAY_ID=W.VERSION+"/relay-1"
var relay=false
var transport_tick=0
var relay_sent=0
var relay_deadline=0
var edges=[0,0,0]
var seen=[[0,0,0],[0,0,0]]
var local_cmd=[0,0,0]
var checkpoint=[]
var peer_scores={}
var local_scores={}
var final_pair=false

func _init():
	var config=ConfigFile.new()
	var folder=ProjectSettings.globalize_path("res://") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()
	if config.load(folder.path_join("rift-online.cfg"))!=OK:
		config.load("user://rift-online.cfg")
	url=str(config.get_value("online","server","")).strip_edges()
	auth=str(config.get_value("online","auth","guest"))
	relay=config.get_value("online","mode","authority")=="relay"
	if url=="":note="请先在 rift-online.cfg 填写对战服地址"

func enter(method:String,hero:int,stage:int):
	if state!="choose":return
	if method=="join" and (code.length()!=6 or not code.is_valid_int()):
		note="请输入六位房间码"
		return
	if url=="":return
	if not (url.begins_with("wss://") or url.begins_with("ws://")) or auth not in ["guest","steam"]:
		fail("请检查服务器地址与认证方式")
		return
	if relay and auth!="guest":
		fail("转发模式仅支持访客")
		return
	if auth=="steam" and not url.begins_with("wss://"):
		fail("Steam 登录需要 wss 加密地址")
		return
	socket=WebSocketPeer.new()
	socket.max_queued_packets=256
	if method!="join":code=""
	hello={"op":"enter","game":W.GAME,"version":W.VERSION,"kind":method,"hero":hero,"stage":stage,"code":code}
	if relay:
		hello.game="demo"
		hello.version="1"
	state="connecting"
	note="正在连接对战服"
	last=Time.get_ticks_msec()
	ping=last
	if socket.connect_to_url(url)!=OK:fail("服务器地址无效")

func _ticket():
	if not Engine.has_singleton("Steam"):
		var folder=ProjectSettings.globalize_path("res://build") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()
		var path=folder.path_join("steam/godotsteam.gdextension")
		if FileAccess.file_exists(path):GDExtensionManager.load_extension(path)
	if not Engine.has_singleton("Steam"):
		fail("此版本没有安装 GodotSteam")
		return
	steam=Engine.get_singleton("Steam")
	if not steam.has_method("getAuthTicketForWebApi") or not steam.has_signal("get_ticket_for_web_api"):
		fail("请检查 GodotSteam 版本")
		return
	if not steam_started:
		var init=steam.call("steamInitEx",0,false)
		steam_started=init is Dictionary and init.get("status",-1)==0
	if not steam_started or not steam.call("loggedOn"):
		fail("请从 Steam 启动并登录")
		return
	steam.connect("get_ticket_for_web_api",_ticket_ready)
	ticket_handle=steam.call("getAuthTicketForWebApi",W.IDENTITY)
	if not ticket_handle:fail("无法获取 Steam 票据")

func _ticket_ready(handle,result,count,data):
	if state!="auth" or handle!=ticket_handle:return
	if result!=1 or count<=0 or count>data.size():
		fail("Steam 票据无效")
		return
	hello.ticket=PackedByteArray(data).slice(0,count).hex_encode()
	send(hello)
	hello.erase("ticket")

func send(packet):
	if not socket or socket.get_ready_state()!=WebSocketPeer.STATE_OPEN or socket.send_text(JSON.stringify(packet))!=OK:
		fail("与对战服的连接中断")

func close():
	if steam:
		if steam.is_connected("get_ticket_for_web_api",_ticket_ready):steam.disconnect("get_ticket_for_web_api",_ticket_ready)
		if ticket_handle:steam.call("cancelAuthTicket",ticket_handle)
		steam=null
		ticket_handle=0
	if socket:socket.close()
	socket=null

func fail(reason):
	note=reason
	state="error"
	close()

func poll():
	if steam and steam_started:steam.call("run_callbacks")
	if not socket:return
	var now=Time.get_ticks_msec()
	if relay and relay_deadline>0 and now>relay_deadline:
		return fail("等待对方同步超时")
	if now-last>16000 or (state=="play" and received>0 and now-confirmed_at>10000):
		fail("连接超时，请检查服务器")
		return
	socket.poll()
	if socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		fail(ERRORS.get(socket.get_close_reason(),ERRORS.lost if seat>=0 else "无法连接对战服或连接已断开"))
		return
	if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN:return
	if relay and seat>=0 and now-relay_sent>=130:
		_relay_send()
		if not socket:return
	if now-ping>3000:
		ping=now
		send({"op":"ping"})
	while socket and socket.get_available_packet_count():
		last=now
		var msg=JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if not msg is Dictionary:
			fail("无效的对战数据")
			return
		_receive(msg)

func _receive(m):
	match m.get("op"):
		"hello":
			if state!="connecting" or m.get("protocol")!=1 or not m.get("games") is Dictionary or not m.games.get(hello.game) is Dictionary or m.games[hello.game].get("version")!=hello.version:return fail(ERRORS.version)
			if m.games[hello.game].get("auth")!=auth:return fail("认证方式与对战服不一致")
			state="auth"
			if auth=="steam":_ticket()
			else:send(hello)
		"error":fail(ERRORS.get(m.get("reason"),"对战服拒绝了连接"))
		"wait":
			if state!="auth":return fail("房间状态异常")
			state="waiting"
			code=str(m.get("code",""))
			note="等待好友加入" if code!="" else "正在匹配对手"
		"match":
			if relay:
				if state not in ["auth","waiting"] or not W.integer(m.get("seat"),1) or not W.integer(m.get("seed"),2147483646):
					return fail("无效的对局信息")
				seat=int(m.seat)
				match_info={"seed":int(m.seed),"seat":seat}
				state="sync"
				note="正在核对双方版本"
				relay_deadline=Time.get_ticks_msec()+45000
				send({"op":"ready"})
				if socket:_relay_send()
				return
			var h=m.get("heroes")
			if state not in ["auth","waiting"] or not W.integer(m.get("seat"),1) or not W.integer(m.get("stage"),3) or not W.integer(m.get("seed"),2147483646) or not h is Array or h.size()!=2 or not W.integer(h[0],5) or not W.integer(h[1],5):
				return fail("无效的对局信息")
			match_info=m
			seat=int(m.seat)
			state="matched"
		"frame":
			if relay:return _relay_frame(m)
			var pair=m.get("pair")
			if state!="play" or pending.size()>=240 or m.get("tick")!=received+1 or not pair is Array or pair.size()!=2 or not W.valid(pair[0]) or not W.valid(pair[1]):
				return fail("对战帧不同步，请重新匹配")
			confirmed_at=Time.get_ticks_msec()
			received+=1
			pending.append(m)
		"pong":pass
		_:fail("未知对战协议")

func ready():
	if state!="matched":return
	state="play"
	if relay:return _relay_send()
	send({"op":"ready"})

func input(cmd):
	if state!="play":return
	if relay:
		var packed=W.pack(cmd)
		# Edge counters survive input coalescing and do not retrigger on repeats.
		for i in 3:
			var bit=2<<i
			if packed[2]&bit and (i!=0 or not (local_cmd[2]&bit)):edges[i]+=1
		local_cmd=packed
		return _relay_send()
	seq+=1
	send({"op":"input","seq":seq,"cmd":W.pack(cmd)})

func advance(sim,tape=null,clock=.0):
	if pending.is_empty() or state!="play":return
	var m=pending.pop_front()
	var a=W.unpack(m.pair[0])
	var b=W.unpack(m.pair[1])
	if tape:tape.record(sim,a,b,clock)
	sim.advance([a,b])
	if relay:
		if sim.outcome>=0 or sim.tick%120==0:
			checkpoint=W.score(sim)
			local_scores[sim.tick]=checkpoint
			if sim.outcome>=0:
				state="confirm"
				pending.clear()
				relay_deadline=Time.get_ticks_msec()+9000
				_relay_send()
			_check_scores()
		return
	if (sim.outcome>=0 or sim.tick%120==0 or m.has("score")) and not W.agrees(m.get("score"),sim):
		fail("战局与服务器不同步，已中止")
	elif sim.outcome>=0:
		state="done"
		close()

func _relay_send():
	relay_sent=Time.get_ticks_msec()
	seq+=1
	var data={"v":RELAY_ID,"h":hello.hero,"s":hello.stage,"go":state in ["play","confirm"],
		"c":local_cmd,"e":edges,"score":checkpoint}
	send({"op":"input","seq":seq,"cmd":data})

func _check_scores():
	for tick in peer_scores.keys():
		if not local_scores.has(tick):continue
		if peer_scores[tick]!=local_scores[tick]:
			return fail("双方战局不同步，请确认游戏版本")
		if final_pair and state=="confirm" and tick==checkpoint[0]:
			state="done"
			close()
			return
		if peer_scores[tick][1]<0:
			peer_scores.erase(tick)
			local_scores.erase(tick)

func _relay_frame(m):
	var pair=m.get("pair")
	if seat<0 or m.get("tick")!=transport_tick+1 or not pair is Array or pair.size()!=2 or m.get("end",false):
		return fail("转发帧中断，请重新匹配")
	transport_tick+=1
	var both=true
	for part in pair:
		if not part is Dictionary:return fail("无效的玩家数据")
		if part.is_empty():
			both=false
			continue
		if part.get("v")!=RELAY_ID:return fail("双方版本不一致，请使用同一版客户端")
		if not W.integer(part.get("h"),5) or not W.integer(part.get("s"),3) or not part.get("go") is bool or not W.valid(part.get("c")):
			return fail("无效的玩家操作")
		if not part.get("e") is Array or part.e.size()!=3:return fail("无效的按键")
		for n in part.e:
			if not W.integer(n,2147483647):return fail("无效的按键")
		if not part.get("score") is Array:return fail("无效的对局记录")
		if not part.score.is_empty():
			if part.score.size()!=7:return fail("无效的对局记录")
			for value in part.score:
				if not W.integer(value+1 if typeof(value) in [TYPE_INT,TYPE_FLOAT] else null,2147483647):return fail("无效的对局记录")
			if part.score[0]>received or part.score[0]<1:return fail("对局记录帧错误")
	if both and state=="sync":
		match_info.heroes=[int(pair[0].h),int(pair[1].h)]
		match_info.stage=int(pair[0].s)
		state="matched"
	if both:
		var report=pair[1-seat].score
		if not report.is_empty():
			var tick=int(report[0])
			if tick%120!=0 and report[1]<0:return fail("对局记录帧错误")
			if local_scores.has(tick) or checkpoint.is_empty() or tick>checkpoint[0]:
				peer_scores[tick]=report.map(func(v):return int(v))
			final_pair=report[1]>=0 and not pair[seat].score.is_empty() and pair[seat].score[1]>=0
			_check_scores()
			if not socket:return
	if state!="play":return
	if received==0:
		if not both or not pair[0].go or not pair[1].go:return
		relay_deadline=0
	if pending.size()>=240:return fail("对战帧积压，请重新匹配")
	var commands=[]
	for i in 2:
		var part=pair[i]
		if part.is_empty():
			commands.append([0,0,0])
			continue
		var bits=int(part.c[2])&3
		for k in 3:
			var count=int(part.e[k])
			if count>seen[i][k]:bits|=2<<k
			seen[i][k]=count
		commands.append([int(part.c[0]),int(part.c[1]),bits])
	received+=1
	confirmed_at=Time.get_ticks_msec()
	pending.append({"pair":commands})
