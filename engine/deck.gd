class_name Deck
extends RefCounted

## Builds and deals the Marriage pack: three 52-card decks plus three
## printed jokers (the "man" cards).

const PLAYER_HAND := 21
const DECKS := 3
const JOKERS := 3


## Total cards in the pack.
static func pack_size(jokers := JOKERS) -> int:
	return DECKS * 52 + jokers


## The full shuffled pack. If [param jokers] is greater than 0, that many
## printed jokers are mixed in.
static func build_pack(jokers := JOKERS) -> Array[Card]:
	var cards: Array[Card] = []
	for copy in DECKS:
		for suit in 4:
			for rank in range(1, 14):
				cards.append(Card.make(rank, suit, copy))
	for i in jokers:
		cards.append(Card.joker(i))
	cards.shuffle()
	return cards


## Deals hands plus a starter discard. Returns a dictionary with
## "hands" (Array of Array[Card]), "discard" (Card) and "stock" (Array[Card]).
static func deal(player_count: int, jokers := JOKERS, rng_seed := -1) -> Dictionary:
	if rng_seed >= 0:
		seed(rng_seed)
	var pack := build_pack(jokers)
	var starter_index := player_count * PLAYER_HAND
	# The starter discard is never a printed joker.
	if pack[starter_index].printed_joker:
		for i in range(pack.size() - 1, -1, -1):
			if not pack[i].printed_joker:
				var tmp := pack[starter_index]
				pack[starter_index] = pack[i]
				pack[i] = tmp
				break
	var hands: Array = []
	for p in player_count:
		hands.append(pack.slice(p * PLAYER_HAND, (p + 1) * PLAYER_HAND))
	var discard := pack[starter_index]
	var stock := pack.slice(starter_index + 1)
	return {"hands": hands, "discard": discard, "stock": stock}
