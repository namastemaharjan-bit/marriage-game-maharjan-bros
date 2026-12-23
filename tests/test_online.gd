extends SceneTree

## End-to-end online test. Needs the server running:
##   ~/bin/godot-bin --headless --path . -s res://server/server.gd &
##   ~/bin/godot-bin --headless --path . -s tests/test_online.gd

var a: NetClient
var b: NetClient
var checks := 0
var failures := 0
var frames := 0
var code := ""
var joined := false
var started := false
var a_states := 0
var b_drew := false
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
			elif int(v["turn"]) == 1 and int(v["phase"]) == 1:
				check(v["hand"].size() == 22, "Bob holds 22 after drawing")
				done = true
		"error":
			check(false, "server error: " + str(msg.get("msg")))


func _process(_delta: float) -> bool:
	frames += 1
	a.poll()
	b.poll()
	if code != "" and b.is_open() and not joined:
		joined = true
		b.send({"t": "join", "code": code})
	if done:
		print("%d checks, %d failures" % [checks, failures])
		return true
	if frames > 1200:  # ~20 seconds
		printerr("TIMEOUT: online flow did not finish (code=%s started=%s a_states=%d)" % [code, started, a_states])
		print("%d checks, %d failures" % [checks, failures])
		return true
	return false
