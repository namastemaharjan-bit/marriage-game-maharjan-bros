class_name CardView
extends TextureRect

## A single playing card. Taps emit [signal card_pressed]; presses that move
## turn into a drag ([signal drag_started], [signal drag_moved],
## [signal drag_ended]).

signal card_pressed(view: CardView)
signal drag_started(view: CardView)
signal drag_moved(view: CardView, relative: Vector2)
signal drag_ended(view: CardView)

const CARD_SIZE := Vector2(110, 160)
## Opponent throw cards by the seats: big enough to read at a glance.
const MINI_SIZE := Vector2(72, 105)
const SUIT_CODES := ["S", "H", "D", "C"]
const DRAG_THRESHOLD := 12.0

var card: Card = null
var face_down := false
var selected := false
var compact := false

var _name_label: Label
var _pressed := false
var _dragging := false
var _drag_distance := 0.0


## A small, non-interactive card for lists and seat displays.
static func mini(p_card: Card, p_face_down := false) -> CardView:
	var v := CardView.new(p_card, p_face_down)
	v.custom_minimum_size = MINI_SIZE
	v.size = v.custom_minimum_size
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.compact = true
	v._refresh()
	return v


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
	_name_label.add_theme_font_size_override("font_size", 18)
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
	if Session.nepali_ranks and not compact:
		_name_label.text = card.nepali_name()
		var red := card.suit == Card.Suit.HEARTS or card.suit == Card.Suit.DIAMONDS
		_name_label.add_theme_color_override("font_color",
			Color(0.65, 0.1, 0.12) if red and not card.printed_joker else Color(0.15, 0.15, 0.18))
		_name_label.visible = true


func _draw() -> void:
	if selected:
		draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), Color(1.0, 0.8, 0.2), false, 5.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = true
			_dragging = false
			_drag_distance = 0.0
		elif _pressed:
			_pressed = false
			if _dragging:
				_dragging = false
				drag_ended.emit(self)
			else:
				card_pressed.emit(self)
		accept_event()
	elif event is InputEventMouseMotion and _pressed:
		_drag_distance += event.relative.length()
		if not _dragging and _drag_distance > DRAG_THRESHOLD:
			_dragging = true
			drag_started.emit(self)
		if _dragging:
			drag_moved.emit(self, event.relative)
		accept_event()
