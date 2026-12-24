extends SceneTree

## Headless WebSocket server:
##   ~/bin/godot-bin --headless --path . -s res://server/server.gd [-- --port 9080]

const DEFAULT_PORT := 9080

var port := DEFAULT_PORT
var tcp := TCPServer.new()
var clients := {}  # id -> {ws, name, room, seat, token}
var rooms := RoomManager.new()
var next_id := 1


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--port" and i + 1 < args.size():
			port = int(args[i + 1])
	var err := tcp.listen(port)
	if err != OK:
		printerr("Could not listen on port %d: %s" % [port, error_string(err)])
		quit(1)
		return
	print("Marriage server listening on ws://0.0.0.0:%d" % port)


func _process(_delta: float) -> bool:
	while tcp.is_connection_available():
		var conn := tcp.take_connection()
		var ws := WebSocketPeer.new()
		if ws.accept_stream(conn) != OK:
			continue
		var id := next_id
		next_id += 1
		clients[id] = {"ws": ws, "name": "", "room": "", "seat": -1, "token": ""}

	for id: int in clients.keys():
		var ws: WebSocketPeer = clients[id]["ws"]
		ws.poll()
		var st := ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			while ws.get_available_packet_count() > 0:
				_handle(id, ws.get_packet().get_string_from_utf8())
		elif st == WebSocketPeer.STATE_CLOSED:
			_drop(id)

	# Turn timers: the server plays for anyone who takes too long.
	for code: String in rooms.process_timeouts(_now()):
		_broadcast_state(code)
	return false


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
			if code == "" or clients[id]["seat"] != rooms.rooms[code]["host"]:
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
		"ping":
			_send(id, {"t": "pong"})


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
	for id: int in clients.keys():
		var c: Dictionary = clients[id]
		if c["room"] == code:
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
	if room["game"] == null:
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
