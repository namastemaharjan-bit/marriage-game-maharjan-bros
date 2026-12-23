class_name BotAI
extends RefCounted

## Simple heuristic opponent. Plays a whole turn: draw, maybe see, maybe
## declare, discard.

const SET_ORDER := [Card.Suit.SPADES, Card.Suit.HEARTS, Card.Suit.DIAMONDS, Card.Suit.CLUBS]


## Plays the current player's turn. Returns true if the bot went out.
static func take_turn(game: Game) -> bool:
	var p := game.current()

	# Draw: take the discard only when allowed (after seeing, or when it
	# completes a pure meld), otherwise from the stock.
	if not game.discard.is_empty() and game.can_take_discard():
		if p.seen or _discard_helps(game, p):
			game.draw_discard()
		else:
			game.draw_stock()
	else:
		game.draw_stock()

	# See the maal as soon as three pure melds are available.
	if game.can_see(p):
		var pure := MeldFinder.find_pure_melds(p.hand, Game.PURE_MELDS_TO_SEE)
		if pure.size() >= Game.PURE_MELDS_TO_SEE:
			game.see_maal(pure)

	# Go out if possible.
	if game.can_declare(p):
		for i in p.hand.size():
			var rest: Array = p.hand.duplicate()
			rest.remove_at(i)
			if MeldFinder.can_partition(rest, game.maal):
				return game.declare(i)

	# Discard the least useful card.
	var worst := _worst_card(game, p)
	game.discard_card(worst)
	return false


static func _discard_helps(game: Game, p: Player) -> bool:
	var top: Card = game.discard.back()
	for i in p.hand.size():
		for j in range(i + 1, p.hand.size()):
			if Meld.is_pure([top, p.hand[i], p.hand[j]]):
				return true
	return false


## Usefulness: how many cards in hand it can form a meld with (after seeing,
## wild cards count as useful).
static func _usefulness(game: Game, p: Player, card: Card) -> int:
	if p.seen and game.maal != null and game.maal.is_wild(card):
		return 100
	var score := 0
	for other: Card in p.hand:
		if other.same_card(card):
			continue
		if other.rank == card.rank:
			score += 2
		if other.suit == card.suit and absi(other.rank - card.rank) <= 2:
			score += 2
		if other.suit == card.suit and (other.rank == card.rank + 1 or other.rank == card.rank - 1):
			score += 1
	return score


static func _worst_card(game: Game, p: Player) -> Card:
	var worst: Card = p.hand[0]
	var worst_score := 1 << 30
	for card: Card in p.hand:
		# Never throw back the card just drawn from the discard pile.
		if game.drawn != null and game.drawn_from_discard and card.same_card(game.drawn):
			continue
		var s := _usefulness(game, p, card)
		if s < worst_score:
			worst_score = s
			worst = card
	return worst
