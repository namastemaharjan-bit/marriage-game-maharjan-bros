class_name Player
extends RefCounted

## One seat at the Marriage table.

var name := "Player"
var is_bot := false
var hand: Array[Card] = []
## Melds laid face up on the table (pure melds laid to see the maal).
var melds: Array = []
var seen := false
var finished := false
var score := 0


func _init(p_name := "Player", p_bot := false) -> void:
	name = p_name
	is_bot = p_bot


func sort_hand() -> void:
	hand.sort_custom(func(a: Card, b: Card) -> bool:
		if a.suit != b.suit:
			return a.suit < b.suit
		if a.rank != b.rank:
			return a.rank < b.rank
		return a.copy < b.copy)
