extends Control

## Login / sign-up gate. The game cannot be entered without an account.

const MENU_SCENE := "res://scenes/main.tscn"

var signup_mode := false

var title_label: Label
var username_edit: LineEdit
var password_edit: LineEdit
var confirm_edit: LineEdit
var email_edit: LineEdit
var remember_check: CheckButton
var primary_button: Button
var switch_button: Button
var error_label: Label


func _ready() -> void:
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
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size = Vector2(480, 0)
	center.add_child(v)

	var game_title := Label.new()
	game_title.text = "Marriage"
	game_title.add_theme_font_size_override("font_size", 80)
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(game_title)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 40)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title_label)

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

	remember_check = CheckButton.new()
	v.add_child(remember_check)

	primary_button = Button.new()
	primary_button.custom_minimum_size = Vector2(0, 72)
	primary_button.add_theme_font_size_override("font_size", 30)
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
	v.add_child(error_label)

	var language := Button.new()
	language.text = tr("menu.language")
	language.custom_minimum_size = Vector2(0, 52)
	language.pressed.connect(func() -> void:
		Locale.toggle()
		get_tree().reload_current_scene())
	v.add_child(language)

	password_edit.text_submitted.connect(func(_t: String) -> void: _on_primary())
	confirm_edit.text_submitted.connect(func(_t: String) -> void: _on_primary())
	_apply_mode()


func _apply_mode() -> void:
	title_label.text = tr("auth.signup_title") if signup_mode else tr("auth.login_title")
	username_edit.placeholder_text = tr("auth.username") if signup_mode else tr("auth.identifier")
	password_edit.placeholder_text = tr("auth.password")
	email_edit.placeholder_text = tr("auth.email")
	email_edit.visible = signup_mode
	confirm_edit.placeholder_text = tr("auth.confirm")
	confirm_edit.visible = signup_mode
	remember_check.text = tr("auth.remember")
	remember_check.visible = not signup_mode
	primary_button.text = tr("auth.signup") if signup_mode else tr("auth.login")
	switch_button.text = tr("auth.to_login") if signup_mode else tr("auth.to_signup")
	error_label.text = ""


func _on_switch() -> void:
	signup_mode = not signup_mode
	_apply_mode()


func _on_primary() -> void:
	var username := username_edit.text
	var password := password_edit.text
	var err := ""
	if signup_mode:
		err = Accounts.sign_up(username, password, confirm_edit.text, email_edit.text)
	else:
		err = Accounts.login(username, password)
	if err != "":
		error_label.text = tr(err)
		return
	if not signup_mode and remember_check.button_pressed:
		Accounts.remember(username)
	elif signup_mode:
		Accounts.forget()
	Session.username = Accounts._clean(username)
	Session.player_name = Session.username.capitalize()
	Audio.play("tap")
	get_tree().change_scene_to_file(MENU_SCENE)
