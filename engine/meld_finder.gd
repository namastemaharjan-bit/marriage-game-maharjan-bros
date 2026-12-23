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


## Finds up to [param max_count] disjoint pure melds in [param cards].
static func find_pure_melds(cards: Array, max_count: int) -> Array:
	var found: Array = []
	var remaining: Array = cards.duplicate()
	var changed := true
	while found.size() < max_count and changed:
		changed = false
		for i in remaining.size():
			for j in range(i + 1, remaining.size()):
				for k in range(j + 1, remaining.size()):
					var m := [remaining[i], remaining[j], remaining[k]]
					if Meld.is_pure(m):
						found.append(m)
						remaining.remove_at(k)
						remaining.remove_at(j)
						remaining.remove_at(i)
						changed = true
						break
				if changed:
					break
			if changed:
				break
	return found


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
