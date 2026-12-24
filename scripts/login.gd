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


func _ready() -> void:
	# This screen is portrait; only the game tables go landscape.
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)

	UiTheme.setup(self)

	var saved := Accounts.remembered()
	if saved != "":
		Session.username = saved
		Session.player_name = saved.capitalize()
		get_tree().change_scene_to_file(MENU_SCENE)
		return

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.25, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.custom_minimum_size = Vector2(560, 0)
	center.add_child(v)

	var game_title := Label.new()
	game_title.text = "Marriage"
	game_title.add_theme_font_size_override("font_size", 100)
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(game_title)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 52)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title_label)

	username_edit = LineEdit.new()
	username_edit.custom_minimum_size = Vector2(0, 76)
	v.add_child(username_edit)

	password_edit = LineEdit.new()
	password_edit.secret = true
	password_edit.custom_minimum_size = Vector2(0, 76)
	v.add_child(password_edit)

	email_edit = LineEdit.new()
	email_edit.custom_minimum_size = Vector2(0, 76)
	v.add_child(email_edit)

	confirm_edit = LineEdit.new()
	confirm_edit.secret = true
	confirm_edit.custom_minimum_size = Vector2(0, 76)
	v.add_child(confirm_edit)

	activation_edit = LineEdit.new()
	activation_edit.custom_minimum_size = Vector2(0, 76)
	v.add_child(activation_edit)

	remember_check = CheckButton.new()
	v.add_child(remember_check)

	primary_button = Button.new()
	primary_button.custom_minimum_size = Vector2(0, 88)
	primary_button.add_theme_font_size_override("font_size", 36)
	primary_button.pressed.connect(_on_primary)
	v.add_child(primary_button)

	switch_button = Button.new()
	switch_button.custom_minimum_size = Vector2(0, 68)
	switch_button.pressed.connect(_on_switch)
	v.add_child(switch_button)

	error_label = Label.new()
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	error_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.55))
	v.add_child(error_label)

	var language := Button.new()
	language.text = tr("menu.language")
	language.custom_minimum_size = Vector2(0, 60)
	language.pressed.connect(func() -> void:
		Locale.toggle()
		get_tree().reload_current_scene())
	v.add_child(language)

	var credit := Label.new()
	credit.text = tr("menu.developed_by")
	credit.add_theme_font_size_override("font_size", 18)
	credit.add_theme_color_override("font_color", Color(0.85, 0.8, 0.65))
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(credit)

	for field: LineEdit in [username_edit, password_edit, email_edit, confirm_edit, activation_edit]:
		field.add_theme_font_size_override("font_size", 32)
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
		_code_net = null
		error_label.text = (tr("auth.created") % code) + "\n" + tr("auth.email_note")
