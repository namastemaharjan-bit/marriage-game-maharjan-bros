class_name HandView
extends Control

## Fanned row of cards with single selection.

signal card_clicked(view: CardView)

const MAX_STEP := 46.0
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
	var was := view.selected
	for v in views:
		v.set_selected(false)
	view.set_selected(not was)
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
	var step := MAX_STEP
	if n > 1:
		step = minf(MAX_STEP, (size.x - card_w - 20.0) / (n - 1))
	var total := card_w + step * (n - 1)
	var start_x := (size.x - total) / 2.0
	var base_y := size.y - CardView.CARD_SIZE.y
	for i in n:
		var v := views[i]
		v.position = Vector2(start_x + i * step, base_y - (SELECT_LIFT if v.selected else 0.0))
		v.z_index = 100 if v.selected else i
