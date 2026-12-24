class_name Meld
extends RefCounted

## Meld validation for Marriage.
##
## A meld is a tunnela (3 identical cards), a pure sequence, a trial
## (same rank, different suits), a dirty sequence (after seeing, with wild
## cards), or a dublee (pair of identical cards, variant rule).

enum Kind { INVALID = -1, PURE_SEQUENCE = 0, TUNNELA = 1, TRIAL = 2, DIRTY_SEQUENCE = 3, DUBLEE = 4 }


static func _all_real(cards: Array) -> bool:
	for c: Card in cards:
		if c.printed_joker:
			return false
	return true


static func _has_duplicate_cards(cards: Array) -> bool:
	for i in cards.size():
		for j in range(i + 1, cards.size()):
			if cards[i].same_card(cards[j]):
				return true
	return false


## 3 identical cards (same rank and suit, three different deck copies).
static func is_tunnela(cards: Array) -> bool:
	if cards.size() != 3 or not _all_real(cards):
		return false
	var first: Card = cards[0]
	for c: Card in cards:
		if c.rank != first.rank or c.suit != first.suit:
			return false
	return not _has_duplicate_cards(cards)


## 3 consecutive cards of one suit, no wild cards. Ace is low or high.
static func is_pure_sequence(cards: Array) -> bool:
	if cards.size() != 3 or not _all_real(cards):
		return false
	var suit: int = cards[0].suit
	var ranks: Array[int] = []
	for c: Card in cards:
		if c.suit != suit:
			return false
		ranks.append(c.rank)
	ranks.sort()
	if ranks[1] == ranks[0] + 1 and ranks[2] == ranks[1] + 1:
		return true
	return ranks == [1, 12, 13]  # Q K A


## 3 cards of the same rank in three different suits.
static func is_trial(cards: Array) -> bool:
	if cards.size() != 3 or not _all_real(cards):
		return false
	var rank: int = cards[0].rank
	var suits := {}
	for c: Card in cards:
		if c.rank != rank or suits.has(c.suit):
			return false
		suits[c.suit] = true
	return true


## 2 identical cards (same rank and suit, different deck copies).
static func is_doublee(cards: Array) -> bool:
	if cards.size() != 2 or not _all_real(cards):
		return false
	return cards[0].rank == cards[1].rank \
		and cards[0].suit == cards[1].suit \
		and cards[0].copy != cards[1].copy


static func is_wild(card: Card, maal: Maal) -> bool:
	if card.printed_joker:
		return true
	return maal != null and maal.is_wild(card)


## Sequence of 3 with wild cards filling the gaps. Only valid once the player
## has seen the maal.
static func is_dirty_sequence(cards: Array, maal: Maal) -> bool:
	if cards.size() != 3:
		return false
	var real_cards: Array = []
	for c: Card in cards:
		if not is_wild(c, maal):
			real_cards.append(c)
	if real_cards.is_empty():
		return true
	var suit: int = real_cards[0].suit
	for c: Card in real_cards:
		if c.suit != suit:
			return false
	var windows: Array = []
	for p in range(1, 12):
		windows.append([p, p + 1, p + 2])
	windows.append([12, 13, 14])  # Q K A, ace high
	for w: Array in windows:
		var used := {}
		var ok := true
		for c: Card in real_cards:
			var candidates: Array[int] = [c.rank]
			if c.rank == 1:
				candidates.append(14)
			var placed := false
			for v: int in candidates:
				if w.has(v) and not used.has(v):
					used[v] = true
					placed = true
					break
			if not placed:
				ok = false
				break
		if ok:
			return true
	return false


## Any 3-card meld using at least one wild card: the wilds stand in for
## cards of a sequence, a trial (same rank, different suits) or a tunnela.
## Only valid once the player has seen the maal.
static func is_wild_meld(cards: Array, maal: Maal) -> bool:
	if cards.size() != 3:
		return false
	var wilds := 0
	var real: Array = []
	for c: Card in cards:
		if is_wild(c, maal):
			wilds += 1
		else:
			real.append(c)
	if wilds == 0:
		return false
	if real.is_empty():
		return true
	if is_dirty_sequence(cards, maal):
		return true
	# Trial: the real cards share a rank and have distinct suits.
	var rank: int = real[0].rank
	var suits := {}
	var ok := true
	for c: Card in real:
		if c.rank != rank or suits.has(c.suit):
			ok = false
			break
		suits[c.suit] = true
	if ok:
		return true
	# Tunnela: the real cards are copies of one card.
	var first: Card = real[0]
	var copies := {}
	for c: Card in real:
		if c.rank != first.rank or c.suit != first.suit or copies.has(c.copy):
			return false
		copies[c.copy] = true
	return true


## Classifies a meld. [param seen] gates wild-card melds.
static func kind(cards: Array, maal: Maal, seen: bool) -> Kind:
	if cards.size() == 2:
		return Kind.DUBLEE if is_doublee(cards) else Kind.INVALID
	if cards.size() != 3:
		return Kind.INVALID
	if is_tunnela(cards):
		return Kind.TUNNELA
	if is_pure_sequence(cards):
		return Kind.PURE_SEQUENCE
	if is_trial(cards):
		return Kind.TRIAL
	if seen and is_wild_meld(cards, maal):
		return Kind.DIRTY_SEQUENCE
	return Kind.INVALID


## Pure melds are the ones that count toward "seeing" the maal.
static func is_pure(cards: Array) -> bool:
	return is_pure_sequence(cards) or is_tunnela(cards)
