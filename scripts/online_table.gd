extends Control

## Online table. The server is authoritative: this scene renders state
## snapshots and sends player actions.

var net: NetClient
var view: Dictionary = {}

var opponents_layer: SeatLayer
var tiplu_view: CardView
var tiplu_label: Label
var maal_info_label: Label
var discard_view: CardView
var discard_count_label: Label
var stock_pile: StockPile
var meld_box: HFlowContainer
var message_label: Label
var hand_view: HandView
var see_button: Button
var declare_button: Button
var discard_button: Button
var voice_button: Button
var rematch_button: Button
var room_label: Label
var results_dialog: AcceptDialog
var maal_dialog: AcceptDialog
var voice_chat: VoiceChat

var _selected_card: Card = null
var _results_shown := false
var _maal_shown := false
var _last_hand_size := 0
var _last_discard_count := 0


func _ready() -> void:
	# The card table is the only landscape screen, and it is drawn larger.
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	get_window().content_scale_factor = 1.25
	UiTheme.setup(self)
	net = Session.net
	_build_ui()
	if net == null:
		message_label.text = tr("online.not_connected")
		return
	net.message.connect(_on_message)
	net.closed.connect(_on_closed)
	if not Session.last_state.is_empty():
		_apply_state(Session.last_state)
	voice_chat = VoiceChat.new()
	voice_chat.net = net
	add_child(voice_chat)
	if not voice_chat.ensure_permission():
		message_label.text = tr("voice.permission_denied")


func _process(_delta: float) -> void:
	if net != null:
		net.poll()


func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/carpet.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	# Seats float over the table so they can sit on its sides.
	opponents_layer = SeatLayer.new()
	opponents_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	opponents_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(opponents_layer)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	margin.add_child(root_box)

	var header := HBoxContainer.new()
	room_label = _make_label("", 24)
	room_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(room_label)
	voice_button = _make_button(tr("voice.mic_off"))
	voice_button.pressed.connect(_on_voice)
	header.add_child(voice_button)
	var leave := _make_button(tr("online.leave"))
	leave.pressed.connect(_on_leave)
	header.add_child(leave)
	root_box.add_child(header)


	# A spacer keeps the message, melds and hand at the bottom; the stock,
	# discard and maal are centred over the table separately.
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_box.add_child(spacer)

	var pile_layer := Control.new()
	pile_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	pile_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pile_layer)

	var pile_column := VBoxContainer.new()
	pile_column.add_theme_constant_override("separation", 4)
	pile_layer.add_child(pile_column)
	pile_column.anchor_left = 0.5
	pile_column.anchor_right = 0.5
	# Anchored by the top (grow END): see table.gd — keeps the pile clear
	# of the top opponent's panel when the maal details appear.
	pile_column.anchor_top = 0.22
	pile_column.anchor_bottom = 0.22
	pile_column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pile_column.grow_vertical = Control.GROW_DIRECTION_END

	var middle := HBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 24)
	pile_column.add_child(middle)

	# The maal details get their own line under the pile, never over the text.
	maal_info_label = _make_label("", 20)
	maal_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	maal_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pile_column.add_child(maal_info_label)

	var tiplu_col := VBoxContainer.new()
	tiplu_view = CardView.new(null, true)
	tiplu_label = _make_label(tr("table.tiplu_hidden"), 24)
	maal_info_label = _make_label("", 22)
	maal_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	maal_info_label.custom_minimum_size = Vector2(200, 0)
	tiplu_col.add_child(tiplu_view)
	tiplu_col.add_child(tiplu_label)
	tiplu_col.add_child(maal_info_label)
	middle.add_child(tiplu_col)

	var discard_col := VBoxContainer.new()
	discard_view = CardView.new()
	discard_view.card_pressed.connect(func(_v: CardView) -> void: _send_action("draw_discard"))
	discard_count_label = _make_label("", 24)
	discard_col.add_child(discard_view)
	discard_col.add_child(discard_count_label)
	middle.add_child(discard_col)

	var stock_col := VBoxContainer.new()
	stock_pile = StockPile.new()
	stock_pile.pressed.connect(func() -> void: _send_action("draw_stock"))
	stock_col.add_child(stock_pile)
	stock_col.add_child(_make_label(tr("table.stock_hint"), 24))
	middle.add_child(stock_col)

	# The turn message floats just below the pile, in red.
	message_label = _make_label("", 34)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	pile_layer.add_child(message_label)
	message_label.anchor_left = 0.02
	message_label.anchor_right = 0.98
	message_label.anchor_top = 0.53
	message_label.anchor_bottom = 0.53
	message_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	message_label.grow_vertical = Control.GROW_DIRECTION_END

	root_box.add_child(_make_label(tr("table.your_melds"), 28))
	meld_box = HFlowContainer.new()
	meld_box.custom_minimum_size = Vector2(0, 175)
	meld_box.add_theme_constant_override("h_separation", 6)
	meld_box.add_theme_constant_override("v_separation", 6)
	root_box.add_child(meld_box)

	hand_view = HandView.new()
	hand_view.custom_minimum_size = Vector2(0, 190)
	hand_view.size_flags_vertical = Control.SIZE_FILL
	hand_view.card_clicked.connect(_on_card_clicked)
	hand_view.card_confirmed.connect(_on_card_confirmed)
	hand_view.card_reordered.connect(_on_card_reordered)
	hand_view.card_dropped_outside.connect(_on_card_dropped_outside)
	root_box.add_child(hand_view)

	var buttons_row := HFlowContainer.new()
	buttons_row.alignment = FlowContainer.ALIGNMENT_CENTER
	buttons_row.add_theme_constant_override("h_separation", 12)
	buttons_row.add_theme_constant_override("v_separation", 8)
	root_box.add_child(buttons_row)

	see_button = _make_button(tr("table.see"))
	see_button.pressed.connect(func() -> void: _send_action("see"))
	buttons_row.add_child(see_button)

	declare_button = _make_button(tr("table.declare"))
	declare_button.pressed.connect(_on_declare)
	buttons_row.add_child(declare_button)

	discard_button = _make_button(tr("table.discard_selected"))
	discard_button.pressed.connect(_on_discard)
	buttons_row.add_child(discard_button)

	var sort_button := _make_button(tr("table.sort"))
	sort_button.pressed.connect(_on_sort)
	buttons_row.add_child(sort_button)

	rematch_button = _make_button("+ " + tr("online.rematch"))
	rematch_button.visible = false
	rematch_button.pressed.connect(func() -> void: net.send({"t": "rematch"}))
	buttons_row.add_child(rematch_button)

	results_dialog = AcceptDialog.new()
	results_dialog.ok_button_text = tr("online.close")
	add_child(results_dialog)

	maal_dialog = AcceptDialog.new()
	maal_dialog.exclusive = false
	add_child(maal_dialog)


func _make_label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size + 6)
	# Outline so text stays readable on the carpet.
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02, 0.9))
	return l


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 72)
	return b


func _on_message(msg: Dictionary) -> void:
	match msg.get("t", ""):
		"state":
			Session.last_state = msg["view"]
			_apply_state(msg["view"])
		"error":
			message_label.text = msg.get("msg", "Error")
		"voice":
			if voice_chat != null:
				voice_chat.play_pcm(Marshalls.base64_to_raw(str(msg.get("data", ""))))
		"room":
			if msg["room"].has("code"):
				room_label.text = tr("online.room_seat") % [str(msg["room"]["code"]), int(msg["room"].get("you", 0)) + 1]


func _on_closed() -> void:
	message_label.text = tr("online.closed")


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _apply_state(v: Dictionary) -> void:
	view = v
	room_label.text = tr("online.room_seat") % [str(v.get("code", "")), int(v.get("seat", 0)) + 1]
	var seat := int(v.get("seat", 0))
	var players: Array = v.get("players", [])

	# Sound cues from state changes.
	var hand_size: int = (v.get("hand", []) as Array).size()
	var discard_count := int(v.get("discard_count", 0))
	if _last_hand_size > 0 and hand_size > _last_hand_size:
		Audio.play("draw")
	elif _last_discard_count > 0 and discard_count > _last_discard_count:
		Audio.play("discard")
	_last_hand_size = hand_size
	_last_discard_count = discard_count

	var panels: Array = []
	var opponent_count := players.size() - 1
	for i in players.size():
		if i == seat:
			continue
		var panel_index := panels.size()
		var top_seat := opponent_count == 1 or (panel_index > 0 and panel_index < opponent_count - 1)
		panels.append(_opponent_panel(players[i], i == int(v.get("turn", -1)), top_seat))
	opponents_layer.set_panels(panels)

	stock_pile.set_count(int(v.get("stock", 0)))
	if v.get("discard_top") == null:
		discard_view.set_face_down(true)
	else:
		discard_view.set_card(Card.from_dict(v["discard_top"]))
	discard_count_label.text = tr("table.discard") % discard_count

	if v.has("tiplu"):
		tiplu_view.set_card(Card.from_dict(v["tiplu"]))
		var t: Card = Card.from_dict(v["tiplu"])
		tiplu_label.text = tr("table.tiplu") % ("%s%s" % [t.rank_name(), Card.SUIT_SYMBOLS[t.suit]])
		var maal := Maal.new(t)
		maal_info_label.text = tr("table.maal_info") % [
			"%s%s" % [Card.RANK_NAMES[maal.poplu_rank() - 1], Card.SUIT_SYMBOLS[t.suit]],
			"%s%s" % [Card.RANK_NAMES[maal.jhiplu_rank() - 1], Card.SUIT_SYMBOLS[t.suit]],
			"%s%s" % [Card.RANK_NAMES[t.rank - 1], Card.SUIT_SYMBOLS[maal.alter_suit()]],
		]
		if not _maal_shown:
			_maal_shown = true
			_show_maal_dialog(t, maal)
	else:
		tiplu_view.set_face_down(true)
		tiplu_label.text = tr("table.tiplu_hidden")
		maal_info_label.text = ""
		_maal_shown = false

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
		message_label.text = tr("table.hand_over")
		if not _results_shown:
			Audio.play("win")
			_show_results(v)
	else:
		if my_turn:
			if int(v.get("phase", 0)) == Game.Phase.DRAW:
				message_label.text = tr("table.turn_draw")
			else:
				message_label.text = tr("table.turn_discard")
		else:
			message_label.text = tr("online.playing") % players[int(v.get("turn", 0))]["name"]

	see_button.disabled = not bool(v.get("can_see", false))
	declare_button.disabled = not bool(v.get("can_declare", false))
	discard_button.disabled = not (my_turn and int(v.get("phase", 0)) == Game.Phase.ACT and _selected_card != null)
	rematch_button.visible = over


func _opponent_panel(p: Dictionary, is_turn: bool, strip_right := false) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(200, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.12, 0.07, 0.92)
	style.set_corner_radius_all(8)
	style.set_border_width_all(3 if is_turn else 1)
	style.border_color = Color(1.0, 0.8, 0.2) if is_turn else Color(0.3, 0.45, 0.3)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	var name_label := _make_label(str(p["name"]), 24)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(name_label)
	box.add_child(_make_label(tr("table.cards") % int(p["count"]), 22))
	var status := _make_label(
		tr("table.seen_melds") % int(p["melds"]) if bool(p["seen"]) else tr("table.not_seen"), 20)
	status.add_theme_color_override("font_color",
		Color(1.0, 0.85, 0.3) if bool(p["seen"]) else Color(0.7, 0.7, 0.7))
	box.add_child(status)
	box.add_child(_make_label(tr("table.player_points") % int(p.get("score", 0)), 18))
	panel.add_child(box)
	var thrown_cards: Array = p.get("thrown", [])
	if thrown_cards.is_empty():
		return panel
	if strip_right:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.add_child(panel)
		var side := VBoxContainer.new()
		side.add_theme_constant_override("separation", 2)
		for d: Dictionary in thrown_cards:
			side.add_child(CardView.mini(Card.from_dict(d)))
		row.add_child(side)
		return row
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 2)
	for d: Dictionary in thrown_cards:
		strip.add_child(CardView.mini(Card.from_dict(d)))
	column.add_child(strip)
	column.add_child(panel)
	return column

func _on_card_clicked(view_card: CardView) -> void:
	_selected_card = view_card.card if view_card.selected else null
	Audio.play("tap", 1.4, -8.0)
	discard_button.disabled = not (
		_selected_card != null
		and int(view.get("turn", -1)) == int(view.get("seat", 0))
		and int(view.get("phase", 0)) == Game.Phase.ACT
		and not bool(view.get("over", false)))


## Tapping the selected card again discards it straight away.
func _on_card_confirmed(view_card: CardView) -> void:
	if view_card.card == null:
		return
	if int(view.get("turn", -1)) != int(view.get("seat", 0)) \
			or int(view.get("phase", 0)) != Game.Phase.ACT or bool(view.get("over", false)):
		return
	_selected_card = view_card.card
	_on_discard()


## Reordering is local: the server keeps the hand order.
func _on_card_reordered(from_index: int, to_index: int) -> void:
	var hand: Array = view.get("hand", [])
	if from_index < 0 or from_index >= hand.size():
		return
	var card = hand[from_index]
	hand.remove_at(from_index)
	hand.insert(clampi(to_index, 0, hand.size()), card)
	var cards: Array = []
	for d: Dictionary in hand:
		cards.append(Card.from_dict(d))
	hand_view.set_cards(cards)


## Sorts the hand locally by suit and rank.
func _on_sort() -> void:
	var cards: Array = []
	for d: Dictionary in view.get("hand", []):
		cards.append(Card.from_dict(d))
	cards.sort_custom(func(a: Card, b: Card) -> bool:
		if a.suit != b.suit:
			return a.suit < b.suit
		if a.rank != b.rank:
			return a.rank < b.rank
		return a.copy < b.copy)
	var sorted_dicts: Array = []
	var display: Array = []
	for c: Card in cards:
		sorted_dicts.append(c.to_dict())
		display.append(c)
	view["hand"] = sorted_dicts
	hand_view.set_cards(display, _selected_card)
	Audio.play("tap")


## Dragging a card onto the discard pile throws it; anywhere else puts it
## back in its hand row.
func _on_card_dropped_outside(view_card: CardView, at: Vector2) -> void:
	if view_card.card == null:
		return
	var my_turn := int(view.get("turn", -1)) == int(view.get("seat", 0)) \
		and int(view.get("phase", 0)) == Game.Phase.ACT and not bool(view.get("over", false))
	if my_turn and discard_view.get_global_rect().grow(60).has_point(at):
		_selected_card = view_card.card
		_on_discard()
	else:
		hand_view.clear_free_positions()
		hand_view.layout_cards()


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


func _on_voice() -> void:
	if voice_chat == null:
		return
	if voice_chat.mic_on:
		voice_chat.set_mic(false)
		voice_button.text = tr("voice.mic_off")
	elif voice_chat.set_mic(true):
		voice_button.text = tr("voice.mic_on")
	else:
		message_label.text = tr("voice.permission_denied")


func _show_maal_dialog(t: Card, m: Maal) -> void:
	maal_dialog.title = tr("table.maal_seen")
	maal_dialog.dialog_text = (tr("table.maal_dialog") % [
		"%s%s" % [t.rank_name(), Card.SUIT_SYMBOLS[t.suit]],
		m.wild_cards_list(),
		"%s%s: 3/8/12" % [t.rank_name(), Card.SUIT_SYMBOLS[t.suit]],
		"%s%s: 2/5/10" % [Card.RANK_NAMES[m.poplu_rank() - 1], Card.SUIT_SYMBOLS[t.suit]],
		"%s%s: 2/5/10" % [Card.RANK_NAMES[m.jhiplu_rank() - 1], Card.SUIT_SYMBOLS[t.suit]],
		"%s%s: 5/15/25" % [t.rank_name(), Card.SUIT_SYMBOLS[m.alter_suit()]],
	]).replace("\\n", "\n")
	maal_dialog.popup_centered()


func _show_results(v: Dictionary) -> void:
	_results_shown = true
	var winner := int(v.get("winner", 0))
	var players: Array = v.get("players", [])
	var scores: Array = v.get("hand_scores", [])
	var won_key := "table.won_named" if winner == int(v.get("seat", 0)) and Session.username != "" else "table.went_out"
	var text := tr(won_key) % players[winner]["name"] + "\n\n"
	var breakdown: Array = v.get("breakdown", [])
	var unseen := 0
	for i in players.size():
		if i != winner and not bool(players[i]["seen"]):
			unseen += 1
	for i in players.size():
		var line := "%s: " % players[i]["name"]
		if i < breakdown.size():
			var b: Dictionary = breakdown[i]
			var details: Array[String] = []
			for e: Dictionary in b.get("entries", []):
				var card := Card.from_dict(e["card"])
				details.append("%s%s×%d=%d" % [
					card.rank_name(), Card.SUIT_SYMBOLS[card.suit], int(e["copies"]), int(e["points"])])
			if int(b.get("marriage", 0)) > 0:
				details.append(tr("table.marriage_bonus") % int(b["marriage"]))
			line += (" ".join(details) if not details.is_empty() else "0") \
				+ " → " + (tr("table.maal_points") % int(b.get("total", 0)))
		if i == winner:
			line += " + %s" % (tr("table.bonus_points") % Game.GOING_OUT_BONUS)
			if unseen > 0:
				line += " + %s" % (tr("table.bonus_points") % (Game.UNSEEN_PENALTY * unseen))
		elif not bool(players[i]["seen"]):
			line += " − %s" % (tr("table.penalty_points") % Game.UNSEEN_PENALTY)
		line += " = %+d (%s)" % [int(scores[i]), tr("table.total_points") % int(players[i]["score"])]
		text += line + "\n"
	results_dialog.dialog_text = text
	results_dialog.popup_centered()


func _on_leave() -> void:
	if net != null:
		net.send({"t": "leave"})
		net.close()
	Session.net = null
	Session.last_state = {}
	Session.clear_token()
	get_tree().change_scene_to_file("res://scenes/main.tscn")
