extends Control

## Online table. The server is authoritative: this scene renders state
## snapshots and sends player actions.

var net: NetClient
var view: Dictionary = {}

var opponents_box: HBoxContainer
var tiplu_view: CardView
var tiplu_label: Label
var discard_view: CardView
var discard_count_label: Label
var stock_button: Button
var meld_box: HFlowContainer
var message_label: Label
var hand_view: HandView
var see_button: Button
var declare_button: Button
var discard_button: Button
var rematch_button: Button
var room_label: Label
var results_dialog: AcceptDialog

var _selected_card: Card = null
var _results_shown := false


func _ready() -> void:
	net = Session.net
	_build_ui()
	if net == null:
		message_label.text = "Not connected to a server."
		return
	net.message.connect(_on_message)
	net.closed.connect(_on_closed)
	if not Session.last_state.is_empty():
		_apply_state(Session.last_state)


func _process(_delta: float) -> void:
	if net != null:
		net.poll()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.25, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	margin.add_child(root_box)

	var header := HBoxContainer.new()
	room_label = _make_label("", 24)
	room_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(room_label)
	var leave := _make_button("Leave")
	leave.pressed.connect(_on_leave)
	header.add_child(leave)
	root_box.add_child(header)

	opponents_box = HBoxContainer.new()
	opponents_box.alignment = BoxContainer.ALIGNMENT_CENTER
	opponents_box.add_theme_constant_override("separation", 14)
	root_box.add_child(opponents_box)

	var middle := HBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 36)
	root_box.add_child(middle)

	var tiplu_col := VBoxContainer.new()
	tiplu_view = CardView.new(null, true)
	tiplu_label = _make_label("Tiplu (hidden)", 22)
	tiplu_col.add_child(tiplu_view)
	tiplu_col.add_child(tiplu_label)
	middle.add_child(tiplu_col)

	var discard_col := VBoxContainer.new()
	discard_view = CardView.new()
	discard_view.card_pressed.connect(func(_v: CardView) -> void: _send_action("draw_discard"))
	discard_count_label = _make_label("Discard", 22)
	discard_col.add_child(discard_view)
	discard_col.add_child(discard_count_label)
	middle.add_child(discard_col)

	var stock_col := VBoxContainer.new()
	stock_button = Button.new()
	stock_button.custom_minimum_size = CardView.CARD_SIZE
	stock_button.add_theme_font_size_override("font_size", 26)
	stock_button.pressed.connect(func() -> void: _send_action("draw_stock"))
	stock_col.add_child(stock_button)
	stock_col.add_child(_make_label("Stock (tap to draw)", 22))
	middle.add_child(stock_col)

	message_label = _make_label("", 28)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_box.add_child(message_label)

	root_box.add_child(_make_label("Your melds", 24))
	meld_box = HFlowContainer.new()
	meld_box.custom_minimum_size = Vector2(0, 180)
	meld_box.add_theme_constant_override("h_separation", 6)
	meld_box.add_theme_constant_override("v_separation", 6)
	root_box.add_child(meld_box)

	hand_view = HandView.new()
	hand_view.custom_minimum_size = Vector2(0, 200)
	hand_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hand_view.card_clicked.connect(_on_card_clicked)
	root_box.add_child(hand_view)

	var buttons_row := HBoxContainer.new()
	buttons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons_row.add_theme_constant_override("separation", 12)
	root_box.add_child(buttons_row)

	see_button = _make_button("See maal")
	see_button.pressed.connect(func() -> void: _send_action("see"))
	buttons_row.add_child(see_button)

	declare_button = _make_button("Declare")
	declare_button.pressed.connect(_on_declare)
	buttons_row.add_child(declare_button)

	discard_button = _make_button("Discard selected")
	discard_button.pressed.connect(_on_discard)
	buttons_row.add_child(discard_button)

	rematch_button = _make_button("Rematch")
	rematch_button.visible = false
	rematch_button.pressed.connect(func() -> void: net.send({"t": "rematch"}))
	buttons_row.add_child(rematch_button)

	results_dialog = AcceptDialog.new()
	results_dialog.ok_button_text = "Close"
	add_child(results_dialog)


func _make_label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	return l


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", 24)
	return b


func _on_message(msg: Dictionary) -> void:
	match msg.get("t", ""):
		"state":
			Session.last_state = msg["view"]
			_apply_state(msg["view"])
		"error":
			message_label.text = msg.get("msg", "Error")
		"room":
			if msg["room"].has("code"):
				room_label.text = "Room " + str(msg["room"]["code"])


func _on_closed() -> void:
	message_label.text = "Disconnected from the server."


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _apply_state(v: Dictionary) -> void:
	view = v
	room_label.text = "Room " + str(v.get("code", "")) + " · seat " + str(int(v.get("seat", 0)) + 1)
	var seat := int(v.get("seat", 0))
	var players: Array = v.get("players", [])

	_clear(opponents_box)
	for i in players.size():
		if i == seat:
			continue
		opponents_box.add_child(_opponent_panel(players[i], i == int(v.get("turn", -1))))

	stock_button.text = "STOCK\n%d" % int(v.get("stock", 0))
	if v.get("discard_top") == null:
		discard_view.set_face_down(true)
	else:
		discard_view.set_card(Card.from_dict(v["discard_top"]))
	discard_count_label.text = "Discard (%d)" % int(v.get("discard_count", 0))

	if v.has("tiplu"):
		tiplu_view.set_card(Card.from_dict(v["tiplu"]))
		var t: Card = Card.from_dict(v["tiplu"])
		tiplu_label.text = "Tiplu: %s%s" % [t.rank_name(), ["S", "H", "D", "C"][t.suit]]
	else:
		tiplu_view.set_face_down(true)
		tiplu_label.text = "Tiplu (hidden)"

	_clear(meld_box)
	for m: Array in v.get("melds", []):
		for d: Dictionary in m:
			meld_box.add_child(CardView.new(Card.from_dict(d)))

	var hand: Array = []
	for d: Dictionary in v.get("hand", []):
		hand.append(Card.from_dict(d))
	hand_view.set_cards(hand, _selected_card)
	if _selected_card != null and hand_view.selected_card() == null:
		_selected_card = null

	var over := bool(v.get("over", false))
	var my_turn := int(v.get("turn", -1)) == seat and not over
	if over:
		message_label.text = "Hand over."
		if not _results_shown:
			_show_results(v)
	else:
		if my_turn:
			if int(v.get("phase", 0)) == Game.Phase.DRAW:
				message_label.text = "Your turn: draw from the stock or take the discard."
			else:
				message_label.text = "Your turn: discard a card."
		else:
			message_label.text = "%s is playing..." % players[int(v.get("turn", 0))]["name"]

	see_button.disabled = not bool(v.get("can_see", false))
	declare_button.disabled = not bool(v.get("can_declare", false))
	discard_button.disabled = not (my_turn and int(v.get("phase", 0)) == Game.Phase.ACT and _selected_card != null)
	rematch_button.visible = over and seat == int(v.get("host", 0))


func _opponent_panel(p: Dictionary, is_turn: bool) -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.16, 0.1)
	style.set_corner_radius_all(8)
	style.set_border_width_all(3 if is_turn else 1)
	style.border_color = Color(1.0, 0.8, 0.2) if is_turn else Color(0.3, 0.45, 0.3)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_child(_make_label(str(p["name"]), 24))
	box.add_child(_make_label("%d cards" % int(p["count"]), 22))
	var status := _make_label("SEEN · %d melds" % int(p["melds"]) if bool(p["seen"]) else "not seen", 20)
	status.add_theme_color_override("font_color",
		Color(1.0, 0.85, 0.3) if bool(p["seen"]) else Color(0.7, 0.7, 0.7))
	box.add_child(status)
	panel.add_child(box)
	return panel


func _on_card_clicked(view_card: CardView) -> void:
	_selected_card = view_card.card if view_card.selected else null
	discard_button.disabled = not (
		_selected_card != null
		and int(view.get("turn", -1)) == int(view.get("seat", 0))
		and int(view.get("phase", 0)) == Game.Phase.ACT
		and not bool(view.get("over", false)))


func _send_action(action: String, extra := {}) -> void:
	if net == null:
		return
	var msg := {"t": "action", "a": action}
	msg.merge(extra)
	net.send(msg)


func _on_discard() -> void:
	if _selected_card == null:
		return
	_send_action("discard", {"card": _selected_card.to_dict()})
	_selected_card = null


func _on_declare() -> void:
	if _selected_card == null:
		return
	_send_action("declare", {"card": _selected_card.to_dict()})
	_selected_card = null


func _show_results(v: Dictionary) -> void:
	_results_shown = true
	var winner := int(v.get("winner", 0))
	var players: Array = v.get("players", [])
	var scores: Array = v.get("hand_scores", [])
	var text := "%s went out!\n\n" % players[winner]["name"]
	for i in players.size():
		text += "%s: %+d this hand, %d total\n" % [
			players[i]["name"], int(scores[i]), int(players[i]["score"])]
	results_dialog.dialog_text = text
	results_dialog.popup_centered()


func _on_leave() -> void:
	if net != null:
		net.send({"t": "leave"})
		net.close()
	Session.net = null
	Session.last_state = {}
	get_tree().change_scene_to_file("res://scenes/main.tscn")
