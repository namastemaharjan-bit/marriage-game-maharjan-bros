class_name RoomManager
extends RefCounted

## Server-side room and match logic for online play, independent of the
## socket layer so it can be unit tested.

const MIN_PLAYERS := 2
const MAX_PLAYERS := 5
const CODE_LENGTH := 4
## Seconds a player has to make a move before the server plays for them.
const TURN_SECONDS := 60.0

var rooms := {}  # code -> room


func _new_token() -> String:
	return "%08x%08x" % [randi(), randi()]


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
		"tokens": [_new_token()] as Array,
		"max": clampi(max_players, MIN_PLAYERS, MAX_PLAYERS),
		"game": null,
		"host": 0,
		"deadline": 0.0,
		"public": false,
		"auto_start": -1.0,
	}
	rooms[code] = room
	return room


func join_room(code: String, player_name: String, allow_running := false) -> Dictionary:
	if not rooms.has(code):
		return {"error": "No room with that code."}
	var room: Dictionary = rooms[code]
	if room["game"] != null and not (room["game"] as Game).is_over() and not allow_running:
		return {"error": "That game has already started."}
	if room["seats"].size() >= room["max"]:
		return {"error": "That table is full."}
	room["seats"].append(player_name)
	room["tokens"].append(_new_token())
	return room


## Finds the seat for a reconnect token. Returns {code, seat} or {}.
func find_token(token: String) -> Dictionary:
	if token == "":
		return {}
	for code: String in rooms:
		var tokens: Array = rooms[code]["tokens"]
		for seat in tokens.size():
			if tokens[seat] == token:
				return {"code": code, "seat": seat}
	return {}


## Quick play: join a waiting public room (or one whose game just ended), or
## open a new one. Public rooms start on their own.
func quick_join(player_name: String, now: float) -> Dictionary:
	# Prefer a room that is waiting or just finished, then any public room
	# (a player may wait at a running table for the next game).
	for pass_index in 2:
		for code: String in rooms:
			var room: Dictionary = rooms[code]
			if not room["public"] or room["seats"].size() >= room["max"]:
				continue
			var running: bool = room["game"] != null and not (room["game"] as Game).is_over()
			if pass_index == 0 and running:
				continue
			var joined := join_room(code, player_name, true)
			if not joined.has("error"):
				if joined["game"] == null and float(joined["auto_start"]) < 0.0:
					joined["auto_start"] = now + 5.0
				return joined
	var room := create_room(player_name, 4)
	room["public"] = true
	room["auto_start"] = now + 5.0
	return room


func room_info(room: Dictionary) -> Dictionary:
	return {
		"code": room["code"],
		"seats": room["seats"],
		"max": room["max"],
		"started": room["game"] != null,
		"host": room["host"],
	}


## Creates the Game for a room. Also used for a rematch. Public rooms keep two
## bots at the table when only one person is playing.
func start_room(code: String, now := 0.0) -> bool:
	if not rooms.has(code):
		return false
	var room: Dictionary = rooms[code]
	var seats: Array = room["seats"]
	var humans := 0
	for seat_name in seats:
		if not str(seat_name).begins_with("Bot "):
			humans += 1
	if humans == 0:
		return false
	if not room["public"] and seats.size() < MIN_PLAYERS:
		return false
	if room["public"]:
		var target := clampi(maxi(humans, 3), MIN_PLAYERS, 4)
		while seats.size() < target:
			seats.append("Bot %d" % (seats.size() + 1))
			room["tokens"].append("")
	var game := Game.new(seats.size())
	for i in seats.size():
		game.players[i].name = seats[i]
		if str(seats[i]).begins_with("Bot "):
			game.players[i].is_bot = true
	room["game"] = game
	room["deadline"] = now + TURN_SECONDS
	room["bot_next"] = now + 0.8
	room["auto_start"] = -1.0
	return true


## Plays for anyone whose turn timer ran out and starts public rooms that are
## ready. Returns the rooms that changed.
func process_timeouts(now: float) -> Array:
	var changed := []
	for code: String in rooms:
		var room: Dictionary = rooms[code]
		if room["game"] == null:
			if float(room["auto_start"]) > 0.0 and now >= float(room["auto_start"]):
				room["auto_start"] = -1.0
				start_room(code, now)
				changed.append(code)
			continue
		if room["deadline"] <= 0.0:
			continue
		var game: Game = room["game"]
		if game.is_over():
			room["deadline"] = 0.0
			continue
		# Bots play their own turns.
		if game.current().is_bot:
			if now >= float(room.get("bot_next", 0.0)):
				BotAI.take_turn(game, BotAI.Difficulty.NORMAL)
				room["bot_next"] = now + 0.8
				room["deadline"] = now + TURN_SECONDS
				changed.append(code)
			continue
		if now < room["deadline"]:
			continue
		var p := game.current()
		if game.phase == Game.Phase.DRAW:
			game.draw_stock()
		if game.phase == Game.Phase.ACT:
			var card: Card = game.drawn if game.drawn != null else p.hand.back()
			if not game.discard_card(card):
				game.discard_card(p.hand.back())
		game.log_lines.append("%s ran out of time; the server played for them." % p.name)
		room["deadline"] = now + TURN_SECONDS
		changed.append(code)
	return changed


## Restarts the turn timer after a player action or a reconnect.
func refresh_deadline(code: String, now: float) -> void:
	if rooms.has(code) and rooms[code]["game"] != null:
		rooms[code]["deadline"] = now + TURN_SECONDS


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
			var needed := game.pure_melds_needed(game.players[seat])
			var pure := MeldFinder.find_pure_melds(game.players[seat].hand, needed)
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
		var thrown := []
		for card: Card in p.thrown:
			thrown.append(card.to_dict())
		players.append({
			"name": p.name,
			"count": p.hand.size(),
			"seen": p.seen,
			"score": p.score,
			"melds": p.melds.size(),
			"last_thrown": p.last_thrown.to_dict() if p.last_thrown != null else null,
			"thrown": thrown,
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
	if game.is_over():
		var breakdown := []
		for p: Player in game.players:
			var b := game.maal_breakdown(p)
			var entries := []
			for e in b["entries"]:
				entries.append({
					"card": (e["card"] as Card).to_dict(),
					"copies": e["copies"],
					"points": e["points"],
				})
			breakdown.append({"entries": entries, "marriage": b["marriage"], "total": b["total"]})
		view["breakdown"] = breakdown
		if game.tiplu != null:
			view["tiplu_all"] = game.tiplu.to_dict()
	return view
