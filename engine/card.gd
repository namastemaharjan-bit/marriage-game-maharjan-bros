class_name Card
extends RefCounted

## One playing card from the three-deck Marriage pack.

enum Suit { SPADES, HEARTS, DIAMONDS, CLUBS }

const RANK_NAMES := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUIT_SYMBOLS := ["♠", "♥", "♦", "♣"]
## Traditional Nepali card names: एक्का, दुक्का, तिक्का, ...
const NEPALI_NAMES := ["एक्का", "दुक्का", "तिक्का", "चौका", "पन्जा", "छक्का", "सत्ता",
	"अट्ठा", "नहला", "दहला", "गुलाम", "रानी", "राजा"]

## 1 = Ace ... 13 = King. 0 for a printed joker.
var rank := 0
var suit := Suit.SPADES
## Which of the three deck copies this card is (0..2).
var copy := 0
## Printed jokers are wild from the start.
var printed_joker := false


static func make(p_rank: int, p_suit: int, p_copy: int) -> Card:
	var c := Card.new()
	c.rank = p_rank
	c.suit = p_suit
	c.copy = p_copy
	return c


static func joker(p_copy: int) -> Card:
	var c := Card.new()
	c.printed_joker = true
	c.copy = p_copy
	return c


func rank_name() -> String:
	if printed_joker:
		return "JOKER"
	return RANK_NAMES[rank - 1]


func suit_symbol() -> String:
	if printed_joker:
		return "★"
	return SUIT_SYMBOLS[suit]


## Traditional Nepali name of the card, e.g. सत्ता for 7.
func nepali_name() -> String:
	if printed_joker:
		return "जोकर"
	return NEPALI_NAMES[rank - 1]


func _to_string() -> String:
	if printed_joker:
		return "JOKER#%d" % copy
	return "%s%s#%d" % [rank_name(), suit_symbol(), copy]


## Stable unique key for dictionaries and memoisation.
func key() -> String:
	if printed_joker:
		return "J%d" % copy
	return "%d/%d/%d" % [rank, suit, copy]


## Network/JSON representation.
func to_dict() -> Dictionary:
	if printed_joker:
		return {"j": true, "c": copy}
	return {"r": rank, "s": suit, "c": copy}


static func from_dict(d: Dictionary) -> Card:
	if d.get("j", false):
		return Card.joker(int(d.get("c", 0)))
	return Card.make(int(d["r"]), int(d["s"]), int(d.get("c", 0)))


## True when two cards are the very same physical card.
func same_card(other: Card) -> bool:
	if printed_joker or other.printed_joker:
		return printed_joker == other.printed_joker and copy == other.copy
	return rank == other.rank and suit == other.suit and copy == other.copy
