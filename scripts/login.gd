extends Control

## Login / sign-up gate. The game cannot be entered without an account.

const MENU_SCENE := "res://scenes/main.tscn"

var signup_mode := false
var activation_mode := false
var _code_net: NetClient
var pending_identifier := ""

var title_label: Label
var username_edit: LineEdit
var password_edit: LineEdit
var confirm_edit: LineEdit
var email_edit: LineEdit
var activation_edit: LineEdit
var remember_check: CheckButton
var primary_button: Button
var switch_button: Button
var error_label: Label
var _card_container: PanelContainer
var _deco_labels: Array[Label] = []

func _ready() -> void:
	# This screen is portrait; only the game tables go landscape.
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)

	UiTheme.setup(self)

	# Check for updates on startup.
	UpdateChecker.check(self, Session.DEFAULT_SERVERS[0])

	var saved := Accounts.remembered()
	if saved != "":
		Session.username = saved
		Session.player_name = saved.capitalize()
		get_tree().change_scene_to_file(MENU_SCENE)
		return

	# --- Decorative background ---
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.18, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Subtle gradient overlay
	var grad := TextureRect.new()
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.0, 0.0, 0.0, 0.0))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.35))
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = gradient
	grad_tex.fill_from = Vector2(0.5, 0.0)
	grad_tex.fill_to = Vector2(0.5, 1.0)
	grad.texture = grad_tex
	add_child(grad)

	# Decorative card-suit symbols floating in background
	var suits := ["♠", "♥", "♦", "♣"]
	var positions := [Vector2(0.08, 0.12), Vector2(0.92, 0.15), Vector2(0.12, 0.85), Vector2(0.88, 0.82), Vector2(0.5, 0.06)]
	for i in range(positions.size()):
		var deco := Label.new()
		deco.text = suits[i % suits.size()]
		deco.add_theme_font_size_override("font_size", 72 if i < 4 else 48)
		deco.add_theme_color_override("font_color", Color(1, 1, 1, 0.06))
		deco.position = Vector2(positions[i].x * 720, positions[i].y * 1280)
		deco.z_index = -1
		add_child(deco)
		_deco_labels.append(deco)

	# --- Main card container ---
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card_container = PanelContainer.new()
	_card_container.custom_minimum_size = Vector2(600, 0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.06, 0.2, 0.12, 0.92)
	card_style.set_corner_radius_all(24)
	card_style.set_border_width_all(2)
	card_style.border_color = Color(0.78, 0.64, 0.32, 0.6)
	card_style.shadow_color = Color(0, 0, 0, 0.5)
	card_style.shadow_size = 12
	card_style.shadow_offset = Vector2(0, 6)
	card_style.content_margin_left = 40
	card_style.content_margin_right = 40
	card_style.content_margin_top = 36
	card_style.content_margin_bottom = 36
	_card_container.add_theme_stylebox_override("panel", card_style)
	center.add_child(_card_container)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_card_container.add_child(v)

	# Title with decorative line
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 12)
	v.add_child(title_row)

	var left_deco := Label.new()
	left_deco.text = "♠"
	left_deco.add_theme_font_size_override("font_size", 36)
	left_deco.add_theme_color_override("font_color", Color(0.78, 0.64, 0.32))
	title_row.add_child(left_deco)

	var game_title := Label.new()
	game_title.text = "Marriage"
	game_title.add_theme_font_size_override("font_size", 72)
	game_title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	title_row.add_child(game_title)

	var right_deco := Label.new()
	right_deco.text = "♥"
	right_deco.add_theme_font_size_override("font_size", 36)
	right_deco.add_theme_color_override("font_color", Color(0.85, 0.3, 0.3))
	title_row.add_child(right_deco)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 40)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_color_override("font_color", Color(0.85, 0.8, 0.65))
	v.add_child(title_label)

	# Decorative divider
	var divider := HSeparator.new()
	var div_style := StyleBoxFlat.new()
	div_style.bg_color = Color(0.78, 0.64, 0.32, 0.4)
	div_style.content_margin_top = 2
	div_style.content_margin_bottom = 2
	divider.add_theme_stylebox_override("separator", div_style)
	v.add_child(divider)

	username_edit = LineEdit.new()
	username_edit.custom_minimum_size = Vector2(0, 72)
	v.add_child(username_edit)

	password_edit = LineEdit.new()
	password_edit.secret = true
	password_edit.custom_minimum_size = Vector2(0, 72)
	v.add_child(password_edit)

	email_edit = LineEdit.new()
	email_edit.custom_minimum_size = Vector2(0, 72)
	v.add_child(email_edit)

	confirm_edit = LineEdit.new()
	confirm_edit.secret = true
	confirm_edit.custom_minimum_size = Vector2(0, 72)
	v.add_child(confirm_edit)

	activation_edit = LineEdit.new()
	activation_edit.custom_minimum_size = Vector2(0, 72)
	v.add_child(activation_edit)

	remember_check = CheckButton.new()
	v.add_child(remember_check)

	primary_button = Button.new()
	primary_button.custom_minimum_size = Vector2(0, 80)
	primary_button.add_theme_font_size_override("font_size", 34)
	primary_button.pressed.connect(_on_primary)
	v.add_child(primary_button)

	switch_button = Button.new()
	switch_button.custom_minimum_size = Vector2(0, 60)
	switch_button.pressed.connect(_on_switch)
	v.add_child(switch_button)

	error_label = Label.new()
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	error_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.55))
	error_label.add_theme_font_size_override("font_size", 24)
	v.add_child(error_label)

	# Language and credit below the card
	var bottom_v := VBoxContainer.new()
	bottom_v.add_theme_constant_override("separation", 8)
	bottom_v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(bottom_v)

	var language := Button.new()
	language.text = tr("menu.language")
	language.custom_minimum_size = Vector2(0, 52)
	language.pressed.connect(func() -> void:
		Locale.toggle()
		get_tree().reload_current_scene())
	bottom_v.add_child(language)

	var credit := Label.new()
	credit.text = tr("menu.developed_by")
	credit.add_theme_font_size_override("font_size", 18)
	credit.add_theme_color_override("font_color", Color(0.85, 0.8, 0.65))
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom_v.add_child(credit)

	for field: LineEdit in [username_edit, password_edit, email_edit, confirm_edit, activation_edit]:
		field.add_theme_font_size_override("font_size", 30)
	password_edit.text_submitted.connect(func(_t: String) -> void: _on_primary())
	confirm_edit.text_submitted.connect(func(_t: String) -> void: _on_primary())
	_apply_mode()


func _apply_mode() -> void:
	title_label.text = tr("auth.signup_title") if signup_mode else tr("auth.login_title")
	if activation_mode:
		title_label.text = tr("auth.activate")
	username_edit.placeholder_text = tr("auth.username") if signup_mode else tr("auth.identifier")
	password_edit.placeholder_text = tr("auth.password")
	email_edit.placeholder_text = tr("auth.email")
	confirm_edit.placeholder_text = tr("auth.confirm")
	activation_edit.placeholder_text = tr("auth.code")
	username_edit.visible = not activation_mode
	password_edit.visible = not activation_mode
	email_edit.visible = signup_mode and not activation_mode
	confirm_edit.visible = signup_mode and not activation_mode
	activation_edit.visible = activation_mode
	remember_check.text = tr("auth.remember")
	remember_check.visible = not signup_mode and not activation_mode
	primary_button.text = tr("auth.activate") if activation_mode \
		else (tr("auth.signup") if signup_mode else tr("auth.login"))
	switch_button.text = tr("auth.to_login") if signup_mode else tr("auth.to_signup")
	switch_button.visible = not activation_mode
	error_label.text = ""


func _on_switch() -> void:
	signup_mode = not signup_mode
	_apply_mode()


func _on_primary() -> void:
	if activation_mode:
		var act_err := Accounts.activate(pending_identifier, activation_edit.text)
		if act_err != "":
			error_label.text = tr(act_err)
			return
		activation_mode = false
		_apply_mode()
		error_label.text = tr("auth.activated")
		return
	var username := username_edit.text
	var password := password_edit.text
	if signup_mode:
		var err := Accounts.sign_up(username, password, confirm_edit.text, email_edit.text)
		if err != "":
			error_label.text = tr(err)
			return
		var pending := Accounts.pending_activation(username)
		var signup_email := email_edit.text.strip_edges()
		signup_mode = false
		_apply_mode()
		_request_activation_email(signup_email, str(pending.get("code", "")))
		return
	var login_err := Accounts.login(username, password)
	if login_err == "auth.err_not_active":
		pending_identifier = username
		activation_mode = true
		_apply_mode()
		error_label.text = tr("auth.err_not_active")
		return
	if login_err != "":
		error_label.text = tr(login_err)
		return
	if remember_check.button_pressed:
		Accounts.remember(username)
	Session.username = Accounts._clean(username)
	Session.player_name = Session.username.capitalize()
	Audio.play("tap")
	get_tree().change_scene_to_file(MENU_SCENE)


func _process(_delta: float) -> void:
	if _code_net != null:
		_code_net.poll()


func _server_url() -> String:
	var prefs := ConfigFile.new()
	if prefs.load("user://prefs.cfg") == OK:
		var url := str(prefs.get_value("net", "server", ""))
		if url != "":
			return url
	return Session.DEFAULT_SERVERS[0]


## Asks the server to email the activation code; falls back to showing it.
func _request_activation_email(email: String, code: String) -> void:
	if email == "":
		error_label.text = (tr("auth.created") % code) + "\n" + tr("auth.email_note")
		return
	error_label.text = tr("auth.sending_email")
	var handled := [false]
	_code_net = NetClient.new()
	_code_net.opened.connect(func() -> void:
		_code_net.send({"t": "hello", "name": "signup"})
		_code_net.send({"t": "send_code", "email": email, "code": code}))
	_code_net.message.connect(func(msg: Dictionary) -> void:
		if handled[0]:
			return
		match msg.get("t", ""):
			"code_sent":
				handled[0] = true
				error_label.text = tr("auth.code_emailed") % email
			"code_error":
				handled[0] = true
				error_label.text = (tr("auth.created") % code) + "\n" + tr("auth.email_note") \
					+ "\n" + str(msg.get("msg", ""))
		if handled[0] and _code_net != null:
			_code_net.close()
			_code_net = null)
	_code_net.closed.connect(func() -> void:
		if not handled[0] and _code_net != null:
			error_label.text = (tr("auth.created") % code) + "\n" + tr("auth.email_note")
			_code_net = null)
	if _code_net.connect_to_url(_server_url()) != OK:
		_code_net.close()
		_code_net = null
		error_label.text = (tr("auth.created") % code) + "\n" + tr("auth.email_note")
