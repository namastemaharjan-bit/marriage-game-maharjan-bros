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


func _init(player_count := 4, seed_value := -1) -> void:
	if seed_value >= 0:
		seed(seed_value)
	var deal := Deck.deal(player_count)
	for i in player_count:
		var p := Player.new("Player %d" % (i + 1))
		p.hand.assign(deal["hands"][i])
		p.sort_hand()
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
	drawn = null
	_advance_turn()
	return true


func _advance_turn() -> void:
	drawn = null
	phase = Phase.DRAW
	turn = (turn + 1) % players.size()


func can_see(p: Player) -> bool:
	if p.seen or phase != Phase.ACT or p != current():
		return false
	return MeldFinder.find_pure_melds(p.hand, PURE_MELDS_TO_SEE).size() >= PURE_MELDS_TO_SEE


## Lays [param melds] (pure, disjoint, from hand) down and looks at the tiplu.
func see_maal(melds: Array) -> bool:
	if phase != Phase.ACT:
		return false
	var p := current()
	if p.seen:
		return false
	if melds.size() < PURE_MELDS_TO_SEE:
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
	if maal == null:
		return 0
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
	var total := 0
	for card: Card in held:
		var key := "%d/%d" % [card.rank, card.suit]
		if card.printed_joker:
			key = "J%d" % card.copy
		if copies.has(key):
			total += maal.points_for(card, copies[key])
			copies.erase(key)  # score each card type once, with its copy count
	# Marriage bonus: count complete jhiplu + tiplu + poplu triples.
	var marriage_cards := [
		"%d/%d" % [maal.jhiplu_rank(), maal.tiplu.suit],
		"%d/%d" % [maal.rank(), maal.tiplu.suit],
		"%d/%d" % [maal.poplu_rank(), maal.tiplu.suit],
	]
	var marriages := 3
	for k: String in marriage_cards:
		marriages = mini(marriages, copies.get(k, 0))
	total += maal.marriage_points(marriages)
	return total


func _score_hand() -> void:
	hand_scores.clear()
	for i in players.size():
		var p := players[i]
		var pts := maal_points(p)
		if i == winner:
			pts += GOING_OUT_BONUS
		hand_scores.append(pts)
	for i in players.size():
		if i != winner and not players[i].seen:
			hand_scores[i] -= UNSEEN_PENALTY
			hand_scores[winner] += UNSEEN_PENALTY
	for i in players.size():
		players[i].score += hand_scores[i]
