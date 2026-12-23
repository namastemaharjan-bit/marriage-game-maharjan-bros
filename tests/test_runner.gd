extends SceneTree

## Headless test runner:
##   ~/bin/godot-bin --headless --path . -s tests/test_runner.gd

var checks := 0
var failures := 0


func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: " + label)


func c(rank: int, suit: int, copy := 0) -> Card:
	return Card.make(rank, suit, copy)


func _initialize() -> void:
	test_deck()
	test_melds()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_deck() -> void:
	var pack := Deck.build_pack()
	check(pack.size() == 156, "pack has 156 cards")
	var pack_j := Deck.build_pack(3)
	check(pack_j.size() == 159, "pack with 3 jokers has 159 cards")
	var counts := {}
	for card: Card in pack:
		var key := "%d/%d" % [card.rank, card.suit]
		counts[key] = counts.get(key, 0) + 1
	var all_three := true
	for key: String in counts:
		if counts[key] != 3:
			all_three = false
	check(all_three and counts.size() == 52, "each of the 52 cards appears exactly 3 times")

	var deal := Deck.deal(4, 0, 42)
	var hands: Array = deal["hands"]
	check(hands.size() == 4, "4 hands dealt")
	var hand_total := 0
	for hand: Array in hands:
		hand_total += hand.size()
	check(hand_total == 84, "4 players x 21 cards")
	check(deal["discard"] is Card, "starter discard exists")
	check(deal["stock"].size() == 156 - 84 - 1, "stock holds the rest")


func test_melds() -> void:
	# Tunnela: three copies of the same card.
	check(Meld.is_tunnela([c(7, 1, 0), c(7, 1, 1), c(7, 1, 2)]), "tunnela of 7H x3")
	check(not Meld.is_tunnela([c(7, 1, 0), c(7, 1, 1), c(7, 2, 0)]), "not tunnela across suits")
	check(not Meld.is_tunnela([c(7, 1, 0), c(7, 1, 0), c(7, 1, 1)]), "not tunnela with duplicate copy")

	# Pure sequences.
	check(Meld.is_pure_sequence([c(5, 0), c(6, 0), c(7, 0)]), "5-6-7 spades")
	check(Meld.is_pure_sequence([c(3, 2), c(1, 2), c(2, 2)]), "A-2-3 diamonds (unsorted)")
	check(Meld.is_pure_sequence([c(12, 3), c(13, 3), c(1, 3)]), "Q-K-A clubs")
	check(not Meld.is_pure_sequence([c(13, 3), c(1, 3), c(2, 3)]), "K-A-2 does not wrap")
	check(not Meld.is_pure_sequence([c(5, 0), c(6, 1), c(7, 0)]), "mixed suits not a sequence")

	# Trials.
	check(Meld.is_trial([c(8, 0), c(8, 1), c(8, 2)]), "trial of three 8s")
	check(not Meld.is_trial([c(8, 0), c(8, 0), c(8, 2)]), "trial needs distinct suits")

	# Dublee.
	check(Meld.is_doublee([c(9, 1, 0), c(9, 1, 1)]), "dublee of 9H x2")
	check(not Meld.is_doublee([c(9, 1, 0), c(9, 1, 0)]), "same physical card is not a dublee")

	# Dirty sequences: 7H is the tiplu rank, so all 7s are wild once seen.
	var wild := [7]
	check(Meld.is_dirty_sequence([c(6, 1), c(8, 1), c(7, 1, 1)], wild), "6H-wild-8H")
	check(not Meld.is_dirty_sequence([c(6, 1), c(9, 1), c(7, 1, 1)], []), "no wilds without maal ranks")
	check(not Meld.is_dirty_sequence([c(5, 0), c(7, 0, 2), c(8, 0)], [7]), "5S-wild-8S is not a run")
	check(Meld.is_dirty_sequence([c(5, 0), c(6, 0), c(7, 0, 2)], [7]), "5S-6S-wild")

	# Wild melds only count after seeing. 7S is wild (rank 7) but not heart,
	# so 6H-8H-7S is not a natural pure sequence.
	check(Meld.kind([c(6, 1), c(8, 1), c(7, 0, 1)], wild, false) == Meld.Kind.INVALID,
		"dirty sequence invalid before seeing")
	check(Meld.kind([c(6, 1), c(8, 1), c(7, 0, 1)], wild, true) == Meld.Kind.DIRTY_SEQUENCE,
		"dirty sequence valid after seeing")
	check(Meld.kind([c(5, 0), c(6, 0), c(7, 0)], wild, false) == Meld.Kind.PURE_SEQUENCE,
		"pure sequence kind")
	check(Meld.kind([c(5, 0), c(6, 0), c(8, 0)], wild, true) == Meld.Kind.INVALID,
		"gap without wild is invalid")

	# Pure check used for "seeing".
	check(Meld.is_pure([c(5, 0), c(6, 0), c(7, 0)]), "pure sequence is pure")
	check(Meld.is_pure([c(7, 1, 0), c(7, 1, 1), c(7, 1, 2)]), "tunnela is pure")
	check(not Meld.is_pure([c(8, 0), c(8, 1), c(8, 2)]), "trial is not pure")
