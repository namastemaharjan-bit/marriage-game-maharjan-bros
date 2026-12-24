class_name CardView
extends TextureRect

## A single playing card, drawn from the generated card textures.

signal card_pressed(view: CardView)

const CARD_SIZE := Vector2(110, 160)
const SUIT_CODES := ["S", "H", "D", "C"]

var card: Card = null
var face_down := false
var selected := false

var _name_label: Label


func _init(p_card: Card = null, p_face_down := false) -> void:
	card = p_card
	face_down = p_face_down
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	_name_label = Label.new()
	_name_label.position = Vector2(0, CARD_SIZE.y - 28)
	_name_label.size = Vector2(CARD_SIZE.x, 24)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 17)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_label)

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
	_name_label.visible = false
	if face_down or card == null:
		texture = load("res://assets/cards/back.png")
		return
	if card.printed_joker:
		texture = load("res://assets/cards/joker.png")
	else:
		var rank_name: String = card.rank_name()
		texture = load("res://assets/cards/%s_%s.png" % [rank_name, SUIT_CODES[card.suit]])
	if Session.nepali_ranks:
		_name_label.text = card.nepali_name()
		var red := card.suit == Card.Suit.HEARTS or card.suit == Card.Suit.DIAMONDS
		_name_label.add_theme_color_override("font_color",
			Color(0.65, 0.1, 0.12) if red and not card.printed_joker else Color(0.15, 0.15, 0.18))
		_name_label.visible = true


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
