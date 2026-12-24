class_name Player
extends RefCounted

## One seat at the Marriage table.

var name := "Player"
var is_bot := false
var hand: Array[Card] = []
## Melds laid face up on the table (start shows + pure melds laid to see).
var melds: Array = []
## Same-rank triples dealt at the start that the player may still show.
var pending_shows: Array = []
## Extra points earned by showing groups at the start.
var bonus_points := 0
## The card this player threw most recently (shown beside their seat).
var last_thrown: Card = null
## Cards thrown in the current round, shown beside the seat.
var thrown: Array[Card] = []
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
