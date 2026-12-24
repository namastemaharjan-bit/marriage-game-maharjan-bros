extends Control

## Main menu.

const TABLE_SCENE := "res://scenes/table.tscn"
## Shown at the bottom of the menu so the installed build is identifiable.
const VERSION := "v1.4"


func _ready() -> void:
	UiTheme.setup(self)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.25, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)

	var title := Label.new()
	title.text = "Marriage"
	title.add_theme_font_size_override("font_size", 96)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var sub := Label.new()
	sub.text = tr("menu.subtitle")
	sub.add_theme_font_size_override("font_size", 28)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var players := OptionButton.new()
	for n in range(2, 6):
		players.add_item(tr("menu.players") % n, n)
	players.select(clampi(Session.player_count - 2, 0, 3))
	players.custom_minimum_size = Vector2(320, 56)
	v.add_child(players)

	var difficulty := OptionButton.new()
	difficulty.add_item(tr("menu.diff_easy"), BotAI.Difficulty.EASY)
	difficulty.add_item(tr("menu.diff_normal"), BotAI.Difficulty.NORMAL)
	difficulty.add_item(tr("menu.diff_hard"), BotAI.Difficulty.HARD)
	difficulty.select(clampi(Session.bot_difficulty, 0, 2))
	difficulty.custom_minimum_size = Vector2(320, 56)
	v.add_child(difficulty)

	var play := _button(tr("menu.offline"), 28)
	play.pressed.connect(func() -> void:
		Audio.play("tap")
		Session.player_count = 2 + players.selected
		Session.bot_difficulty = difficulty.get_item_id(difficulty.selected)
		get_tree().change_scene_to_file(TABLE_SCENE))
	v.add_child(play)

	var online := _button(tr("menu.online"), 24)
	online.pressed.connect(func() -> void:
		Audio.play("tap")
		get_tree().change_scene_to_file("res://scenes/lobby.tscn"))
	v.add_child(online)

	var nepali_cards := CheckButton.new()
	nepali_cards.text = tr("menu.nepali_cards")
	nepali_cards.button_pressed = Session.nepali_ranks
	nepali_cards.custom_minimum_size = Vector2(320, 48)
	nepali_cards.toggled.connect(func(on: bool) -> void: Session.nepali_ranks = on)
	v.add_child(nepali_cards)

	var rules := _button(tr("menu.rules"), 24)
	rules.pressed.connect(func() -> void:
		Audio.play("tap")
		get_tree().change_scene_to_file("res://scenes/rules.tscn"))
	v.add_child(rules)

	var language := _button(tr("menu.language"), 22)
	language.pressed.connect(func() -> void:
		Locale.toggle()
		get_tree().reload_current_scene())
	v.add_child(language)

	var version := Label.new()
	version.text = VERSION
	version.add_theme_font_size_override("font_size", 16)
	version.add_theme_color_override("font_color", Color(0.7, 0.75, 0.7))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(version)


func _button(text: String, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 60)
	b.add_theme_font_size_override("font_size", font_size)
	return b
