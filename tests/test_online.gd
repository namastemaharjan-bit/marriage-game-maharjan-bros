extends SceneTree

## End-to-end online test. Needs the server running:
##   ~/bin/godot-bin --headless --path . -s res://server/server.gd &
##   ~/bin/godot-bin --headless --path . -s res://tests/test_online.gd

var a: NetClient
var b: NetClient
var b2: NetClient
var checks := 0
var failures := 0
var frames := 0
var code := ""
var joined := false
var started := false
var a_states := 0
var b_token := ""
var b_drew := false
var b_reconnected := false
var voice_sent := false
var done := false


func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: " + label)


func _initialize() -> void:
	a = NetClient.new()
	a.opened.connect(func() -> void: a.send({"t": "hello", "name": "Alice"}))
	a.message.connect(_on_a)
	b = NetClient.new()
	b.opened.connect(func() -> void: b.send({"t": "hello", "name": "Bob"}))
	b.message.connect(_on_b)
	a.connect_to_url("ws://127.0.0.1:9080")
	b.connect_to_url("ws://127.0.0.1:9080")


func _on_a(msg: Dictionary) -> void:
	match msg.get("t", ""):
		"welcome":
			a.send({"t": "create", "players": 2})
		"room":
			code = msg["room"]["code"]
			if started:
				for seat_name in msg["room"]["seats"]:
					if str(seat_name).ends_with(" (offline)"):
						check(true, "the seat is marked offline while disconnected")
		"state":
			a_states += 1
			var v: Dictionary = msg["view"]
			if a_states == 1:
				check(v["hand"].size() == 21, "Alice is dealt 21 cards")
				check(int(v["turn"]) == 0, "Alice moves first")
				check(v["players"][1]["count"] == 21, "Bob's card count is visible")
				check(not v["players"][1].has("hand"), "Bob's hand is redacted")
				a.send({"t": "action", "a": "draw_stock"})
			elif a_states == 2:
				check(int(v["phase"]) == 1, "Alice is in the discard phase")
				check(v["hand"].size() == 22, "Alice holds 22 after drawing")
				a.send({"t": "action", "a": "discard", "card": v["hand"][0]})
		"error":
			check(false, "server error: " + str(msg.get("msg")))


func _on_b(msg: Dictionary) -> void:
	match msg.get("t", ""):
		"token":
			b_token = msg["token"]
		"room":
			var room: Dictionary = msg["room"]
			if room["seats"].size() == 2 and not started:
				started = true
				a.send({"t": "start"})
		"state":
			var v: Dictionary = msg["view"]
			if int(v["turn"]) == 1 and int(v["phase"]) == 0 and not b_drew:
				b_drew = true
				b.send({"t": "action", "a": "draw_stock"})
			elif int(v["turn"]) == 1 and int(v["phase"]) == 1 and not b_reconnected:
				check(v["hand"].size() == 22, "Bob holds 22 after drawing")
				check(b_token != "", "Bob received a reconnect token")
				# Drop the connection mid-game and come back with the token.
				b.close()
				b2 = NetClient.new()
				b2.opened.connect(func() -> void:
					b2.send({"t": "hello", "name": "Bob"})
					b2.send({"t": "reconnect", "token": b_token}))
				b2.message.connect(_on_b2)
				b2.connect_to_url("ws://127.0.0.1:9080")
				b_reconnected = true
		"error":
			check(false, "server error: " + str(msg.get("msg")))


func _on_b2(msg: Dictionary) -> void:
	match msg.get("t", ""):
		"reconnected":
			check(int(msg["seat"]) == 1, "reconnect restores Bob's seat")
			check(str(msg["code"]) == code, "reconnect restores the room")
		"state":
			var v: Dictionary = msg["view"]
			check(int(v["seat"]) == 1, "reconnected client sees Bob's seat")
			check(v["hand"].size() == 22, "reconnected client gets Bob's hand back")
			check(int(v["turn"]) == 1, "it is still Bob's turn after reconnecting")
			if not voice_sent:
				voice_sent = true
				a.send({"t": "voice", "data": "AQID"})
		"voice":
			check(int(msg["seat"]) == 0, "voice packet carries the sender's seat")
			check(str(msg["data"]) == "AQID", "voice packet is relayed unchanged")
			done = true
		"error":
			check(false, "reconnect error: " + str(msg.get("msg")))


func _process(_delta: float) -> bool:
	frames += 1
	a.poll()
	b.poll()
	if b2 != null:
		b2.poll()
	if code != "" and b.is_open() and not joined:
		joined = true
		b.send({"t": "join", "code": code})
	if done:
		print("%d checks, %d failures" % [checks, failures])
		quit(1 if failures > 0 else 0)
		return true
	if frames > 1200:  # ~20 seconds
		failures += 1
		printerr("TIMEOUT: online flow did not finish (code=%s started=%s a_states=%d)" % [code, started, a_states])
		print("%d checks, %d failures" % [checks, failures])
		quit(1)
		return true
	return false
