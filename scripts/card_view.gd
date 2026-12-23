class_name CardView
extends Panel

## A single playing card drawn with plain controls (no art assets yet).

signal card_pressed(view: CardView)

const CARD_SIZE := Vector2(110, 160)

var card: Card = null
var face_down := false
var selected := false

var _rank_label: Label
var _suit_label: Label
var _style: StyleBoxFlat


func _init(p_card: Card = null, p_face_down := false) -> void:
	card = p_card
	face_down = p_face_down
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP

	_style = StyleBoxFlat.new()
	_style.set_corner_radius_all(10)
	_style.set_border_width_all(3)
	_style.border_color = Color(0.15, 0.15, 0.15)
	add_theme_stylebox_override("panel", _style)

	_rank_label = Label.new()
	_rank_label.add_theme_font_size_override("font_size", 34)
	_rank_label.position = Vector2(10, 6)
	add_child(_rank_label)

	_suit_label = Label.new()
	_suit_label.add_theme_font_size_override("font_size", 60)
	_suit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_suit_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_suit_label.size = CARD_SIZE
	add_child(_suit_label)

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
	_style.border_color = Color(1.0, 0.8, 0.2) if v else Color(0.15, 0.15, 0.15)
	_style.set_border_width_all(5 if v else 3)


func _refresh() -> void:
	if face_down or card == null:
		_style.bg_color = Color(0.14, 0.25, 0.45)
		_rank_label.text = ""
		_suit_label.text = "M"
		_suit_label.add_theme_color_override("font_color", Color(0.6, 0.75, 1.0))
		return
	_style.bg_color = Color(0.98, 0.96, 0.9)
	if card.printed_joker:
		_rank_label.text = "JOKER"
		_rank_label.add_theme_color_override("font_color", Color(0.5, 0.1, 0.5))
		_suit_label.text = "*"
		_suit_label.add_theme_color_override("font_color", Color(0.5, 0.1, 0.5))
		return
	var red := card.suit == Card.Suit.HEARTS or card.suit == Card.Suit.DIAMONDS
	var color := Color(0.75, 0.1, 0.1) if red else Color(0.1, 0.1, 0.1)
	_rank_label.text = card.rank_name()
	_rank_label.add_theme_color_override("font_color", color)
	_suit_label.text = ["S", "H", "D", "C"][card.suit]
	_suit_label.add_theme_color_override("font_color", color)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_pressed.emit(self)
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		card_pressed.emit(self)
		accept_event()
