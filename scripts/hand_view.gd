class_name HandView
extends Control

## Fanned rows of cards with single selection. Tapping an already-selected
## card confirms it (emits [signal card_confirmed]) instead of deselecting.

signal card_clicked(view: CardView)
signal card_confirmed(view: CardView)

const MAX_STEP := 64.0
const MIN_STEP := 38.0
const SELECT_LIFT := 30.0

var views: Array[CardView] = []
var selectable := true


func set_cards(cards: Array, keep_selected: Card = null) -> void:
	for v in views:
		remove_child(v)
		v.queue_free()
	views.clear()
	for c: Card in cards:
		var v := CardView.new(c)
		add_child(v)
		if selectable:
			v.card_pressed.connect(_on_card_pressed)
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
			v.position = Vector2(
				start_x + i * step,
				top_y + r * step_y - (SELECT_LIFT if v.selected else 0.0))
			v.z_index = 100 if v.selected else idx
			idx += 1
