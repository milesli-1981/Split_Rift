extends "res://addons/duet/transport.gd"
## Local browser adapter. HTTP on the selected interface, WebSocket on port+1.
## All files are explicitly supplied by the caller, never resolved from URLs.
const LIMIT = 12
const HEADER_LIMIT = 4096
const MAX_PACKET = 1024
const MAX_PENDING = 32768
const HANDSHAKE_MS = 5000
const HTTP_MS = 15000

var address: String
var port: int
var pages: Dictionary
var _http := TCPServer.new()
var _ws := TCPServer.new()
var _downloads := []
var _peers := {}
var _pending := {}
var _next_id := 0

static func addresses() -> Array[String]:
	var result: Array[String] = []
	for prefix in ["192.168.", "10.", "172."]:
		for ip in IP.get_local_addresses():
			if not ip.begins_with(prefix) or ip in result or not ip.is_valid_ip_address():
				continue
			if prefix == "172." and int(ip.get_slice(".", 1)) not in range(16, 32):
				continue
			result.append(ip)
	if result.is_empty():
		result.append("127.0.0.1")
	return result

func _init(ip: String, first_port: int, assets: Dictionary):
	address = ip
	port = first_port
	pages = assets

func url() -> String:
	return "http://%s:%d/" % [address, port]

func open() -> Error:
	if not address.is_valid_ip_address() or address == "0.0.0.0" or port < 1024 or port >= 65535:
		return ERR_INVALID_PARAMETER
	var err := _http.listen(port, address)
	if err != OK:
		return err
	err = _ws.listen(port + 1, address)
	if err != OK:
		_http.stop()
	return err

func poll() -> Array:
	var now := Time.get_ticks_msec()
	_serve(now)
	var events := []
	for _n in LIMIT:
		if not _ws.is_connection_available():
			break
		var stream := _ws.take_connection()
		if _peers.size() >= LIMIT:
			stream.disconnect_from_host()
			continue
		stream.set_no_delay(true)
		var peer := WebSocketPeer.new()
		peer.inbound_buffer_size = 8192
		peer.outbound_buffer_size = 262144
		peer.max_queued_packets = 48
		if peer.accept_stream(stream) != OK:
			continue
		_next_id += 1
		_peers[_next_id] = peer
		_pending[_next_id] = now
	for id in _peers.keys():
		var peer: WebSocketPeer = _peers[id]
		peer.poll()
		if _pending.has(id) and now - _pending[id] > HANDSHAKE_MS:
			drop(id)
			events.append([id, null])
			continue
		if peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
			for _n in mini(16, peer.get_available_packet_count()):
				var bytes := peer.get_packet()
				if bytes.size() > MAX_PACKET or not peer.was_string_packet():
					drop(id)
					events.append([id, null])
					break
				events.append([id, bytes.get_string_from_utf8()])
		elif peer.get_ready_state() != WebSocketPeer.STATE_CONNECTING:
			drop(id)
			events.append([id, null])
	return events

func send_text(id: int, text: String, discardable: bool) -> bool:
	var peer: WebSocketPeer = _peers.get(id)
	if not peer or peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	if discardable and peer.get_current_outbound_buffered_amount() > MAX_PENDING:
		return false
	_pending.erase(id)
	return peer.send_text(text) == OK

func drop(id: int) -> void:
	if _peers.has(id):
		var peer: WebSocketPeer = _peers[id]
		if peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
			peer.close()
			peer.poll()
		_peers.erase(id)
	_pending.erase(id)

func close() -> void:
	_http.stop()
	_ws.stop()
	for id in _peers.keys():
		drop(id)
	for job in _downloads:
		job.socket.disconnect_from_host()
	_downloads.clear()

func _serve(now: int) -> void:
	for _n in LIMIT:
		if not _http.is_connection_available():
			break
		var socket := _http.take_connection()
		if _downloads.size() >= LIMIT:
			socket.disconnect_from_host()
			continue
		socket.set_no_delay(true)
		_downloads.append({"socket":socket, "at":now, "request":"", "body":PackedByteArray(), "offset":0})
	for i in range(_downloads.size() - 1, -1, -1):
		var job: Dictionary = _downloads[i]
		var socket: StreamPeerTCP = job.socket
		socket.poll()
		if now - job.at > HTTP_MS or socket.get_status() != StreamPeerTCP.STATUS_CONNECTED or _transfer(job, socket):
			socket.disconnect_from_host()
			_downloads.remove_at(i)

func _transfer(job: Dictionary, socket: StreamPeerTCP) -> bool:
	if job.body.is_empty():
		var size := socket.get_available_bytes()
		if size == 0:
			return false
		if size + job.request.length() > HEADER_LIMIT:
			return true
		var read := socket.get_partial_data(size)
		if read[0] != OK:
			return true
		job.request += read[1].get_string_from_ascii()
		if not job.request.contains("\r\n\r\n"):
			return false
		var line: PackedStringArray = job.request.get_slice("\r\n", 0).split(" ")
		var path := ""
		if line.size() == 3 and line[0] == "GET":
			path = line[1].get_slice("?", 0)
		var file: Array = pages.get(path, ["text/plain", "Not found".to_utf8_buffer()])
		var status := "200 OK" if pages.has(path) else "404 Not Found"
		var head := "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\n" % [status, file[0], file[1].size()]
		head += "Connection: close\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nReferrer-Policy: no-referrer\r\n"
		head += "Content-Security-Policy: default-src 'self'; connect-src 'self' ws://%s:%d; frame-ancestors 'none'; base-uri 'none'\r\n\r\n" % [address, port + 1]
		job.body = head.to_utf8_buffer()
		job.body.append_array(file[1])
	var chunk: PackedByteArray = job.body.slice(job.offset, job.offset + 65536)
	var sent := socket.put_partial_data(chunk)
	if sent[0] != OK:
		return true
	job.offset += sent[1]
	return job.offset >= job.body.size()
