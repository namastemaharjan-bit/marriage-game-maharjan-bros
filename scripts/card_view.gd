class_name CardView
extends TextureRect

## A single playing card, drawn from the generated card textures.

signal card_pressed(view: CardView)

const CARD_SIZE := Vector2(110, 160)
const SUIT_CODES := ["S", "H", "D", "C"]

var card: Card = null
var face_down := false
var selected := false


func _init(p_card: Card = null, p_face_down := false) -> void:
	card = p_card
	face_down = p_face_down
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_refresh()


func set_card(p_card: Card) -> void:
	card = p_card
	face_down = false
	_refresh()


func set_face_down(v: bool) -> void:
	face_down = v
	_refresh()


func set_selected(v: bool) -> void:
	selected = v
	queue_redraw()


func _refresh() -> void:
	if face_down or card == null:
		texture = load("res://assets/cards/back.png")
		return
	if card.printed_joker:
		texture = load("res://assets/cards/joker.png")
		return
	var rank_name: String = card.rank_name()
	texture = load("res://assets/cards/%s_%s.png" % [rank_name, SUIT_CODES[card.suit]])


func _draw() -> void:
	if selected:
		draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), Color(1.0, 0.8, 0.2), false, 5.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_pressed.emit(self)
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		card_pressed.emit(self)
		accept_event()
