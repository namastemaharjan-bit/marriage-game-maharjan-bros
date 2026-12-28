extends SceneTree

## Headless WebSocket server, with an HTTP download page for the APKs:
##   ~/bin/godot-bin --headless --path . -s res://server/server.gd [-- --port 9080 --http-port 9081]

const DEFAULT_PORT := 9080
const HTTP_DEFAULT_PORT := 9081
## Version/APK name come from AppVersion (single source of truth).
const HTTP_CHUNK := 1 << 18  # bytes sent per frame
const DOWNLOAD_EXTS := ["apk", "idsig", "png"]

var port := DEFAULT_PORT
var tcp := TCPServer.new()
var clients := {}  # id -> {ws, name, room, seat, token}
var rooms := RoomManager.new()
var next_id := 1

var http_port := HTTP_DEFAULT_PORT
var http := TCPServer.new()
var downloads := {}  # id -> {peer, incoming, outgoing, offset}
var next_download_id := 1


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--port" and i + 1 < args.size():
			port = int(args[i + 1])
		elif args[i] == "--http-port" and i + 1 < args.size():
			http_port = int(args[i + 1])
	var err := tcp.listen(port)
	if err != OK:
		printerr("Could not listen on port %d: %s" % [port, error_string(err)])
		quit(1)
		return
	print("Marriage server listening on ws://0.0.0.0:%d" % port)
	var http_err := http.listen(http_port)
	if http_err == OK:
		print("Download page: http://%s:%d/" % [_local_ip(), http_port])
	else:
		printerr("Could not start the download page on port %d: %s" % [http_port, error_string(http_err)])


func _apk_name() -> String:
	return "marriage-%s.apk" % AppVersion.VERSION_NAME


func _host_from_header(header_text: String) -> String:
	for line: String in header_text.split("\r\n"):
		var idx := line.find(":")
		if idx > 0 and line.substr(0, idx).strip_edges().to_lower() == "host":
			return line.substr(idx + 1).strip_edges()
	return ""


func _local_ip() -> String:
	for addr in IP.get_local_addresses():
		if addr.count(".") == 3 and not addr.begins_with("127.") and not addr.begins_with("169.254."):
			return addr
	return "localhost"


func _process(_delta: float) -> bool:
	while tcp.is_connection_available():
		var conn := tcp.take_connection()
		var ws := WebSocketPeer.new()
		if ws.accept_stream(conn) != OK:
			continue
		var id := next_id
		next_id += 1
		clients[id] = {"ws": ws, "name": "", "room": "", "seat": -1, "token": ""}
	_process_http()

	for id: int in clients.keys():
		var ws: WebSocketPeer = clients[id]["ws"]
		ws.poll()
		var st := ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			while ws.get_available_packet_count() > 0:
				_handle(id, ws.get_packet().get_string_from_utf8())
		elif st == WebSocketPeer.STATE_CLOSED:
			_drop(id)

	# Turn timers and auto-starting public rooms.
	for code: String in rooms.process_timeouts(_now()):
		_broadcast_room(code)
		_broadcast_state(code)
	return false


func _process_http() -> void:
	while http.is_connection_available():
		var peer := http.take_connection()
		var id := next_download_id
		next_download_id += 1
		downloads[id] = {
			"peer": peer,
			"incoming": PackedByteArray(),
			"outgoing": PackedByteArray(),
			"offset": 0,
		}
	for id: int in downloads.keys():
		var d: Dictionary = downloads[id]
		var peer: StreamPeerTCP = d["peer"]
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			downloads.erase(id)
			continue
		if d["outgoing"].is_empty():
			var avail := peer.get_available_bytes()
			if avail > 0:
				d["incoming"].append_array(peer.get_partial_data(avail)[1])
			var text := (d["incoming"] as PackedByteArray).get_string_from_ascii()
			var header_end := text.find("\r\n\r\n")
			if header_end != -1:
				_prepare_http_response(d, text.substr(0, header_end))
			elif text.length() > 65536:
				downloads.erase(id)
				peer.disconnect_from_host()
		else:
			var outgoing: PackedByteArray = d["outgoing"]
			var offset: int = d["offset"]
			if offset < outgoing.size():
				var chunk := outgoing.slice(offset, mini(outgoing.size(), offset + HTTP_CHUNK))
				var res := peer.put_partial_data(chunk)
				if res[0] == OK:
					d["offset"] = offset + int(res[1])
			if int(d["offset"]) >= outgoing.size():
				peer.disconnect_from_host()
				downloads.erase(id)


func _prepare_http_response(d: Dictionary, header_text: String) -> void:
	var lines := header_text.split("\r\n")
	var parts := lines[0].split(" ")
	var method := parts[0] if parts.size() > 0 else ""
	var path := parts[1] if parts.size() > 1 else "/"
	var head_only := method == "HEAD"

	var status := "200 OK"
	var content_type := "text/html; charset=utf-8"
	var body := PackedByteArray()
	var file_name := ""

	if method != "GET" and not head_only:
		status = "405 Method Not Allowed"
		body = "<h1>405 Method Not Allowed</h1>".to_utf8_buffer()
	elif path == "/version" or path == "/version.json":
		# Build the download URL from the Host the client actually used,
		# so LAN and Tailscale clients both get a reachable address.
		var host := _host_from_header(header_text)
		if host == "":
			host = "%s:%d" % [_local_ip(), http_port]
		var info := {
			"version_code": AppVersion.VERSION_CODE,
			"version_name": AppVersion.VERSION_NAME,
			"apk_name": _apk_name(),
			"download_url": "http://%s/%s" % [host, _apk_name()],
			"changelog": "Login redesign + bug fixes",
		}
		body = JSON.stringify(info).to_utf8_buffer()
		content_type = "application/json"
	elif path == "/" or path == "/index.html":
		body = _index_html(_host_from_header(header_text)).to_utf8_buffer()
	else:
		var file := _safe_download(path)
		if file == "":
			status = "404 Not Found"
			body = "<h1>404 Not Found</h1>".to_utf8_buffer()
		else:
			body = FileAccess.get_file_as_bytes(file)
			content_type = _mime_type(file.get_extension())
			file_name = file.get_file()

	var header := "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nConnection: close\r\n" % [
		status, content_type, body.size()]
	if file_name != "":
		header += "Content-Disposition: attachment; filename=\"%s\"\r\n" % file_name
	header += "\r\n"
	d["outgoing"] = header.to_utf8_buffer() if head_only else header.to_utf8_buffer() + body
	d["offset"] = 0


## Only serves files that exist in build/ with an allowed extension.
func _safe_download(raw_path: String) -> String:
	var path := raw_path.get_slice("?", 0).uri_decode()
	path = path.trim_prefix("/")
	if path.contains("..") or path.contains("\\") or path == "":
		return ""
	var build_dir := ProjectSettings.globalize_path("res://build")
	var full := build_dir.path_join(path)
	if full.get_base_dir() != build_dir:
		return ""
	if not DOWNLOAD_EXTS.has(full.get_extension().to_lower()):
		return ""
	if not FileAccess.file_exists(full):
		return ""
	return full


func _mime_type(ext: String) -> String:
	match ext.to_lower():
		"apk":
			return "application/vnd.android.package-archive"
		"png":
			return "image/png"
		_:
			return "application/octet-stream"


func _human_size(bytes: int) -> String:
	if bytes > 1048576:
		return "%.1f MB" % (bytes / 1048576.0)
	if bytes > 1024:
		return "%.1f KB" % (bytes / 1024.0)
	return "%d B" % bytes


func _index_html(host_header: String) -> String:
	var ws_host := host_header.split(":")[0] if host_header != "" else _local_ip()
	var build_dir := ProjectSettings.globalize_path("res://build")
	var names := PackedStringArray()
	var dir := DirAccess.open(build_dir)
	if dir != null:
		for f in dir.get_files():
			if DOWNLOAD_EXTS.has(f.get_extension().to_lower()):
				names.append(f)
	names.sort()
	var items := ""
	for f in names:
		var size := 0
		var file := FileAccess.open(build_dir.path_join(f), FileAccess.READ)
		if file != null:
			size = file.get_length()
			file.close()
		items += "<li><a href=\"/%s\">%s</a> <span class=\"size\">(%s)</span></li>" % [
			f.uri_encode(), f, _human_size(size)]
	if items == "":
		items = "<li>No builds yet</li>"
	return """<!doctype html>
<html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Marriage downloads</title>
<style>
body { font-family: sans-serif; background: #0d4020; color: #eee; padding: 24px; }
h1 { color: #f2d16b; }
a { color: #9fe8c0; font-size: 1.1em; }
li { margin: 10px 0; }
.size { color: #9aa; }
</style></head>
<body><h1>Marriage</h1><h2>Downloads</h2><ul>""" + items + """</ul>
<p class="size">Install the APK on your Android phone. Online play: ws://""" + ws_host + """:%d</p>
</body></html>""" % port


func _send(id: int, msg: Dictionary) -> void:
	if not clients.has(id):
		return
	var ws: WebSocketPeer = clients[id]["ws"]
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(msg))


func _error(id: int, text: String) -> void:
	_send(id, {"t": "error", "msg": text})


func _handle(id: int, text: String) -> void:
	var msg = JSON.parse_string(text)
	if not msg is Dictionary:
		return
	match msg.get("t", ""):
		"hello":
			var player_name := str(msg.get("name", "Player")).strip_edges()
			if player_name == "":
				player_name = "Player"
			clients[id]["name"] = player_name.substr(0, 20)
			_send(id, {"t": "welcome", "id": id})
		"reconnect":
			var found := rooms.find_token(str(msg.get("token", "")))
			if found.is_empty():
				_error(id, "That session has expired.")
				return
			var rcode: String = found["code"]
			var rseat: int = found["seat"]
			clients[id]["room"] = rcode
			clients[id]["seat"] = rseat
			clients[id]["token"] = str(msg.get("token", ""))
			var seat_name: String = rooms.rooms[rcode]["seats"][rseat]
			if seat_name.ends_with(" (offline)"):
				rooms.rooms[rcode]["seats"][rseat] = seat_name.trim_suffix(" (offline)")
			_send(id, {"t": "reconnected", "code": rcode, "seat": rseat})
			_broadcast_room(rcode)
			_broadcast_state(rcode)
		"create":
			if clients[id]["room"] != "":
				_error(id, "You are already at a table.")
				return
			var room := rooms.create_room(clients[id]["name"], int(msg.get("players", 4)))
			clients[id]["room"] = room["code"]
			clients[id]["seat"] = 0
			clients[id]["token"] = room["tokens"][0]
			_send(id, {"t": "token", "token": clients[id]["token"]})
			_broadcast_room(room["code"])
		"join":
			if clients[id]["room"] != "":
				_error(id, "You are already at a table.")
				return
			var code := str(msg.get("code", "")).strip_edges().to_upper()
			var room := rooms.join_room(code, clients[id]["name"])
			if room.has("error"):
				_error(id, room["error"])
				return
			clients[id]["room"] = code
			clients[id]["seat"] = room["seats"].size() - 1
			clients[id]["token"] = room["tokens"].back()
			_send(id, {"t": "token", "token": clients[id]["token"]})
			_broadcast_room(code)
		"quick":
			if clients[id]["room"] != "":
				_error(id, "You are already at a table.")
				return
			var room := rooms.quick_join(clients[id]["name"], _now())
			clients[id]["room"] = room["code"]
			clients[id]["seat"] = room["seats"].size() - 1
			clients[id]["token"] = room["tokens"].back()
			_send(id, {"t": "token", "token": clients[id]["token"]})
			_broadcast_room(room["code"])
			_broadcast_state(room["code"])
		"start":
			var code: String = clients[id]["room"]
			if code == "" or clients[id]["seat"] != rooms.rooms[code]["host"]:
				_error(id, "Only the host can start the game.")
				return
			if not rooms.start_room(code, _now()):
				_error(id, "Need at least %d players to start." % RoomManager.MIN_PLAYERS)
				return
			_broadcast_room(code)
			_broadcast_state(code)
		"rematch":
			var code: String = clients[id]["room"]
			if code == "" or not rooms.rooms.has(code):
				_error(id, "You are not at a table.")
				return
			var room: Dictionary = rooms.rooms[code]
			if room["game"] != null and not (room["game"] as Game).is_over():
				_error(id, "The game is still running.")
				return
			var is_host: bool = int(clients[id]["seat"]) == int(room["host"])
			if not is_host and not room["public"]:
				_error(id, "Only the host can start a rematch.")
				return
			rooms.start_room(code, _now())
			_broadcast_room(code)
			_broadcast_state(code)
		"action":
			var code: String = clients[id]["room"]
			if code == "":
				_error(id, "You are not at a table.")
				return
			var ok := rooms.act(code, clients[id]["seat"], msg)
			if not ok:
				_error(id, "That move is not allowed.")
			else:
				rooms.refresh_deadline(code, _now())
			_broadcast_state(code)
		"leave":
			_leave_room(id)
		"voice":
			_relay_voice(id, msg)
		"send_code":
			var email := str(msg.get("email", "")).strip_edges()
			var code := str(msg.get("code", "")).strip_edges()
			if email == "" or code == "":
				_send(id, {"t": "code_error", "msg": "Missing email or code."})
				return
			var settings := Mailer.load_settings()
			var mailer := Mailer.new(settings)
			var err := mailer.send(email, "Marriage activation code",
				"तपाईंको Marriage खाताको एक्टिभेसन कोड: %s\n\nYour Marriage activation code: %s" % [code, code])
			if err != "":
				_send(id, {"t": "code_error", "msg": err})
			else:
				_send(id, {"t": "code_sent"})
		"ping":
			_send(id, {"t": "pong"})


## Forwards a voice packet to the other players at the same table.
func _relay_voice(id: int, msg: Dictionary) -> void:
	var code: String = clients[id]["room"]
	if code == "" or not rooms.rooms.has(code) or rooms.rooms[code]["game"] == null:
		return
	var data := str(msg.get("data", ""))
	# Guard: at most ~2 seconds of audio per packet.
	if data == "" or data.length() > 24000:
		return
	var seat: int = clients[id]["seat"]
	for other_id: int in clients.keys():
		var other: Dictionary = clients[other_id]
		if other_id != id and other["room"] == code:
			_send(other_id, {"t": "voice", "seat": seat, "data": data})


func _broadcast_room(code: String) -> void:
	if not rooms.rooms.has(code):
		return
	for id: int in clients.keys():
		var c: Dictionary = clients[id]
		if c["room"] == code:
			var info := rooms.room_info(rooms.rooms[code])
			info["you"] = c["seat"]
			_send(id, {"t": "room", "room": info})


func _broadcast_state(code: String) -> void:
	if not rooms.rooms.has(code) or rooms.rooms[code]["game"] == null:
		return
	var game: Game = rooms.rooms[code]["game"]
	for id: int in clients.keys():
		var c: Dictionary = clients[id]
		# Players waiting for the next game (seats beyond this game) only
		# get room updates.
		if c["room"] == code and int(c["seat"]) >= 0 and int(c["seat"]) < game.players.size():
			_send(id, {"t": "state", "view": rooms.state_view(code, c["seat"])})


func _drop(id: int) -> void:
	if not clients.has(id):
		return
	_leave_room(id)
	clients.erase(id)


func _leave_room(id: int) -> void:
	var c: Dictionary = clients[id]
	var code: String = c["room"]
	if code == "" or not rooms.rooms.has(code):
		c["room"] = ""
		c["seat"] = -1
		return
	var room: Dictionary = rooms.rooms[code]
	var seat: int = c["seat"]
	var game_over: bool = room["game"] != null and (room["game"] as Game).is_over()
	if room["game"] == null or game_over:
		# Before the game starts, free the seat and shift the ones after it.
		if seat >= 0 and seat < room["seats"].size():
			room["seats"].remove_at(seat)
			if seat < room["tokens"].size():
				room["tokens"].remove_at(seat)
		for other_id: int in clients.keys():
			var other: Dictionary = clients[other_id]
			if other["room"] == code and other["seat"] > seat:
				other["seat"] -= 1
		room["host"] = 0
		if room["seats"].is_empty():
			rooms.rooms.erase(code)
		else:
			_broadcast_room(code)
	else:
		# Mid-game the seat stays reserved so indices do not shift; the
		# player can reconnect with their token.
		if seat >= 0 and seat < room["seats"].size():
			var seat_name: String = room["seats"][seat]
			if not seat_name.ends_with(" (offline)"):
				room["seats"][seat] = seat_name + " (offline)"
		_broadcast_room(code)
		_broadcast_state(code)
	c["room"] = ""
	c["seat"] = -1
