class_name HandView
extends Control

## Fanned rows of cards with single selection. Cards can be dragged to
## rearrange the hand, or dragged out of the hand (e.g. onto the discard
## pile). Tapping an already-selected card confirms it.

signal card_clicked(view: CardView)
signal card_confirmed(view: CardView)
## A card was dropped outside the hand; [param at] is its global centre.
signal card_dropped_outside(view: CardView, at: Vector2)
## A card was dropped between the others and should slot into the hand.
signal card_reordered(from_index: int, to_index: int)

const MAX_STEP := 64.0
const MIN_STEP := 38.0
const SELECT_LIFT := 40.0

var views: Array[CardView] = []
var selectable := true

var _drag_index := -1
## Cards the player placed by hand: card key -> position. Cleared by
## [method clear_free_positions].
var _free_positions := {}
## Stacking order of manual placements: card key -> z rank.
var _free_z := {}
var _z_counter := 0


func set_cards(cards: Array, keep_selected: Card = null) -> void:
	var present := {}
	for c: Card in cards:
		present[c.key()] = true
	for k: String in _free_positions.keys():
		if not present.has(k):
			_free_positions.erase(k)
			_free_z.erase(k)
	for v in views:
		remove_child(v)
		v.queue_free()
	views.clear()
	for c: Card in cards:
		var v := CardView.new(c)
		add_child(v)
		if selectable:
			v.card_pressed.connect(_on_card_pressed)
			v.drag_started.connect(_on_drag_started)
			v.drag_moved.connect(_on_drag_moved)
			v.drag_ended.connect(_on_drag_ended)
		if keep_selected != null and c.same_card(keep_selected):
			v.set_selected(true)
		views.append(v)
	layout_cards()


func selected_card() -> Card:
	for v in views:
		if v.selected and v.card != null:
			return v.card
	return null


func clear_selection() -> void:
	for v in views:
		v.set_selected(false)
	layout_cards()


func _on_card_pressed(view: CardView) -> void:
	if view.selected:
		view.set_selected(false)
		layout_cards()
		card_confirmed.emit(view)
		return
	for v in views:
		v.set_selected(false)
	view.set_selected(true)
	layout_cards()
	card_clicked.emit(view)


func _on_drag_started(view: CardView) -> void:
	_drag_index = views.find(view)
	view.z_index = 4000


func _on_drag_moved(view: CardView, relative: Vector2) -> void:
	view.position += relative


func _on_drag_ended(view: CardView) -> void:
	var centre := view.position + CardView.CARD_SIZE / 2.0
	# Before the first layout the control has no size; treat that as inside.
	var inside := true
	if size.x > 0.0 and size.y > 0.0:
		inside = Rect2(Vector2.ZERO, size).has_point(centre)
	if not inside:
		card_dropped_outside.emit(view, view.global_position + CardView.CARD_SIZE / 2.0)
	elif view.card != null and _drag_index >= 0:
		# Inside the hand the card always aligns into the row: it takes the
		# slot at the drop position and the others shift over.
		_free_positions.erase(view.card.key())
		_free_z.erase(view.card.key())
		var target := _insertion_index(centre)
		if target != _drag_index:
			card_reordered.emit(_drag_index, target)
	_drag_index = -1
	layout_cards()


## Row-major insertion position for a dropped card. Rows are matched by
## proximity so a lifted (selected) card still lands between its neighbours.
func _insertion_index(centre: Vector2) -> int:
	var row_ys: Array = []
	for i in views.size():
		if i == _drag_index:
			continue
		var y := int(round(views[i].position.y / 10.0)) * 10
		if not row_ys.has(y):
			row_ys.append(y)
	row_ys.sort()
	var my_row := 0
	var best := INF
	for r in row_ys.size():
		var d := absf(float(row_ys[r]) + CardView.CARD_SIZE.y / 2.0 - centre.y)
		if d < best:
			best = d
			my_row = r
	var target := 0
	for i in views.size():
		if i == _drag_index:
			continue
		var v := views[i]
		var v_row: int = row_ys.find(int(round(v.position.y / 10.0)) * 10)
		var is_before := v_row < my_row \
			or (v_row == my_row and v.position.x + CardView.CARD_SIZE.x / 2.0 < centre.x)
		if is_before:
			target += 1
	return target


func _effective_position(v: CardView) -> Vector2:
	if v.card != null and _free_positions.has(v.card.key()):
		return _free_positions[v.card.key()]
	return v.position


## Places a card freely (e.g. when it was dropped above the hand, in the
## middle of the table). If the spot is taken, the card settles into the
## nearest position that does not cover another card.
func place_free(view: CardView, local_pos: Vector2) -> void:
	if view.card == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var p := _clamp_to_table(local_pos)
	p = _nearest_free_spot(p, view.card.key())
	_free_positions[view.card.key()] = p
	layout_cards()


func _clamp_to_table(local_pos: Vector2) -> Vector2:
	var viewport := get_viewport_rect().size
	var min_x := 8.0 - global_position.x
	var max_x := viewport.x - global_position.x - CardView.CARD_SIZE.x - 8.0
	var min_y := 8.0 - global_position.y
	var max_y := size.y - CardView.CARD_SIZE.y
	return Vector2(
		clampf(local_pos.x, minf(min_x, 0.0), maxf(max_x, 0.0)),
		clampf(local_pos.y, minf(min_y, 0.0), maxf(max_y, 0.0)))


func _card_rects(exclude_key: String) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for v in views:
		if v.card == null or v.card.key() == exclude_key:
			continue
		rects.append(Rect2(_effective_position(v), CardView.CARD_SIZE))
	return rects


func _overlaps(pos: Vector2, rects: Array[Rect2]) -> bool:
	var rect := Rect2(pos, CardView.CARD_SIZE)
	for other: Rect2 in rects:
		if rect.intersects(other):
			return true
	return false


## Nearest position to [param pos] that does not overlap any other card,
## preferring spots aligned with a card already on the table.
func _nearest_free_spot(pos: Vector2, exclude_key: String) -> Vector2:
	var obstacles := _card_rects(exclude_key)
	if not _overlaps(pos, obstacles):
		return pos
	var candidates: Array[Vector2] = []
	var step := CardView.CARD_SIZE + Vector2(4, 4)
	for ring in range(1, 8):
		for dx in range(-ring, ring + 1):
			for dy in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				candidates.append(_clamp_to_table(pos + Vector2(dx * step.x, dy * step.y)))
	# Edge-aligned spots: exactly beside / above / below an existing card.
	for other: Rect2 in obstacles:
		candidates.append(_clamp_to_table(Vector2(other.end.x + 4, pos.y)))
		candidates.append(_clamp_to_table(Vector2(other.position.x - CardView.CARD_SIZE.x - 4, pos.y)))
		candidates.append(_clamp_to_table(Vector2(pos.x, other.end.y + 4)))
		candidates.append(_clamp_to_table(Vector2(pos.x, other.position.y - CardView.CARD_SIZE.y - 4)))
	var best := pos
	var best_dist := INF
	for cand: Vector2 in candidates:
		if _overlaps(cand, obstacles):
			continue
		var d := cand.distance_to(pos)
		if d < best_dist:
			best_dist = d
			best = cand
	return best


## Drops every manual placement, e.g. after sorting.
func clear_free_positions() -> void:
	_free_positions.clear()
	_free_z.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		layout_cards()


func layout_cards() -> void:
	var n := views.size()
	if n == 0:
		return
	var card_w := CardView.CARD_SIZE.x
	var card_h := CardView.CARD_SIZE.y
	var available := maxf(size.x - card_w - 20.0, 1.0)

	var rows := 1
	if n > 1 and available / (n - 1) < MIN_STEP:
		rows = 2
	var step_y := 0.0
	if rows == 2:
		step_y = clampf(size.y - card_h, 60.0, 120.0)

	var row_counts: Array[int] = []
	if rows == 1:
		row_counts = [n]
	else:
		var first := ceili(n / 2.0)
		row_counts = [first, n - first]

	var top_y := size.y - card_h - step_y * (rows - 1)
	var idx := 0
	for r in rows:
		var count: int = row_counts[r]
		var step := MAX_STEP
		if count > 1:
			step = minf(MAX_STEP, available / (count - 1))
		var total := card_w + step * (count - 1)
		var start_x := (size.x - total) / 2.0
		for i in count:
			var v := views[idx]
			var pos := Vector2(
				start_x + i * step,
				top_y + r * step_y - (SELECT_LIFT if v.selected else 0.0))
			if _free_positions.has(v.card.key()):
				pos = _free_positions[v.card.key()]
			v.position = pos
			idx += 1
	_order_by_position()


## Cards further right (and lower rows) are drawn on top, so a hand
## arranged by the player reads left to right. Cards the player placed by
## hand sit above the fan, newest on top.
func _order_by_position() -> void:
	var order: Array = []
	for v in views:
		if v.selected:
			v.z_index = 4000
			continue
		order.append([v.position.y * 10000.0 + v.position.x, v])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for rank in order.size():
		var v: CardView = order[rank][1]
		v.z_index = rank
	for v in views:
		if v.card != null and _free_z.has(v.card.key()):
			v.z_index = 1000 + mini(3000, int(_free_z[v.card.key()]))
