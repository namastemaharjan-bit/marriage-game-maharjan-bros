class_name BotAI
extends RefCounted

## Bot opponents with three difficulty levels.

enum Difficulty { EASY, NORMAL, HARD }


## Plays the current player's turn. Returns true if the bot went out.
static func take_turn(game: Game, difficulty := Difficulty.NORMAL) -> bool:
	var p := game.current()

	# Draw: take the discard only when it actually helps.
	if not game.discard.is_empty() and game.can_take_discard() and _wants_discard(game, p, difficulty):
		game.draw_discard()
	else:
		game.draw_stock()

	# See the maal when the remaining pure melds are available (easy bots hesitate).
	if game.can_see(p) and (difficulty != Difficulty.EASY or randf() < 0.5):
		var needed := game.pure_melds_needed(p)
		var pure := MeldFinder.find_pure_melds(p.hand, needed)
		if pure.size() >= needed:
			game.see_maal(pure)

	# Go out if possible (easy bots sometimes miss it).
	if game.can_declare(p) and (difficulty != Difficulty.EASY or randf() < 0.6):
		for i in p.hand.size():
			var rest: Array = p.hand.duplicate()
			rest.remove_at(i)
			if MeldFinder.can_partition(rest, game.maal):
				return game.declare(i)

	game.discard_card(_worst_card(game, p, difficulty))
	return false


static func _wants_discard(game: Game, p: Player, difficulty: Difficulty) -> bool:
	if not p.seen:
		return _discard_completes_pure(game, p)
	var top: Card = game.discard.back()
	match difficulty:
		Difficulty.EASY:
			return randf() < 0.3
		Difficulty.NORMAL:
			return _discard_completes_pure(game, p)
		_:
			return _discard_completes_any(game, p, top)


static func _discard_completes_pure(game: Game, p: Player) -> bool:
	var top: Card = game.discard.back()
	for i in p.hand.size():
		for j in range(i + 1, p.hand.size()):
			if Meld.is_pure([top, p.hand[i], p.hand[j]]):
				return true
	return false


static func _discard_completes_any(game: Game, p: Player, top: Card) -> bool:
	for i in p.hand.size():
		for j in range(i + 1, p.hand.size()):
			if Meld.kind([top, p.hand[i], p.hand[j]], game.maal, p.seen) != Meld.Kind.INVALID:
				return true
	return false


## Higher means more worth keeping.
static func _keep_score(game: Game, p: Player, card: Card, difficulty: Difficulty) -> int:
	if p.seen and game.maal != null and game.maal.is_wild(card):
		return 100
	if difficulty != Difficulty.HARD:
		var score := 0
		for other: Card in p.hand:
			if other.same_card(card):
				continue
			if other.rank == card.rank:
				score += 2
			if other.suit == card.suit and absi(other.rank - card.rank) <= 2:
				score += 2
			if other.suit == card.suit and absi(other.rank - card.rank) == 1:
				score += 1
		return score
	# Hard: count how many melds this card could complete with two others.
	var melds := 0
	var near := 0
	for i in p.hand.size():
		if p.hand[i].same_card(card):
			continue
		for j in range(i + 1, p.hand.size()):
			if p.hand[j].same_card(card):
				continue
			if Meld.kind([card, p.hand[i], p.hand[j]], game.maal, p.seen) != Meld.Kind.INVALID:
				melds += 1
			elif Meld.is_pure([card, p.hand[i], p.hand[j]]) == false:
				near += 1
	return melds * 10 + near


static func _worst_card(game: Game, p: Player, difficulty: Difficulty) -> Card:
	var candidates: Array[Card] = []
	for card: Card in p.hand:
		# Never throw back the card just drawn from the discard pile.
		if game.drawn != null and game.drawn_from_discard and card.same_card(game.drawn):
			continue
		candidates.append(card)
	if candidates.is_empty():
		return p.hand[0]
	if difficulty == Difficulty.EASY and randf() < 0.5:
		return candidates[randi() % candidates.size()]
	var worst: Card = candidates[0]
	var worst_score := 1 << 30
	for card in candidates:
		var s := _keep_score(game, p, card, difficulty)
		if s < worst_score:
			worst_score = s
			worst = card
	return worst
