class_name Maal
extends RefCounted

## The tiplu card and everything derived from it: which cards are wild and
## what they are worth.

const POINTS_TIPLU := [3, 8, 12]
const POINTS_POPLU := [2, 5, 10]
const POINTS_JHIPLU := [2, 5, 10]
const POINTS_ALTER := [5, 15, 25]

var tiplu: Card


func _init(p_tiplu: Card) -> void:
	tiplu = p_tiplu


func rank() -> int:
	return tiplu.rank


func poplu_rank() -> int:
	return 1 if tiplu.rank == 13 else tiplu.rank + 1


func jhiplu_rank() -> int:
	return 13 if tiplu.rank == 1 else tiplu.rank - 1


func alter_suit() -> int:
	match tiplu.suit:
		Card.Suit.SPADES:
			return Card.Suit.CLUBS
		Card.Suit.CLUBS:
			return Card.Suit.SPADES
		Card.Suit.HEARTS:
			return Card.Suit.DIAMONDS
		_:
			return Card.Suit.HEARTS


## Cards that can stand in for any card once the maal is known.
func is_wild(card: Card) -> bool:
	if card.printed_joker:
		return true
	if card.rank == tiplu.rank:
		return true
	if card.suit == tiplu.suit and (card.rank == poplu_rank() or card.rank == jhiplu_rank()):
		return true
	return false


## Points for one copy of [param card] when the player holds
## [param copies] copies of it (1..3).
func points_for(card: Card, copies: int) -> int:
	if card.printed_joker:
		return 0
	var table: Array = []
	if card.rank == tiplu.rank and card.suit == tiplu.suit:
		table = POINTS_TIPLU
	elif card.rank == tiplu.rank and card.suit == alter_suit():
		table = POINTS_ALTER
	elif card.rank == tiplu.rank:
		return 0
	elif card.suit == tiplu.suit and card.rank == poplu_rank():
		table = POINTS_POPLU
	elif card.suit == tiplu.suit and card.rank == jhiplu_rank():
		table = POINTS_JHIPLU
	else:
		return 0
	return table[clampi(copies - 1, 0, table.size() - 1)]


## Marriage bonus: jhiplu + tiplu + poplu held together in the tiplu suit.
func marriage_points(marriages: int) -> int:
	if marriages <= 0:
		return 0
	return 30 if marriages >= 2 else 10


## "7♠ 7♥ 7♦ 7♣ 6♥ 8♥" - every card that is wild once this maal is known.
func wild_cards_list() -> String:
	var names: Array[String] = []
	for suit in 4:
		names.append("%s%s" % [Card.RANK_NAMES[tiplu.rank - 1], Card.SUIT_SYMBOLS[suit]])
	names.append("%s%s" % [Card.RANK_NAMES[jhiplu_rank() - 1], Card.SUIT_SYMBOLS[tiplu.suit]])
	names.append("%s%s" % [Card.RANK_NAMES[poplu_rank() - 1], Card.SUIT_SYMBOLS[tiplu.suit]])
	return " ".join(names)
