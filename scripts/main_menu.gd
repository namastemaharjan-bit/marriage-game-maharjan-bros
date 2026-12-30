extends Control

## Main menu.

const TABLE_SCENE := "res://scenes/table.tscn"
## Shown at the bottom of the menu so the installed build is identifiable.
const VERSION := "v7.3"

var _coins_label: Label


func _ready() -> void:
	# This screen is portrait; only the game tables go landscape.
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)

	UiTheme.setup(self)

	# Check for updates on startup.
	UpdateChecker.check(self, Session.DEFAULT_SERVERS[0])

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
	sub.add_theme_font_size_override("font_size", 36)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var players := OptionButton.new()
	for n in range(2, 6):
		players.add_item(tr("menu.players") % n, n)
	players.select(clampi(Session.player_count - 2, 0, 3))
	players.custom_minimum_size = Vector2(320, 68)
	v.add_child(players)

	var difficulty := OptionButton.new()
	difficulty.add_item(tr("menu.diff_easy"), BotAI.Difficulty.EASY)
	difficulty.add_item(tr("menu.diff_normal"), BotAI.Difficulty.NORMAL)
	difficulty.add_item(tr("menu.diff_hard"), BotAI.Difficulty.HARD)
	difficulty.select(clampi(Session.bot_difficulty, 0, 2))
	difficulty.custom_minimum_size = Vector2(320, 68)
	v.add_child(difficulty)

	var stake := OptionButton.new()
	stake.add_item(tr("menu.stake_practice"), 0)
	for rate in [2, 5, 10]:
		stake.add_item(tr("menu.stake_rate") % rate, rate)
		stake.set_item_icon(stake.item_count - 1, _coin_texture(28))
	var rate_ids := [0, 2, 5, 10]
	stake.select(maxi(0, rate_ids.find(Session.coins_per_maal)))
	stake.custom_minimum_size = Vector2(320, 68)
	v.add_child(stake)

	var play := _button(tr("menu.offline"), 30)
	play.pressed.connect(func() -> void:
		Audio.play("tap")
		Session.player_count = 2 + players.selected
		Session.bot_difficulty = difficulty.get_item_id(difficulty.selected)
		Session.coins_per_maal = stake.get_item_id(stake.selected)
		get_tree().change_scene_to_file(TABLE_SCENE))
	v.add_child(play)

	var online := _button(tr("menu.online"), 26)
	online.pressed.connect(func() -> void:
		Audio.play("tap")
		get_tree().change_scene_to_file("res://scenes/lobby.tscn"))
	v.add_child(online)

	var nepali_cards := CheckButton.new()
	nepali_cards.text = tr("menu.nepali_cards")
	nepali_cards.button_pressed = Session.nepali_ranks
	nepali_cards.custom_minimum_size = Vector2(320, 60)
	nepali_cards.toggled.connect(func(on: bool) -> void: Session.nepali_ranks = on)
	v.add_child(nepali_cards)

	var rules := _button(tr("menu.rules"), 26)
	rules.pressed.connect(func() -> void:
		Audio.play("tap")
		get_tree().change_scene_to_file("res://scenes/rules.tscn"))
	v.add_child(rules)

	var language := _button(tr("menu.language"), 24)
	language.pressed.connect(func() -> void:
		Locale.toggle()
		get_tree().reload_current_scene())
	v.add_child(language)

	var coins_row := HBoxContainer.new()
	coins_row.alignment = BoxContainer.ALIGNMENT_CENTER
	coins_row.add_theme_constant_override("separation", 12)
	coins_row.add_child(_coin_icon(34))
	var coins_label := Label.new()
	_coins_label = coins_label
	coins_label.text = tr("menu.coins") % Accounts.get_coins(Session.username)
	coins_label.add_theme_font_size_override("font_size", 30)
	coins_row.add_child(coins_label)
	var shop := _button(tr("menu.shop"), 20)
	shop.custom_minimum_size = Vector2(170, 60)
	shop.pressed.connect(_open_shop)
	coins_row.add_child(shop)
	v.add_child(coins_row)

	var account_row := HBoxContainer.new()
	account_row.alignment = BoxContainer.ALIGNMENT_CENTER
	account_row.add_theme_constant_override("separation", 14)
	var user_label := Label.new()
	user_label.text = tr("auth.logged_in_as") % (Session.username if Session.username != "" else "-")
	user_label.add_theme_font_size_override("font_size", 28)
	account_row.add_child(user_label)
	var logout := _button(tr("auth.logout"), 20)
	logout.custom_minimum_size = Vector2(170, 60)
	logout.pressed.connect(func() -> void:
		Accounts.forget()
		Session.username = ""
		get_tree().change_scene_to_file("res://scenes/login.tscn"))
	account_row.add_child(logout)
	v.add_child(account_row)

	var credit := Label.new()
	credit.text = tr("menu.developed_by")
	credit.add_theme_font_size_override("font_size", 24)
	credit.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	credit.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	credit.add_theme_constant_override("shadow_offset_x", 2)
	credit.add_theme_constant_override("shadow_offset_y", 2)
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(credit)

	var version := Label.new()
	version.text = VERSION
	version.add_theme_font_size_override("font_size", 22)
	version.add_theme_color_override("font_color", Color(0.7, 0.75, 0.7))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(version)


## Coin texture resized for Button/OptionButton icons. Goes through the
## imported texture (not a filesystem path) so it works in the exported APK.
func _coin_texture(px: int) -> Texture2D:
	var tex: Texture2D = load("res://assets/coin.png")
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return tex
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


func _coin_icon(px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/coin.png")
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _button(text: String, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 76)
	b.add_theme_font_size_override("font_size", font_size + 6)
	return b


## Coin packs. Demo shop until Play Billing lands: tapping a pack adds
## its coins to the account instantly and updates the shown balance.
func _open_shop() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = tr("menu.shop")
	dialog.min_size = Vector2i(560, 380)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	var balance_row := HBoxContainer.new()
	balance_row.alignment = BoxContainer.ALIGNMENT_CENTER
	balance_row.add_theme_constant_override("separation", 12)
	balance_row.add_child(_coin_icon(34))
	var balance := Label.new()
	balance.text = tr("menu.coins") % Accounts.get_coins(Session.username)
	balance.add_theme_font_size_override("font_size", 30)
	balance_row.add_child(balance)
	v.add_child(balance_row)
	for amount in [5000, 10000, 15000]:
		var amt: int = amount
		var pack := Button.new()
		pack.icon = _coin_texture(40)
		pack.text = tr("menu.coin_pack") % amt
		pack.custom_minimum_size = Vector2(460, 68)
		pack.add_theme_font_size_override("font_size", 30)
		pack.pressed.connect(func() -> void:
			Audio.play("tap")
			if Session.username != "":
				Accounts.add_coins(Session.username, amt)
				balance.text = tr("menu.coins") % Accounts.get_coins(Session.username))
		v.add_child(pack)
	var note := Label.new()
	note.text = tr("menu.shop_note")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.custom_minimum_size = Vector2(460, 0)
	note.add_theme_font_size_override("font_size", 24)
	v.add_child(note)
	dialog.add_child(v)
	add_child(dialog)
	# Refresh the menu balance when the shop closes (coins may have changed).
	dialog.confirmed.connect(_refresh_coins_label)
	dialog.canceled.connect(_refresh_coins_label)
	dialog.popup_centered()


func _refresh_coins_label() -> void:
	if _coins_label != null and is_instance_valid(_coins_label):
		_coins_label.text = tr("menu.coins") % Accounts.get_coins(Session.username)
