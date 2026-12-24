class_name MeldFinder
extends RefCounted

## Searches a hand for melds: pure melds (for "seeing") and exact covers
## (for declaring).


static func _cards_key(cards: Array) -> String:
	var keys: Array[String] = []
	for c: Card in cards:
		keys.append(c.key())
	keys.sort()
	return ",".join(keys)


## Finds up to [param max_count] disjoint pure melds in [param cards],
## searching for the best combination (not just the first one found).
static func find_pure_melds(cards: Array, max_count: int) -> Array:
	var best: Array = []
	_search_pure(cards, [], best, max_count, [20000])
	return best


static func _search_pure(cards: Array, chosen: Array, best: Array, max_count: int, budget: Array) -> void:
	if chosen.size() > best.size():
		best.clear()
		best.append_array(chosen)
	if best.size() >= max_count or cards.size() < 3 or budget[0] <= 0:
		return
	budget[0] -= 1
	var first: Card = cards[0]
	var rest: Array = cards.slice(1)
	for i in rest.size():
		for j in range(i + 1, rest.size()):
			if Meld.is_pure([first, rest[i], rest[j]]):
				var remaining: Array = []
				for k in rest.size():
					if k != i and k != j:
						remaining.append(rest[k])
				chosen.append([first, rest[i], rest[j]])
				_search_pure(remaining, chosen, best, max_count, budget)
				chosen.pop_back()
				if best.size() >= max_count:
					return
	# The first card may also stay out of every meld.
	_search_pure(rest, chosen, best, max_count, budget)


## True when every card in [param cards] can be grouped into melds.
static func can_partition(cards: Array, maal: Maal) -> bool:
	return _partition(cards, maal, {})


static func _partition(cards: Array, maal: Maal, memo: Dictionary) -> bool:
	if cards.is_empty():
		return true
	var key := _cards_key(cards)
	if memo.has(key):
		return memo[key]
	var first: Card = cards[0]
	var rest: Array = cards.slice(1)
	var result := false
	for i in rest.size():
		for j in range(i + 1, rest.size()):
			var meld := [first, rest[i], rest[j]]
			if Meld.kind(meld, maal, true) == Meld.Kind.INVALID:
				continue
			var remaining: Array = []
			for k in rest.size():
				if k != i and k != j:
					remaining.append(rest[k])
			if _partition(remaining, maal, memo):
				result = true
				break
		if result:
			break
	memo[key] = result
	return result
