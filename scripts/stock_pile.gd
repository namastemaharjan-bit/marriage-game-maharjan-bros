class_name StockPile
extends Control

## The draw pile: a stack of card backs with a count badge. Emits
## [signal pressed] on tap.

signal pressed

const SIZE := Vector2(130, 175)
const CARD_SIZE := Vector2(110, 160)

var count := 0

var _back: Texture2D


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_back = load("res://assets/cards/back.png")


func set_count(n: int) -> void:
	count = n
	queue_redraw()


func _draw() -> void:
	for i in 3:
		var offset := Vector2(i * 6, 14 - i * 6)
		draw_texture_rect(_back, Rect2(offset, CARD_SIZE), false)
	var centre := Vector2(102, 24)
	draw_circle(centre, 22, Color(0.04, 0.04, 0.05, 0.88))
	draw_arc(centre, 22, 0.0, TAU, 40, Color(1.0, 0.85, 0.35), 2.0)
	var font := ThemeDB.fallback_font
	var text := str(count)
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27)
	draw_string(font, centre + Vector2(-text_size.x / 2.0, 10), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		pressed.emit()
		accept_event()
