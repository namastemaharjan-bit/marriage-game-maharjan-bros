class_name RoomManager
extends RefCounted

## Server-side room and match logic for online play, independent of the
## socket layer so it can be unit tested.

const MIN_PLAYERS := 2
const MAX_PLAYERS := 5
const CODE_LENGTH := 4

var rooms := {}  # code -> room


func _make_code() -> String:
	var alphabet := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	while true:
		var code := ""
		for i in CODE_LENGTH:
			code += alphabet[rng.randi_range(0, alphabet.length() - 1)]
		if not rooms.has(code):
			return code
	return ""


func create_room(host_name: String, max_players := 4) -> Dictionary:
	var code := _make_code()
	var room := {
		"code": code,
		"seats": [host_name] as Array,
		"max": clampi(max_players, MIN_PLAYERS, MAX_PLAYERS),
		"game": null,
		"host": 0,
	}
	rooms[code] = room
	return room


func join_room(code: String, player_name: String) -> Dictionary:
	if not rooms.has(code):
		return {"error": "No room with that code."}
	var room: Dictionary = rooms[code]
	if room["game"] != null:
		return {"error": "That game has already started."}
	if room["seats"].size() >= room["max"]:
		return {"error": "That table is full."}
	room["seats"].append(player_name)
	return room


func room_info(room: Dictionary) -> Dictionary:
	return {
		"code": room["code"],
		"seats": room["seats"],
		"max": room["max"],
		"started": room["game"] != null,
		"host": room["host"],
	}


## Creates the Game for a room. Also used for a rematch.
func start_room(code: String) -> bool:
	if not rooms.has(code):
		return false
	var room: Dictionary = rooms[code]
	var seats: Array = room["seats"]
	if seats.size() < MIN_PLAYERS:
		return false
	var game := Game.new(seats.size())
	for i in seats.size():
		game.players[i].name = seats[i]
	room["game"] = game
	return true


## Applies a player action. [param seat] is the player's seat index.
func act(code: String, seat: int, action: Dictionary) -> bool:
	if not rooms.has(code):
		return false
	var room: Dictionary = rooms[code]
	if room["game"] == null:
		return false
	var game: Game = room["game"]
	if game.is_over() or seat < 0 or seat >= game.players.size():
		return false
	if game.current() != game.players[seat]:
		return false
	match action.get("a", ""):
		"draw_stock":
			return game.draw_stock()
		"draw_discard":
			return game.draw_discard()
		"see":
			var pure := MeldFinder.find_pure_melds(game.players[seat].hand, Game.PURE_MELDS_TO_SEE)
			return game.see_maal(pure)
		"discard":
			if not action.has("card"):
				return false
			return game.discard_card(Card.from_dict(action["card"]))
		"declare":
			if not action.has("card"):
				return false
			var card := Card.from_dict(action["card"])
			var idx := -1
			for i in game.players[seat].hand.size():
				if game.players[seat].hand[i].same_card(card):
					idx = i
					break
			if idx == -1:
				return false
			return game.declare(idx)
	return false


func _cards(cards: Array) -> Array:
	var out := []
	for c: Card in cards:
		out.append(c.to_dict())
	return out


func _melds(melds: Array) -> Array:
	var out := []
	for m: Array in melds:
		out.append(_cards(m))
	return out


## What one player is allowed to know. Other hands are redacted to counts.
func state_view(code: String, seat: int) -> Dictionary:
	var game: Game = rooms[code]["game"]
	var players := []
	for i in game.players.size():
		var p := game.players[i]
		players.append({
			"name": p.name,
			"count": p.hand.size(),
			"seen": p.seen,
			"score": p.score,
			"melds": p.melds.size(),
		})
	var me := game.players[seat]
	var view := {
		"seat": seat,
		"code": code,
		"hand": _cards(me.hand),
		"melds": _melds(me.melds),
		"players": players,
		"turn": game.turn,
		"phase": game.phase,
		"stock": game.stock.size(),
		"discard_top": game.discard.back().to_dict() if not game.discard.is_empty() else null,
		"discard_count": game.discard.size(),
		"over": game.is_over(),
		"winner": game.winner,
		"hand_scores": game.hand_scores,
		"host": rooms[code]["host"],
		"log": game.log_lines.slice(maxi(0, game.log_lines.size() - 5)),
		"can_draw": not game.is_over() and game.current() == me and game.phase == Game.Phase.DRAW,
		"can_take": not game.is_over() and game.current() == me and game.phase == Game.Phase.DRAW and game.can_take_discard(),
		"can_see": game.can_see(me),
		"can_declare": game.can_declare(me),
	}
	if me.seen and game.tiplu != null:
		view["tiplu"] = game.tiplu.to_dict()
	return view
