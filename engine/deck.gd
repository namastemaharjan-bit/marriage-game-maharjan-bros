class_name Deck
extends RefCounted

## Builds and deals the Marriage pack.

const PLAYER_HAND := 21
const DECKS := 3


## The full shuffled pack. If [param jokers] is greater than 0, that many
## printed jokers are mixed in.
static func build_pack(jokers := 0) -> Array[Card]:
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
static func deal(player_count: int, jokers := 0, rng_seed := -1) -> Dictionary:
	if rng_seed >= 0:
		seed(rng_seed)
	var pack := build_pack(jokers)
	var hands: Array = []
	for p in player_count:
		hands.append(pack.slice(p * PLAYER_HAND, (p + 1) * PLAYER_HAND))
	var discard := pack[player_count * PLAYER_HAND]
	var stock := pack.slice(player_count * PLAYER_HAND + 1)
	return {"hands": hands, "discard": discard, "stock": stock}
