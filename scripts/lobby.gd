extends Control

## Online lobby: pick a name and server, create or join a room.

var net: NetClient = null
var _pending: Dictionary = {}

var name_edit: LineEdit
var server_edit: LineEdit
var code_edit: LineEdit
var players_option: OptionButton
var status_label: Label
var room_box: VBoxContainer
var seats_label: Label
var start_button: Button
var code_label: Label
var _room: Dictionary = {}
var _server_url := ""
## Addresses tried in order when connecting: the typed one first, then the
## last used, then these known ones (LAN, then Tailscale for other networks).
const DEFAULT_SERVERS := ["ws://10.0.0.22:9080", "ws://100.92.33.8:9080"]
var _queue: Array[String] = []
var _attempt := 0
var qr_view: QRView
var invite_label: Label


func _ready() -> void:
	UiTheme.setup(self)
	_build_ui()


func _process(_delta: float) -> void:
	if net != null:
		net.poll()


func _build_ui() -> void:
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

	var title := Label.new()
	title.text = tr("lobby.title")
	title.add_theme_font_size_override("font_size", 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var quick_button := Button.new()
	quick_button.text = tr("lobby.quick")
	quick_button.custom_minimum_size = Vector2(0, 80)
	quick_button.add_theme_font_size_override("font_size", 34)
	quick_button.pressed.connect(func() -> void:
		Session.clear_token()
		_connect_then({"t": "quick"}))
	v.add_child(quick_button)

	name_edit = LineEdit.new()
	name_edit.placeholder_text = tr("lobby.name")
	name_edit.text = Session.player_name
	name_edit.custom_minimum_size = Vector2(0, 60)
	v.add_child(name_edit)

	server_edit = LineEdit.new()
	server_edit.placeholder_text = tr("lobby.server")
	server_edit.text = "ws://127.0.0.1:9080"
	var prefs := ConfigFile.new()
	if prefs.load("user://prefs.cfg") == OK:
		server_edit.text = str(prefs.get_value("net", "server", server_edit.text))
	server_edit.custom_minimum_size = Vector2(0, 60)
	v.add_child(server_edit)

	if Session.load_token() != "":
		var reconnect_button := Button.new()
		reconnect_button.text = tr("lobby.reconnect")
		reconnect_button.custom_minimum_size = Vector2(0, 56)
		reconnect_button.pressed.connect(func() -> void: _connect_then({}))
		v.add_child(reconnect_button)

	var create_row := HBoxContainer.new()
	create_row.add_theme_constant_override("separation", 10)
	players_option = OptionButton.new()
	for n in range(2, 6):
		players_option.add_item(tr("menu.players") % n, n)
	players_option.select(clampi(Session.player_count - 2, 0, 3))
	players_option.custom_minimum_size = Vector2(220, 60)
	create_row.add_child(players_option)
	var create_button := Button.new()
	create_button.text = tr("lobby.create")
	create_button.custom_minimum_size = Vector2(0, 60)
	create_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_button.pressed.connect(_on_create)
	create_row.add_child(create_button)
	v.add_child(create_row)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 10)
	code_edit = LineEdit.new()
	code_edit.placeholder_text = tr("lobby.code")
	code_edit.custom_minimum_size = Vector2(220, 60)
	join_row.add_child(code_edit)
	var join_button := Button.new()
	join_button.text = tr("lobby.join")
	join_button.custom_minimum_size = Vector2(0, 60)
	join_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_button.pressed.connect(_on_join)
	join_row.add_child(join_button)
	v.add_child(join_row)


	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(status_label)

	room_box = VBoxContainer.new()
	room_box.add_theme_constant_override("separation", 10)
	room_box.visible = false
	v.add_child(room_box)

	code_label = Label.new()
	code_label.add_theme_font_size_override("font_size", 44)
	code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_box.add_child(code_label)

	seats_label = Label.new()
	seats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seats_label.add_theme_font_size_override("font_size", 26)
	room_box.add_child(seats_label)

	qr_view = QRView.new()
	qr_view.custom_minimum_size = Vector2(260, 260)
	qr_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	room_box.add_child(qr_view)

	var qr_hint := Label.new()
	qr_hint.text = tr("lobby.qr_hint")
	qr_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qr_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room_box.add_child(qr_hint)

	invite_label = Label.new()
	invite_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	invite_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	invite_label.add_theme_font_size_override("font_size", 20)
	room_box.add_child(invite_label)

	var share_row := HBoxContainer.new()
	share_row.alignment = BoxContainer.ALIGNMENT_CENTER
	share_row.add_theme_constant_override("separation", 10)
	room_box.add_child(share_row)
	for spec in [["lobby.copy", "_on_copy_invite"], ["lobby.email", "_on_email_invite"], ["lobby.phone", "_on_phone_invite"]]:
		var share_button := Button.new()
		share_button.text = tr(spec[0])
		share_button.custom_minimum_size = Vector2(150, 52)
		share_button.pressed.connect(Callable(self, spec[1]))
		share_row.add_child(share_button)

	start_button = Button.new()
	start_button.text = tr("lobby.start")
	start_button.custom_minimum_size = Vector2(0, 64)
	start_button.pressed.connect(func() -> void: net.send({"t": "start"}))
	room_box.add_child(start_button)

	var back := Button.new()
	back.text = tr("lobby.back")
	back.custom_minimum_size = Vector2(0, 56)
	back.pressed.connect(func() -> void:
		if net != null:
			net.close()
		get_tree().change_scene_to_file("res://scenes/main.tscn"))
	v.add_child(back)


func _on_create() -> void:
	Session.clear_token()
	_connect_then({"t": "create", "players": 2 + players_option.selected})


func _on_join() -> void:
	var code := code_edit.text.strip_edges()
	if code == "":
		status_label.text = tr("lobby.enter_code")
		return
	Session.clear_token()
	_connect_then({"t": "join", "code": code.to_upper()})


func _connect_then(action: Dictionary) -> void:
	_pending = action
	_queue = _candidates()
	_try_next()


## Every address worth trying, most likely first.
func _candidates() -> Array[String]:
	var typed := server_edit.text.strip_edges()
	if typed != "" and not typed.begins_with("ws://") and not typed.begins_with("wss://"):
		typed = "ws://" + typed
	var list: Array[String] = [typed]
	var prefs := ConfigFile.new()
	if prefs.load("user://prefs.cfg") == OK:
		list.append(str(prefs.get_value("net", "server", "")))
	list.append_array(DEFAULT_SERVERS)
	var out: Array[String] = []
	for url in list:
		if url == "" or out.has(url):
			continue
		# On a phone, localhost is the phone itself.
		if OS.has_feature("mobile") and (url.contains("127.0.0.1") or url.contains("localhost")):
			continue
		out.append(url)
	return out


func _try_next() -> void:
	if _queue.is_empty():
		status_label.text = tr("lobby.disconnected") + " " + tr("lobby.check_server")
		return
	_attempt += 1
	var my := _attempt
	var url: String = _queue.pop_front()
	_server_url = url
	status_label.text = tr("lobby.connecting") + " " + url
	if net != null:
		net.close()
	net = NetClient.new()
	net.opened.connect(func() -> void: _on_open(my))
	net.message.connect(_on_message)
	net.closed.connect(func() -> void: _on_closed(my))
	var err := net.connect_to_url(url)
	if err != OK:
		_try_next()


func _on_open(my: int) -> void:
	if my != _attempt:
		return
	_queue.clear()
	var prefs := ConfigFile.new()
	prefs.load("user://prefs.cfg")
	prefs.set_value("net", "server", _server_url)
	prefs.save("user://prefs.cfg")
	Session.player_name = name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else "Player"
	net.send({"t": "hello", "name": Session.player_name})
	if _pending.is_empty() and Session.load_token() != "":
		status_label.text = tr("lobby.reconnecting")
		net.send({"t": "reconnect", "token": Session.reconnect_token})
	else:
		net.send(_pending)


func _on_closed(my: int) -> void:
	if my != _attempt:
		return
	if not _queue.is_empty():
		# This address was unreachable; try the next one.
		_try_next()
		return
	status_label.text = tr("lobby.disconnected") + " " + tr("lobby.check_server")


func _on_message(msg: Dictionary) -> void:
	match msg.get("t", ""):
		"room":
			_room = msg["room"]
			_show_room()
		"state":
			Session.net = net
			Session.last_state = msg["view"]
			get_tree().change_scene_to_file("res://scenes/online_table.tscn")
		"token":
			Session.save_token(str(msg.get("token", "")))
		"reconnected":
			status_label.text = tr("lobby.reconnected")
		"error":
			status_label.text = msg.get("msg", "Error")
			# A stale token: forget it and continue with the requested action.
			if Session.reconnect_token != "":
				Session.clear_token()
				if not _pending.is_empty():
					net.send(_pending)


func _show_room() -> void:
	room_box.visible = true
	code_label.text = tr("lobby.room") % str(_room["code"])
	var lines: Array[String] = []
	var seats: Array = _room["seats"]
	for i in seats.size():
		var marker: String = tr("lobby.you") if i == int(_room["you"]) else ""
		var host: String = tr("lobby.host") if i == int(_room["host"]) else ""
		lines.append((tr("lobby.seat") % [i + 1, seats[i]]) + host + marker)
	for i in range(seats.size(), int(_room["max"])):
		lines.append(tr("lobby.waiting") % (i + 1))
	seats_label.text = "\n".join(lines)
	start_button.visible = int(_room["you"]) == int(_room["host"])
	start_button.disabled = seats.size() < RoomManager.MIN_PLAYERS
	status_label.text = tr("lobby.game_running") if bool(_room.get("started", false)) else tr("lobby.share")
	var invite_text := _invite_text()
	invite_label.text = invite_text
	qr_view.set_text(invite_text)


func _invite_text() -> String:
	return tr("lobby.invite_text") % [_server_url, str(_room.get("code", ""))]


func _on_copy_invite() -> void:
	DisplayServer.clipboard_set(_invite_text())
	status_label.text = tr("lobby.copied")


func _on_email_invite() -> void:
	OS.shell_open("mailto:?subject=%s&body=%s" % [
		"Marriage".uri_encode(), _invite_text().uri_encode()])


func _on_phone_invite() -> void:
	OS.shell_open("sms:?body=" + _invite_text().uri_encode())
