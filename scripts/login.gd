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
var _card: PanelContainer
var _bg: ColorRect
var _accent_bar: ColorRect

func _ready() -> void:
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	UiTheme.setup(self)

	var saved := Accounts.remembered()
	if saved != "":
		Session.username = saved
		Session.player_name = saved.capitalize()
		get_tree().change_scene_to_file(MENU_SCENE)
		return

	# --- Animated gradient background ---
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color(0.02, 0.08, 0.05)
	add_child(_bg)

	# Radial glow in center
	var glow := TextureRect.new()
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	var glow_grad := Gradient.new()
	glow_grad.set_color(0, Color(0.12, 0.35, 0.18, 0.4))
	glow_grad.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var glow_tex := GradientTexture2D.new()
	glow_tex.gradient = glow_grad
	glow_tex.fill_from = Vector2(0.5, 0.3)
	glow_tex.fill_to = Vector2(0.5, 0.9)
	glow.texture = glow_tex
	add_child(glow)

	# --- Top accent bar ---
	_accent_bar = ColorRect.new()
	_accent_bar.color = Color(0.78, 0.64, 0.32)
	_accent_bar.custom_minimum_size = Vector2(0, 4)
	_accent_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	add_child(_accent_bar)

	# --- Main layout ---
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 24)
	main_v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(main_v)

	# --- Logo / Brand area ---
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 4)
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	main_v.add_child(brand)

	var suit_row := HBoxContainer.new()
	suit_row.alignment = BoxContainer.ALIGNMENT_CENTER
	suit_row.add_theme_constant_override("separation", 16)
	brand.add_child(suit_row)

	for s in ["♠", "♥", "♦", "♣"]:
		var sl := Label.new()
		sl.text = s
		sl.add_theme_font_size_override("font_size", 32)
		if s == "♥" or s == "♦":
			sl.add_theme_color_override("font_color", Color(0.85, 0.25, 0.25))
		else:
			sl.add_theme_color_override("font_color", Color(0.78, 0.64, 0.32))
		suit_row.add_child(sl)

	var game_title := Label.new()
	game_title.text = "MARRIAGE"
	game_title.add_theme_font_size_override("font_size", 56)
	game_title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85))
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_child(game_title)

	var subtitle := Label.new()
	subtitle.text = "Nepali Card Game"
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.add_theme_color_override("font_color", Color(0.7, 0.75, 0.7, 0.8))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_child(subtitle)

	# --- Card container ---
	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(580, 0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.08, 0.18, 0.12, 0.95)
	card_style.set_corner_radius_all(20)
	card_style.set_border_width_all(1)
	card_style.border_color = Color(0.78, 0.64, 0.32, 0.35)
	card_style.shadow_color = Color(0, 0, 0, 0.5)
	card_style.shadow_size = 16
	card_style.shadow_offset = Vector2(0, 8)
	card_style.content_margin_left = 36
	card_style.content_margin_right = 36
	card_style.content_margin_top = 32
	card_style.content_margin_bottom = 32
	_card.add_theme_stylebox_override("panel", card_style)
	main_v.add_child(_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_card.add_child(v)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	v.add_child(title_label)

	# Thin divider inside card
	var div := HSeparator.new()
	var div_style := StyleBoxFlat.new()
	div_style.bg_color = Color(0.78, 0.64, 0.32, 0.25)
	div_style.content_margin_top = 1
	div_style.content_margin_bottom = 1
	div.add_theme_stylebox_override("separator", div_style)
	v.add_child(div)

	username_edit = LineEdit.new()
	username_edit.custom_minimum_size = Vector2(0, 64)
	v.add_child(username_edit)

	password_edit = LineEdit.new()
	password_edit.secret = true
	password_edit.custom_minimum_size = Vector2(0, 64)
	v.add_child(password_edit)

	email_edit = LineEdit.new()
	email_edit.custom_minimum_size = Vector2(0, 64)
	v.add_child(email_edit)

	confirm_edit = LineEdit.new()
	confirm_edit.secret = true
	confirm_edit.custom_minimum_size = Vector2(0, 64)
	v.add_child(confirm_edit)

	activation_edit = LineEdit.new()
	activation_edit.custom_minimum_size = Vector2(0, 64)
	v.add_child(activation_edit)

	remember_check = CheckButton.new()
	v.add_child(remember_check)

	primary_button = Button.new()
	primary_button.custom_minimum_size = Vector2(0, 68)
	primary_button.add_theme_font_size_override("font_size", 30)
	primary_button.pressed.connect(_on_primary)
	v.add_child(primary_button)

	switch_button = Button.new()
	switch_button.custom_minimum_size = Vector2(0, 52)
	switch_button.pressed.connect(_on_switch)
	switch_button.flat = true
	switch_button.add_theme_color_override("font_color", Color(0.78, 0.64, 0.32))
	v.add_child(switch_button)

	error_label = Label.new()
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	error_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4))
	error_label.add_theme_font_size_override("font_size", 22)
	v.add_child(error_label)

	# --- Bottom: language + credit ---
	var bottom := VBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	main_v.add_child(bottom)

	var language := Button.new()
	language.text = tr("menu.language")
	language.custom_minimum_size = Vector2(0, 48)
	language.flat = true
	language.add_theme_color_override("font_color", Color(0.6, 0.7, 0.65))
	language.pressed.connect(func() -> void:
		Locale.toggle()
		get_tree().reload_current_scene())
	bottom.add_child(language)

	var credit := Label.new()
	credit.text = tr("menu.developed_by")
	credit.add_theme_font_size_override("font_size", 16)
	credit.add_theme_color_override("font_color", Color(0.5, 0.55, 0.5, 0.7))
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(credit)

	for field: LineEdit in [username_edit, password_edit, email_edit, confirm_edit, activation_edit]:
		field.add_theme_font_size_override("font_size", 28)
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
