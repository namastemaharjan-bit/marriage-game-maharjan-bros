extends Control

## The offline table: one human (seat 0) against bot players.

var game: Game
var player_count := 4

var opponents_layer: SeatLayer
var stake_label: RichTextLabel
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
var results_dialog: AcceptDialog
var maal_dialog: AcceptDialog
var show_dialog: ConfirmationDialog
var show_chooser: ConfirmationDialog
var show_chooser_box: VBoxContainer
var show_pending: Array = []

var _selected_card: Card = null
var _bots_running := false
var _results_shown := false


func _ready() -> void:
	# The card table is the only landscape screen, and it is drawn larger.
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	get_window().content_scale_factor = 1.25
	UiTheme.setup(self)
	player_count = Session.player_count
	_build_ui()
	_start_game()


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
	var menu_button := Button.new()
	menu_button.text = "‹ " + tr("table.menu")
	menu_button.custom_minimum_size = Vector2(170, 58)
	menu_button.pressed.connect(func() -> void:
		Audio.play("tap")
		get_tree().change_scene_to_file("res://scenes/main.tscn"))
	header.add_child(menu_button)
	# RichText so coin amounts can show a big coin image, not a tiny glyph.
	stake_label = RichTextLabel.new()
	stake_label.bbcode_enabled = true
	stake_label.fit_content = true
	stake_label.scroll_active = false
	stake_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	stake_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stake_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stake_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stake_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stake_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stake_label.add_theme_font_size_override("normal_font_size", 28)
	stake_label.add_theme_font_size_override("bold_font_size", 28)
	stake_label.add_theme_color_override("default_color", Color(0.98, 0.94, 0.88))
	stake_label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02, 0.9))
	stake_label.add_theme_constant_override("outline_size", 6)
	stake_label.add_theme_constant_override("line_separation", 0)
	header.add_child(stake_label)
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
	# Anchored by the top (grow END): the pile cards stay put when the
	# maal details appear below them, instead of the whole pile shifting
	# up into the top opponent's panel.
	pile_column.anchor_top = 0.21
	pile_column.anchor_bottom = 0.21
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
	discard_view.card_pressed.connect(func(_v: CardView) -> void: _on_take_discard())
	discard_count_label = _make_label("", 24)
	discard_col.add_child(discard_view)
	discard_col.add_child(discard_count_label)
	middle.add_child(discard_col)

	var stock_col := VBoxContainer.new()
	stock_pile = StockPile.new()
	stock_pile.pressed.connect(_on_draw)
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
	meld_box.custom_minimum_size = Vector2(0, 90)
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
	see_button.pressed.connect(_on_see_or_show)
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

	results_dialog = AcceptDialog.new()
	results_dialog.confirmed.connect(_on_new_hand)
	add_child(results_dialog)

	maal_dialog = AcceptDialog.new()
	maal_dialog.exclusive = false
	add_child(maal_dialog)

	show_dialog = ConfirmationDialog.new()
	show_dialog.exclusive = false
	show_dialog.title = tr("table.show_option_title")
	show_dialog.confirmed.connect(_on_show_confirmed)
	show_dialog.canceled.connect(_on_show_kept)
	add_child(show_dialog)

	show_chooser = ConfirmationDialog.new()
	show_chooser.exclusive = false
	show_chooser.title = tr("table.show_dialog_title")
	show_chooser.confirmed.connect(_on_show_chooser_confirmed)
	show_chooser_box = VBoxContainer.new()
	show_chooser_box.add_theme_constant_override("separation", 6)
	show_chooser.add_child(show_chooser_box)
	add_child(show_chooser)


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


func _start_game() -> void:
	game = Game.new(player_count)
	if Session.username != "" and Session.player_name != "":
		game.players[0].name = Session.player_name
	for i in range(1, player_count):
		game.players[i].is_bot = true
	_selected_card = null
	_results_shown = false
	Audio.play("shuffle")
	_refresh()
	_run_bots()
	_offer_start_shows()


## Same-rank triples dealt at the start may be shown for points. Bots always
## show theirs; the human is asked.
func _offer_start_shows() -> void:
	if not Game.START_SHOWS_ENABLED:
		return
	for i in range(1, game.players.size()):
		var bot := game.players[i]
		for meld: Array in bot.pending_shows.duplicate():
			game.expose_show(i, meld)
	var human := game.players[0]
	if human.pending_shows.is_empty():
		_refresh()
		return
	var lines: Array[String] = []
	for meld: Array in human.pending_shows:
		var names: Array[String] = []
		for card: Card in meld:
			names.append("%s%s" % [card.rank_name(), Card.SUIT_SYMBOLS[card.suit]])
		lines.append(" ".join(names))
	show_dialog.dialog_text = (tr("table.show_option_text") % "\n".join(lines)).replace("\\n", "\n")
	show_dialog.get_ok_button().text = tr("table.show_ok")
	show_dialog.get_cancel_button().text = tr("table.show_keep")
	show_dialog.popup_centered()


func _on_show_confirmed() -> void:
	for meld: Array in game.players[0].pending_shows.duplicate():
		game.expose_show(0, meld)
	Audio.play("deal")
	_refresh()


func _on_show_kept() -> void:
	game.keep_shows(0)
	_refresh()


func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _refresh() -> void:
	if game == null:
		return
	var panels: Array = []
	for i in range(1, game.players.size()):
		var panel_index := i - 1
		var top_seat := game.players.size() == 2 or (panel_index > 0 and panel_index < game.players.size() - 2)
		panels.append(_opponent_panel(game.players[i], i == game.turn, top_seat))
	opponents_layer.set_panels(panels)

	stock_pile.set_count(game.stock.size())
	var rate_text := tr("table.practice") if Session.coins_per_maal <= 0 \
		else tr("table.stake_line") % Session.coins_per_maal
	var balance := Accounts.get_coins(Session.username) if Session.username != "" else 0
	var stake_text := "%s · %s" % [rate_text, tr("table.your_coins") % balance]
	stake_label.text = stake_text.replace("●", "[img=38x38]res://assets/coin.png[/img]")
	if game.discard.is_empty():
		discard_view.set_face_down(true)
	else:
		discard_view.set_card(game.discard.back())
	discard_count_label.text = tr("table.discard") % game.discard.size()

	var human := game.players[0]
	if human.seen and game.tiplu != null:
		tiplu_view.set_card(game.tiplu)
		tiplu_label.text = tr("table.tiplu") % ("%s%s" % [game.tiplu.rank_name(), Card.SUIT_SYMBOLS[game.tiplu.suit]])
		var t := game.tiplu
		maal_info_label.text = tr("table.maal_info") % [
			"%s%s" % [Card.RANK_NAMES[game.maal.poplu_rank() - 1], Card.SUIT_SYMBOLS[t.suit]],
			"%s%s" % [Card.RANK_NAMES[game.maal.jhiplu_rank() - 1], Card.SUIT_SYMBOLS[t.suit]],
			"%s%s" % [Card.RANK_NAMES[t.rank - 1], Card.SUIT_SYMBOLS[game.maal.alter_suit()]],
		]
	else:
		tiplu_view.set_face_down(true)
		tiplu_label.text = tr("table.tiplu_hidden")
		maal_info_label.text = ""

	_clear(meld_box)
	for m: Array in human.melds:
		for card: Card in m:
			meld_box.add_child(CardView.new(card))
	meld_box.visible = not human.melds.is_empty()

	hand_view.set_cards(human.hand, _selected_card)
	if _selected_card != null and hand_view.selected_card() == null:
		_selected_card = null

	if game.is_over():
		message_label.text = tr("table.hand_over")
		_update_buttons()
		if not _results_shown:
			_show_results()
		return
	var p := game.current()
	if p == human:
		if game.phase == Game.Phase.DRAW:
			message_label.text = tr("table.turn_draw")
		else:
			message_label.text = tr("table.turn_discard")
		if not human.seen:
			var needed := game.pure_melds_needed(human)
			if needed == 0:
				message_label.text += "\n" + tr("table.see_hint")
			elif not MeldFinder.find_pure_melds(human.hand, 1).is_empty():
				message_label.text += "\n" + tr("table.need_more") % needed
	else:
		message_label.text = tr("table.thinking") % p.name
	_update_buttons()


func _opponent_panel(p: Player, is_turn: bool, strip_right := false) -> Control:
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

	var v := VBoxContainer.new()
	var name_label := _make_label(p.name, 24)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(name_label)
	v.add_child(_make_label(tr("table.cards") % p.hand.size(), 22))
	var status: Label
	if p.seen:
		status = _make_label(tr("table.seen_melds") % p.melds.size(), 20)
		status.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	elif p.melds.size() > 0:
		status = _make_label(tr("table.shown_melds") % p.melds.size(), 20)
		status.add_theme_color_override("font_color", Color(0.75, 0.85, 0.75))
	else:
		status = _make_label(tr("table.not_seen"), 20)
		status.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	v.add_child(status)
	panel.add_child(v)
	if p.thrown.is_empty():
		return panel
	# Side seats keep their throw above the panel; top seats get it on the right.
	if strip_right:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.add_child(panel)
		var side := VBoxContainer.new()
		side.add_theme_constant_override("separation", 2)
		for card: Card in p.thrown:
			side.add_child(CardView.mini(card))
		row.add_child(side)
		return row
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 2)
	for card: Card in p.thrown:
		strip.add_child(CardView.mini(card))
	column.add_child(strip)
	column.add_child(panel)
	return column

func _update_buttons() -> void:
	var human := game.players[0]
	var my_turn := not game.is_over() and game.current() == human
	var on_turn := my_turn and (game.phase == Game.Phase.DRAW or game.phase == Game.Phase.ACT)
	var has_pure := not MeldFinder.find_pure_melds(human.hand, 1).is_empty()
	# After the maal is seen the button only lays down more melds.
	see_button.text = tr("table.show") if human.seen else tr("table.see")
	see_button.disabled = not (on_turn and (game.can_see(human) or has_pure))
	declare_button.disabled = not (my_turn and game.can_declare(human))
	discard_button.disabled = not (my_turn and game.phase == Game.Phase.ACT and _selected_card != null)


## Sees the maal when three pure melds are there, otherwise lets the player
## lay down whichever pure melds they have.
func _on_see_or_show() -> void:
	var human := game.players[0]
	if game.is_over() or game.current() != human:
		return
	if game.can_see(human):
		_on_see()
	else:
		_on_show()


## Lets the player pick which pure melds to lay on the table.
func _on_show() -> void:
	var human := game.players[0]
	if game.is_over() or game.current() != human:
		return
	if game.phase != Game.Phase.DRAW and game.phase != Game.Phase.ACT:
		return
	var found := MeldFinder.find_pure_melds(human.hand, Game.PURE_MELDS_TO_SEE)
	if found.is_empty():
		message_label.text = tr("table.no_pure")
		return
	show_pending = found
	for child in show_chooser_box.get_children():
		show_chooser_box.remove_child(child)
		child.queue_free()
	for i in found.size():
		var names: Array[String] = []
		for card: Card in found[i]:
			names.append("%s%s" % [card.rank_name(), Card.SUIT_SYMBOLS[card.suit]])
		var cb := CheckBox.new()
		cb.text = " ".join(names)
		cb.button_pressed = true
		cb.set_meta("meld_index", i)
		show_chooser_box.add_child(cb)
	show_chooser.popup_centered()


func _on_show_chooser_confirmed() -> void:
	var selected: Array = []
	for child in show_chooser_box.get_children():
		if child is CheckBox and child.button_pressed:
			selected.append(show_pending[int(child.get_meta("meld_index"))])
	if selected.is_empty():
		return
	if game.show_pure_melds(selected):
		Audio.play("deal")
		var human := game.players[0]
		if not human.seen and game.pure_melds_needed(human) == 0:
			if game.see_maal([]):
				Audio.play("see")
				_show_maal_dialog()
		_refresh()


func _on_card_clicked(view: CardView) -> void:
	_selected_card = view.card if view.selected else null
	Audio.play("tap", 1.4, -8.0)
	_update_buttons()


## Tapping the selected card again discards it straight away.
func _on_card_confirmed(view: CardView) -> void:
	if view.card == null:
		return
	if game.is_over() or game.current() != game.players[0] or game.phase != Game.Phase.ACT:
		return
	_selected_card = view.card
	_on_discard()


## Dropping a card between the others puts it there, keeping the row aligned.
func _on_card_reordered(from_index: int, to_index: int) -> void:
	var hand := game.players[0].hand
	if from_index < 0 or from_index >= hand.size():
		return
	var card := hand[from_index]
	hand.remove_at(from_index)
	hand.insert(clampi(to_index, 0, hand.size()), card)
	Audio.play("tap", 1.2, -10.0)
	_refresh()


## Dragging a card onto the discard pile throws it; anywhere else puts it
## back in its hand row.
func _on_card_dropped_outside(view: CardView, at: Vector2) -> void:
	if view.card == null or game.is_over():
		return
	if game.current() == game.players[0] and game.phase == Game.Phase.ACT \
			and discard_view.get_global_rect().grow(60).has_point(at):
		_selected_card = view.card
		_on_discard()
	else:
		hand_view.clear_free_positions()
		hand_view.layout_cards()


func _on_draw() -> void:
	if game.is_over() or game.current() != game.players[0] or game.phase != Game.Phase.DRAW:
		return
	game.draw_stock()
	Audio.play("draw")
	_refresh()


func _on_take_discard() -> void:
	if game.is_over() or game.current() != game.players[0] or game.phase != Game.Phase.DRAW:
		return
	if not game.can_take_discard():
		message_label.text = tr("table.cannot_take")
		return
	game.draw_discard()
	Audio.play("draw", 1.1)
	_refresh()


func _on_discard() -> void:
	if _selected_card == null:
		return
	if game.is_over() or game.current() != game.players[0] or game.phase != Game.Phase.ACT:
		return
	if game.discard_card(_selected_card):
		_selected_card = null
		Audio.play("discard")
		_refresh()
		_run_bots()


func _on_sort() -> void:
	game.players[0].sort_hand()
	hand_view.clear_free_positions()
	Audio.play("tap")
	_refresh()


func _on_see() -> void:
	var human := game.players[0]
	if not game.can_see(human):
		return
	var needed := game.pure_melds_needed(human)
	var pure := MeldFinder.find_pure_melds(human.hand, needed)
	if game.see_maal(pure):
		Audio.play("see")
		_refresh()
		_show_maal_dialog()


## Explains the tiplu and which cards are now wild and worth points.
func _show_maal_dialog() -> void:
	if game.tiplu == null or game.maal == null:
		return
	var t := game.tiplu
	var m := game.maal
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


func _on_declare() -> void:
	var human := game.players[0]
	if not game.can_declare(human):
		return
	var order: Array[int] = []
	if _selected_card != null:
		var idx := _hand_index(human.hand, _selected_card)
		if idx >= 0:
			order.append(idx)
	for i in human.hand.size():
		if not order.has(i):
			order.append(i)
	for i: int in order:
		var rest: Array = human.hand.duplicate()
		rest.remove_at(i)
		if MeldFinder.can_partition(rest, game.maal):
			game.declare(i)
			Audio.play("win")
			_refresh()
			return


func _hand_index(hand: Array[Card], card: Card) -> int:
	for i in hand.size():
		if hand[i].same_card(card):
			return i
	return -1


func _run_bots() -> void:
	if _bots_running:
		return
	_bots_running = true
	while not game.is_over() and game.current().is_bot:
		await get_tree().create_timer(0.6).timeout
		var was_draw := game.phase == Game.Phase.DRAW
		BotAI.take_turn(game, Session.bot_difficulty as BotAI.Difficulty)
		Audio.play("draw" if was_draw else "discard", 0.9, -10.0)
		if game.is_over():
			Audio.play("win")
		_refresh()
	_bots_running = false


func _show_results() -> void:
	_results_shown = true
	var won_key := "table.won_named" if game.winner == 0 and Session.username != "" else "table.went_out"
	var text := tr(won_key) % game.players[game.winner].name + "\n\n"
	if game.winner == 0 and Session.username != "" and Session.coins_per_maal > 0:
		var maal_total := int(game.maal_breakdown(game.players[0])["total"]) + game.players[0].bonus_points
		var reward := Game.win_coins(maal_total, Session.coins_per_maal)
		var balance := Accounts.add_coins(Session.username, reward)
		text += tr("table.coins_won") % [reward, balance] + "\n"
		text += tr("table.coins_breakdown") % [Game.WIN_BASE_COINS, maal_total, Session.coins_per_maal] + "\n\n"
	elif Session.username != "" and Session.coins_per_maal > 0:
		var my_maal := int(game.maal_breakdown(game.players[0])["total"]) + game.players[0].bonus_points
		var loss := Game.loss_coins(my_maal, Session.coins_per_maal)
		var balance := Accounts.add_coins(Session.username, -loss)
		text += tr("table.coins_lost") % [loss, balance] + "\n"
		text += tr("table.coins_breakdown") % [Game.LOSS_BASE_COINS, my_maal, Session.coins_per_maal] + "\n\n"
	text += _calculation_text()
	results_dialog.dialog_text = text
	results_dialog.ok_button_text = tr("table.new_hand")
	results_dialog.popup_centered()


## Per-player maal calculation for the end-of-hand box.
func _calculation_text() -> String:
	var lines: Array[String] = []
	var unseen := 0
	for i in game.players.size():
		if i != game.winner and not game.players[i].seen:
			unseen += 1
	for i in game.players.size():
		var p := game.players[i]
		var b := game.maal_breakdown(p)
		var details: Array[String] = []
		for e in b["entries"]:
			var card: Card = e["card"]
			details.append("%s%s×%d=%d" % [
				card.rank_name(), Card.SUIT_SYMBOLS[card.suit], e["copies"], e["points"]])
		if int(b["marriage"]) > 0:
			details.append(tr("table.marriage_bonus") % int(b["marriage"]))
		var line := "%s: %s → %s" % [
			p.name,
			" ".join(details) if not details.is_empty() else "0",
			tr("table.maal_points") % int(b["total"])]
		if i == game.winner:
			line += " + %s" % (tr("table.bonus_points") % Game.GOING_OUT_BONUS)
			if unseen > 0:
				line += " + %s" % (tr("table.bonus_points") % (Game.UNSEEN_PENALTY * unseen))
		elif not p.seen:
			line += " − %s" % (tr("table.penalty_points") % Game.UNSEEN_PENALTY)
		line += " = %+d (%s)" % [game.hand_scores[i], tr("table.total_points") % p.score]
		lines.append(line)
	return "\n".join(lines)


func _on_new_hand() -> void:
	_start_game()
