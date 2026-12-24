extends Control

## Rules screen, in the current language.


func _ready() -> void:
	# This screen is portrait; only the game tables go landscape.
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)

	UiTheme.setup(self)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.25, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	margin.add_child(v)

	var title := Label.new()
	title.text = tr("rules.title")
	title.add_theme_font_size_override("font_size", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("font_size", 28)
	var paragraphs: Array[String] = []
	for i in range(1, 11):
		var key := "rules.%d" % i
		var paragraph := tr(key)
		if paragraph != key:
			paragraphs.append(paragraph)
	text.text = "\n\n".join(paragraphs)
	scroll.add_child(text)

	var back := Button.new()
	back.text = tr("rules.back")
	back.custom_minimum_size = Vector2(0, 64)
	back.add_theme_font_size_override("font_size", 24)
	back.pressed.connect(func() -> void:
		Audio.play("tap")
		get_tree().change_scene_to_file("res://scenes/main.tscn"))
	v.add_child(back)
