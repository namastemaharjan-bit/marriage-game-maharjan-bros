class_name Game
extends RefCounted

## Authoritative state machine for one hand of Marriage. The UI and the
## online server both drive this same class.

enum Phase { DRAW, ACT, OVER }

const MELD_SIZE := 3
const MELDS_TO_FINISH := 7
const PURE_MELDS_TO_SEE := 3

const GOING_OUT_BONUS := 15
const UNSEEN_PENALTY := 10
## Points for showing a same-rank triple at the start.
const START_SHOW_POINTS := 5
## The coin economy: one maal point is worth this many coins to the winner,
## on top of a base reward for winning.
const COINS_PER_MAAL := 2
const WIN_BASE_COINS := 10
const LOSS_BASE_COINS := 10
## The start-of-hand "show a same-rank triple" option. Turned off for now.
const START_SHOWS_ENABLED := false

var players: Array[Player] = []
var stock: Array[Card] = []
var discard: Array[Card] = []
var tiplu: Card = null
var maal: Maal = null
var turn := 0
var phase := Phase.DRAW
var drawn: Card = null
var drawn_from_discard := false
var winner := -1
var hand_scores: Array[int] = []
var log_lines: Array[String] = []
## Discards made in the current round (one turn each).
var round_turns := 0


func _init(player_count := 4, seed_value := -1) -> void:
	if seed_value >= 0:
		seed(seed_value)
	var deal := Deck.deal(player_count)
	for i in player_count:
		var p := Player.new("Player %d" % (i + 1))
		p.hand.assign(deal["hands"][i])
		p.sort_hand()
		p.pending_shows = find_start_shows(p.hand)
		players.append(p)
	discard.append(deal["discard"])
	stock.assign(deal["stock"])


func current() -> Player:
	return players[turn]


func is_over() -> bool:
	return phase == Phase.OVER


func _log(line: String) -> void:
	log_lines.append(line)


func _index_of(hand: Array[Card], card: Card) -> int:
	for i in hand.size():
		if hand[i].same_card(card):
			return i
	return -1


## Before seeing, the discard may only be taken when it immediately completes
## a pure meld with two cards in hand.
func can_take_discard() -> bool:
	if discard.is_empty() or phase != Phase.DRAW:
		return false
	var p := current()
	if p.seen:
		return true
	var top: Card = discard.back()
	for i in p.hand.size():
		for j in range(i + 1, p.hand.size()):
			if Meld.is_pure([top, p.hand[i], p.hand[j]]):
				return true
	return false


func draw_stock() -> bool:
	if phase != Phase.DRAW:
		return false
	if stock.is_empty():
		_reshuffle_discard()
		if stock.is_empty():
			return false
	drawn = stock.pop_back()
	drawn_from_discard = false
	current().hand.append(drawn)
	phase = Phase.ACT
	return true


func draw_discard() -> bool:
	if not can_take_discard():
		return false
	drawn = discard.pop_back()
	drawn_from_discard = true
	current().hand.append(drawn)
	phase = Phase.ACT
	return true


func _reshuffle_discard() -> void:
	if discard.size() <= 1:
		return
	var top: Card = discard.pop_back()
	var rest: Array[Card] = []
	rest.assign(discard)
	discard.clear()
	discard.append(top)
	rest.shuffle()
	stock.append_array(rest)
	_log("Stock ran dry: the discard pile was reshuffled into the stock.")


## Discards [param card]. The card just drawn cannot be thrown back.
func discard_card(card: Card) -> bool:
	if phase != Phase.ACT:
		return false
	if drawn != null and card.same_card(drawn) and drawn_from_discard:
		return false
	var p := current()
	var idx := _index_of(p.hand, card)
	if idx == -1:
		return false
	p.hand.remove_at(idx)
	discard.append(card)
	p.last_thrown = card
	# Keep each player's throws for one round; a new round clears them.
	if round_turns >= players.size():
		for pl: Player in players:
			pl.thrown.clear()
		round_turns = 0
	p.thrown.append(card)
	round_turns += 1
	drawn = null
	_advance_turn()
	return true


func _advance_turn() -> void:
	drawn = null
	phase = Phase.DRAW
	turn = (turn + 1) % players.size()


## Same-rank triples (three identical cards, or three suits of one rank) that
## a player may show at the start of a hand for points.
static func find_start_shows(hand: Array[Card]) -> Array:
	var groups: Array = []
	var by_rank := {}
	for c: Card in hand:
		if not by_rank.has(c.rank):
			by_rank[c.rank] = []
		by_rank[c.rank].append(c)
	for rank: int in by_rank:
		var pool: Array = (by_rank[rank] as Array).duplicate()
		while pool.size() >= 3:
			var group: Array = []
			var first: Card = pool[0]
			var same: Array = []
			for c: Card in pool:
				if c.suit == first.suit:
					same.append(c)
			if same.size() >= 3:
				group = [same[0], same[1], same[2]]
			else:
				var suits := {}
				for c: Card in pool:
					if not suits.has(c.suit):
						suits[c.suit] = true
						group.append(c)
					if group.size() == 3:
						break
			if group.size() < 3:
				break
			groups.append(group)
			for c: Card in group:
				pool.erase(c)
	return groups


func _same_meld(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for card: Card in a:
		var found := false
		for other: Card in b:
			if card.same_card(other):
				found = true
				break
		if not found:
			return false
	return true


## Shows one of the start groups: the cards go to the table and the player
## earns [constant START_SHOW_POINTS].
func expose_show(player_index: int, meld: Array) -> bool:
	var p := players[player_index]
	var pending_index := -1
	for i in p.pending_shows.size():
		if _same_meld(p.pending_shows[i], meld):
			pending_index = i
			break
	if pending_index == -1:
		return false
	for card: Card in meld:
		if _index_of(p.hand, card) == -1:
			return false
	p.pending_shows.remove_at(pending_index)
	for card: Card in meld:
		p.hand.remove_at(_index_of(p.hand, card))
	var shown: Array[Card] = []
	shown.assign(meld)
	p.melds.append(shown)
	p.bonus_points += START_SHOW_POINTS
	_log("%s showed a start group for %d points." % [p.name, START_SHOW_POINTS])
	return true


## Keeps everything hidden.
func keep_shows(player_index: int) -> void:
	players[player_index].pending_shows.clear()


## Lays pure melds from the hand on the table (before or after seeing).
func show_pure_melds(melds: Array) -> bool:
	if phase != Phase.DRAW and phase != Phase.ACT:
		return false
	var p := current()
	var to_remove: Array[Card] = []
	for m: Array in melds:
		if m.size() != 3 or not Meld.is_pure(m):
			return false
		for card: Card in m:
			if _index_of(p.hand, card) == -1:
				return false
			for already: Card in to_remove:
				if already.same_card(card):
					return false
			to_remove.append(card)
	for card: Card in to_remove:
		var idx := _index_of(p.hand, card)
		if idx == -1:
			return false
		p.hand.remove_at(idx)
	for m: Array in melds:
		var meld: Array[Card] = []
		meld.assign(m)
		p.melds.append(meld)
	return true


## How many more pure melds a player needs to see the maal.
func pure_melds_needed(p: Player) -> int:
	return maxi(0, PURE_MELDS_TO_SEE - _pure_laid(p))


func _pure_laid(p: Player) -> int:
	var count := 0
	for m: Array in p.melds:
		if Meld.is_pure(m):
			count += 1
	return count


func can_see(p: Player) -> bool:
	if p.seen or (phase != Phase.DRAW and phase != Phase.ACT) or p != current():
		return false
	var needed := pure_melds_needed(p)
	if needed == 0:
		return true
	return MeldFinder.find_pure_melds(p.hand, needed).size() >= needed


## Lays [param melds] (pure, disjoint, from hand) down and looks at the tiplu.
## Works before or after drawing on your turn.
func see_maal(melds: Array) -> bool:
	if phase != Phase.DRAW and phase != Phase.ACT:
		return false
	var p := current()
	if p.seen:
		return false
	if melds.size() < pure_melds_needed(p):
		return false
	var indices: Array[int] = []
	for m: Array in melds:
		if m.size() != MELD_SIZE or not Meld.is_pure(m):
			return false
		for card: Card in m:
			var idx := _index_of(p.hand, card)
			if idx == -1 or indices.has(idx):
				return false
			indices.append(idx)
	for i in melds.size():
		var m: Array[Card] = []
		m.assign(melds[i])
		p.melds.append(m)
	var p_hand := p.hand
	var to_remove: Array[Card] = []
	for i in indices:
		to_remove.append(p_hand[i])
	for card in to_remove:
		p.hand.erase(card)
	p.seen = true
	if tiplu == null:
		# The maal card is drawn from the stock, but never a printed joker.
		var candidates: Array[int] = []
		for i in stock.size():
			if not stock[i].printed_joker:
				candidates.append(i)
		if not candidates.is_empty():
			var idx: int = candidates[randi() % candidates.size()]
			tiplu = stock[idx]
			stock.remove_at(idx)
			maal = Maal.new(tiplu)
	_log("%s saw the maal." % p.name)
	return true


func can_declare(p: Player) -> bool:
	if not p.seen or phase != Phase.ACT or p != current():
		return false
	var needed := MELDS_TO_FINISH - p.melds.size()
	if needed <= 0 or p.hand.size() != needed * MELD_SIZE + 1:
		return false
	for i in p.hand.size():
		var rest: Array = p.hand.duplicate()
		rest.remove_at(i)
		if MeldFinder.can_partition(rest, maal):
			return true
	return false


## Goes out by discarding the card at [param discard_index].
func declare(discard_index: int) -> bool:
	if not can_declare(current()):
		return false
	var p := current()
	if discard_index < 0 or discard_index >= p.hand.size():
		return false
	var rest: Array = p.hand.duplicate()
	rest.remove_at(discard_index)
	if not MeldFinder.can_partition(rest, maal):
		return false
	p.finished = true
	p.melds.append(rest)
	discard.append(p.hand[discard_index])
	p.hand.clear()
	winner = turn
	phase = Phase.OVER
	_log("%s went out!" % p.name)
	_score_hand()
	return true


func maal_points(p: Player) -> int:
	return int(maal_breakdown(p)["total"])


## Detailed maal points for a player: the card types they hold with their
## copy counts and points, plus the marriage bonus.
func maal_breakdown(p: Player) -> Dictionary:
	var held: Array[Card] = []
	held.append_array(p.hand)
	for m: Array in p.melds:
		for card: Card in m:
			held.append(card)
	var copies := {}
	for card: Card in held:
		var key := "%d/%d" % [card.rank, card.suit]
		if card.printed_joker:
			key = "J%d" % card.copy
		copies[key] = copies.get(key, 0) + 1
	var entries: Array = []
	var total := 0
	var scored := {}
	for card: Card in held:
		var key := "%d/%d" % [card.rank, card.suit]
		if card.printed_joker:
			key = "J%d" % card.copy
		if scored.has(key):
			continue
		scored[key] = true
		var pts := maal.points_for(card, copies[key]) if maal != null else 0
		if pts > 0:
			entries.append({"card": card, "copies": copies[key], "points": pts})
			total += pts
	var marriages := 0
	var marriage_points := 0
	if maal != null:
		marriages = 3
		for k: String in [
			"%d/%d" % [maal.jhiplu_rank(), maal.tiplu.suit],
			"%d/%d" % [maal.rank(), maal.tiplu.suit],
			"%d/%d" % [maal.poplu_rank(), maal.tiplu.suit],
		]:
			marriages = mini(marriages, copies.get(k, 0))
		marriage_points = maal.marriage_points(marriages)
	return {"entries": entries, "marriage": marriage_points, "total": total + marriage_points}


func _score_hand() -> void:
	hand_scores.clear()
	for i in players.size():
		var p := players[i]
		var pts := maal_points(p) + p.bonus_points
		if i == winner:
			pts += GOING_OUT_BONUS
		hand_scores.append(pts)
	for i in players.size():
		if i != winner and not players[i].seen:
			hand_scores[i] -= UNSEEN_PENALTY
			hand_scores[winner] += UNSEEN_PENALTY
	for i in players.size():
		players[i].score += hand_scores[i]


## Coins earned for winning a hand with [param maal_total] maal points, at
## the selected exchange rate (0 = practice, no coins).
static func win_coins(maal_total: int, coins_per_maal := COINS_PER_MAAL) -> int:
	if coins_per_maal <= 0:
		return 0
	return WIN_BASE_COINS + maxi(0, maal_total) * coins_per_maal


## Coins paid for losing a hand: the same rule, from your own maal.
static func loss_coins(maal_total: int, coins_per_maal := COINS_PER_MAAL) -> int:
	if coins_per_maal <= 0:
		return 0
	return LOSS_BASE_COINS + maxi(0, maal_total) * coins_per_maal
