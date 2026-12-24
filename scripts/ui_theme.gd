class_name UiTheme
extends RefCounted

## Applies the game's font setup: DejaVu Sans for Latin and card symbols,
## with Noto Sans Devanagari as a fallback for Nepali text.


static func setup(control: Control) -> void:
	var latin: FontFile = load("res://assets/fonts/DejaVuSans.ttf")
	var devanagari: FontFile = load("res://assets/fonts/NotoSansDevanagari-Regular.ttf")
	latin.fallbacks = [devanagari]
	var theme := Theme.new()
	theme.default_font = latin
	theme.default_font_size = 24
	control.theme = theme
