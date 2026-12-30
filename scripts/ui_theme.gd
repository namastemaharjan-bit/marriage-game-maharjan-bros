class_name UiTheme
extends RefCounted

## Applies the game's look: DejaVu Sans for Latin and card symbols with Noto
## Sans Devanagari as a fallback, plus consistent button, input and menu
## styles.


static func setup(control: Control) -> void:
	var latin: FontFile = load("res://assets/fonts/DejaVuSans.ttf")
	var devanagari: FontFile = load("res://assets/fonts/NotoSansDevanagari-Regular.ttf")
	latin.fallbacks = [devanagari]
	var theme := Theme.new()
	theme.default_font = latin
	theme.default_font_size = 36

	# Buttons: dark green card-table look with a gold edge.
	var normal := _button_style(Color(0.05, 0.16, 0.09, 0.96), Color(0.78, 0.64, 0.32, 0.85))
	var hover := _button_style(Color(0.09, 0.28, 0.15, 0.98), Color(0.95, 0.8, 0.42))
	var pressed := _button_style(Color(0.03, 0.1, 0.06, 1.0), Color(0.66, 0.52, 0.24))
	var disabled := _button_style(Color(0.05, 0.1, 0.07, 0.55), Color(0.4, 0.38, 0.3, 0.5))
	disabled.shadow_size = 0
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_font_size("font_size", "Button", 36)
	theme.set_color("font_color", "Button", Color(1, 1, 1))
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.82))
	theme.set_color("font_pressed_color", "Button", Color(0.9, 0.86, 0.7))
	theme.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))

	# Dropdowns match the buttons.
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		theme.set_stylebox(state, "OptionButton", theme.get_stylebox(state, "Button"))
	theme.set_font_size("font_size", "OptionButton", 34)
	theme.set_color("font_color", "OptionButton", Color(1, 1, 1))

	# Text fields.
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0.03, 0.1, 0.06, 0.95)
	field.set_corner_radius_all(10)
	field.set_border_width_all(2)
	field.border_color = Color(0.5, 0.45, 0.3, 0.6)
	field.content_margin_left = 14
	field.content_margin_right = 14
	field.content_margin_top = 10
	field.content_margin_bottom = 10
	theme.set_stylebox("normal", "LineEdit", field)
	var focused := field.duplicate() as StyleBoxFlat
	focused.bg_color = Color(0.05, 0.14, 0.08, 0.98)
	focused.set_border_width_all(2)
	focused.border_color = Color(0.95, 0.8, 0.42)
	focused.shadow_color = Color(0.95, 0.8, 0.42, 0.35)
	focused.shadow_size = 8
	theme.set_stylebox("focus", "LineEdit", focused)
	theme.set_font_size("font_size", "LineEdit", 34)
	theme.set_color("font_color", "LineEdit", Color(1, 1, 1, 0.95))
	theme.set_color("font_placeholder_color", "LineEdit", Color(1, 1, 1, 0.4))
	theme.set_color("caret_color", "LineEdit", Color(0.98, 0.86, 0.5))
	theme.set_color("selection_color", "LineEdit", Color(0.78, 0.64, 0.32, 0.4))

	theme.set_font_size("font_size", "CheckButton", 31)
	theme.set_color("font_color", "CheckButton", Color(1, 1, 1, 0.9))

	control.theme = theme


static func blink_caret(edit: LineEdit) -> void:
	edit.caret_blink = true
	edit.caret_blink_interval = 0.5


static func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(12)
	s.set_border_width_all(2)
	s.border_color = border
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 2)
	return s
