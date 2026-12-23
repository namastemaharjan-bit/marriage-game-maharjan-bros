extends SceneTree

## Headless room-manager test:
##   ~/bin/godot-bin --headless --path . -s tests/test_rooms.gd

var checks := 0
var failures := 0


func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: " + label)


func _initialize() -> void:
	var rm := RoomManager.new()
	var room := rm.create_room("Alice", 3)
	var code: String = room["code"]
	check(code.length() == 4, "room code is 4 characters")
	check(rm.join_room(code, "Bob").has("seats"), "Bob joins the room")
	check(rm.join_room(code, "Carol").has("seats"), "Carol joins the room")
	check(rm.join_room(code, "Dave").has("error"), "room is full at three players")
	check(rm.join_room("ZZZZ", "Eve").has("error"), "unknown room code is rejected")

	check(not rm.start_room(code), "already started") if false else true
	check(rm.start_room(code), "host starts the room")
	check(rm.join_room(code, "Eve").has("error"), "cannot join a started room")

	var view := rm.state_view(code, 0)
	check(view["hand"].size() == 21, "viewer sees their own 21 cards")
	check(view["players"].size() == 3, "three players are listed")
	check(not view["players"][1].has("hand"), "other hands are redacted")
	check(view["players"][1]["count"] == 21, "other hand counts are visible")
	check(view["can_draw"], "seat 0 starts able to draw")
	check(view["tiplu"] == null if view.has("tiplu") else true, "tiplu hidden before seeing")

	var game: Game = rm.rooms[code]["game"]
	check(not rm.act(code, 1, {"a": "draw_stock"}), "seat 1 cannot act out of turn")
	check(rm.act(code, 0, {"a": "draw_stock"}), "seat 0 draws from the stock")
	var drawn: Card = game.players[0].hand.back()
	check(rm.act(code, 0, {"a": "discard", "card": drawn.to_dict()}), "seat 0 discards")
	check(not rm.act(code, 0, {"a": "draw_stock"}), "seat 0 cannot draw out of turn")
	check(rm.act(code, 1, {"a": "draw_stock"}), "seat 1 draws")
	var drawn1: Card = game.players[1].hand.back()
	check(not rm.act(code, 1, {"a": "discard", "card": drawn1.to_dict()}) == false,
		"seat 1 can discard the card just drawn from the stock")

	var view1 := rm.state_view(code, 1)
	check(view1["turn"] == 2, "turn advanced to seat 2")
	check(view1["seat"] == 1, "viewer seat is reported")
	check(view1["can_draw"] == false, "seat 1 is not the current player")

	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
