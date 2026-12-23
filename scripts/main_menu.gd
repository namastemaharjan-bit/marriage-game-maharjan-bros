extends Control

## Main menu.

const TABLE_SCENE := "res://scenes/table.tscn"


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.25, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 24)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)

	var title := Label.new()
	title.text = "Marriage"
	title.add_theme_font_size_override("font_size", 96)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var sub := Label.new()
	sub.text = "Nepali rummy · 3 decks · 21 cards"
	sub.add_theme_font_size_override("font_size", 28)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var players := OptionButton.new()
	for n in range(2, 6):
		players.add_item("%d players" % n, n)
	players.select(clampi(Session.player_count - 2, 0, 3))
	players.custom_minimum_size = Vector2(320, 56)
	v.add_child(players)

	var play := Button.new()
	play.text = "Play offline"
	play.custom_minimum_size = Vector2(320, 64)
	play.add_theme_font_size_override("font_size", 28)
	play.pressed.connect(func() -> void:
		Session.player_count = 2 + players.selected
		get_tree().change_scene_to_file(TABLE_SCENE))
	v.add_child(play)

	var online := Button.new()
	online.text = "Online multiplayer"
	online.custom_minimum_size = Vector2(320, 64)
	online.add_theme_font_size_override("font_size", 24)
	online.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/lobby.tscn"))
	v.add_child(online)
