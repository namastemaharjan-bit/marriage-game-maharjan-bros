extends SceneTree

## End-to-end quick-play test. Needs the server running:
##   ~/bin/godot-bin --headless --path . -s res://server/server.gd &
##   ~/bin/godot-bin --headless --path . -s res://tests/test_quick.gd

var c: NetClient
var frames := 0
var got_room := false
var got_state := false
var code := ""


func _initialize() -> void:
	c = NetClient.new()
	c.opened.connect(func() -> void:
		c.send({"t": "hello", "name": "Quick"})
		c.send({"t": "quick"}))
	c.message.connect(_on_msg)
	c.connect_to_url("ws://127.0.0.1:9080")


func _on_msg(msg: Dictionary) -> void:
	match msg.get("t", ""):
		"room":
			got_room = true
			code = str(msg["room"]["code"])
		"state":
			var v: Dictionary = msg["view"]
			print("QUICK_STATE seat=%d players=%d" % [int(v["seat"]), (v["players"] as Array).size()])
			got_state = true
		"error":
			printerr("ERROR: " + str(msg.get("msg")))


func _process(_delta: float) -> bool:
	frames += 1
	c.poll()
	if got_state:
		print("quick play started a game in room " + code)
		quit(0)
		return true
	if frames > 900:  # ~15 seconds
		printerr("TIMEOUT quick play: room=%s started=%s" % [code, got_state])
		quit(1)
		return true
	return false
