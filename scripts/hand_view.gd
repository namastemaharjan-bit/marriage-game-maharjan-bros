class_name HandView
extends Control

## Fanned rows of cards with single selection. Cards can be dragged to
## rearrange the hand, or dragged out of the hand (e.g. onto the discard
## pile). Tapping an already-selected card confirms it.

signal card_clicked(view: CardView)
signal card_confirmed(view: CardView)
## A card was dropped outside the hand; [param at] is its global centre.
signal card_dropped_outside(view: CardView, at: Vector2)
## A card was dropped near the others and should slot into the hand.
signal card_reordered(from_index: int, to_index: int)

const MAX_STEP := 64.0
const MIN_STEP := 38.0
const SELECT_LIFT := 40.0
## Dropping closer than this to another card slots it into the fan.
const SNAP_DISTANCE := 90.0

var views: Array[CardView] = []
var selectable := true
## Whether dropping near other cards reorders the hand instead of placing.
var allow_reorder := true

var _drag_index := -1
## Cards the player placed by hand: card key -> position. Cleared by
## [method clear_free_positions].
var _free_positions := {}


func set_cards(cards: Array, keep_selected: Card = null) -> void:
	var present := {}
	for c: Card in cards:
		present[c.key()] = true
	for k: String in _free_positions.keys():
		if not present.has(k):
			_free_positions.erase(k)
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
	view.z_index = 1000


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
	elif view.card != null:
		if allow_reorder and _nearest_card_distance(view) < SNAP_DISTANCE:
			# Fits in with the other cards: slot into the fan instead of
			# covering them.
			var target := _insertion_index(centre)
			if target != _drag_index:
				card_reordered.emit(_drag_index, target)
		else:
			# Open space: the card settles into the nearest free spot.
			place_free(view, view.position)
	_drag_index = -1
	layout_cards()


func _nearest_card_distance(view: CardView) -> float:
	var best := INF
	for v in views:
		if v == view or v.card == null:
			continue
		best = minf(best, _effective_position(v).distance_to(view.position))
	return best


## Row-major insertion position for a dropped card.
func _insertion_index(centre: Vector2) -> int:
	var key := centre.y * 100000.0 + centre.x
	var target := 0
	for i in views.size():
		if i == _drag_index:
			continue
		var other := views[i].position + CardView.CARD_SIZE / 2.0
		if other.y * 100000.0 + other.x < key:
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


## Nearest position to [param pos] that does not overlap any other card.
func _nearest_free_spot(pos: Vector2, exclude_key: String) -> Vector2:
	var obstacles := _card_rects(exclude_key)
	if not _overlaps(pos, obstacles):
		return pos
	var step := CardView.CARD_SIZE + Vector2(4, 4)
	for ring in range(1, 10):
		var best := Vector2()
		var best_dist := INF
		for dx in range(-ring, ring + 1):
			for dy in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var cand := _clamp_to_table(pos + Vector2(dx * step.x, dy * step.y))
				if _overlaps(cand, obstacles):
					continue
				var d := cand.distance_to(pos)
				if d < best_dist:
					best_dist = d
					best = cand
		if best_dist < INF:
			return best
	return pos


## Drops every manual placement, e.g. after sorting.
func clear_free_positions() -> void:
	_free_positions.clear()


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
			v.z_index = 100 if v.selected else idx
			idx += 1
