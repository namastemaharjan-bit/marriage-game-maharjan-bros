extends SceneTree

## Headless UI smoke test:
##   ~/bin/godot-bin --headless --path . -s tests/test_ui_smoke.gd

var checks := 0
var failures := 0
var _ran := false
var _finishing := false
var _finish_at_msec := 0


func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: " + label)


func c(rank: int, suit: int, copy := 0) -> Card:
	return Card.make(rank, suit, copy)


## Runs on the first frame, when the tree is live and _ready has fired.
func _process(_delta: float) -> bool:
	if _finishing:
		# Let queued frees and short sound effects finish before quitting,
		# so exit doesn't report leaked audio playbacks/resources.
		if Time.get_ticks_msec() >= _finish_at_msec:
			var audio := root.get_node_or_null("Audio")
			if audio != null:
				audio.call("stop_all")
			quit(1 if failures > 0 else 0)
			return true
		return false
	if _ran:
		return true
	_ran = true

	Session.player_count = 3
	# Keep the login screen from auto-entering the menu in the test.
	Accounts.session_path = "user://no_session.cfg"
	var login_scene: PackedScene = load("res://scenes/login.tscn")
	var login := login_scene.instantiate()
	root.add_child(login)
	check(login.get_child_count() > 0, "login screen builds its UI")
	login.queue_free()

	var menu_scene: PackedScene = load("res://scenes/main.tscn")
	var menu := menu_scene.instantiate()
	root.add_child(menu)
	check(menu.get_child_count() > 0, "menu builds its UI")
	menu.queue_free()

	var rules_scene: PackedScene = load("res://scenes/rules.tscn")
	var rules := rules_scene.instantiate()
	root.add_child(rules)
	check(rules.get_child_count() > 0, "rules screen builds its UI")
	rules.queue_free()

	var lobby: Node = load("res://scenes/lobby.tscn").instantiate()
	root.add_child(lobby)
	var candidates: Array = lobby._candidates()
	check(candidates.size() >= 2, "the lobby has fallback server addresses")
	check(candidates.has("ws://10.0.0.22:9080"), "the LAN address is tried")
	check(candidates.has("ws://100.92.33.8:9080"), "the Tailscale address is tried")
	lobby.queue_free()

	var table_scene: PackedScene = load("res://scenes/table.tscn")
	var table := table_scene.instantiate()
	root.add_child(table)
	check(table.game != null, "table starts a game")
	if table.game != null:
		check(table.game.players.size() == 3, "table uses the selected player count")
		check(table.game.players[1].is_bot, "other seats are bots")
		check(table.stake_label.text != "", "the stake rate and coin balance are shown")
		check(table.opponents_layer.get_child_count() == 2, "two bot seats are shown")
		if table.opponents_layer.get_child_count() == 2:
			var left_seat: Control = table.opponents_layer.get_child(0)
			var right_seat: Control = table.opponents_layer.get_child(1)
			check(left_seat.anchor_left < 0.5 and right_seat.anchor_left > 0.5,
				"seats sit on both sides of the table")

		table._on_draw()
		check(table.game.phase == Game.Phase.ACT, "drawing from the stock works from the UI")
		check(table.hand_view.views.size() == 22, "hand view shows the drawn card")

		var card: Card = table.game.players[0].hand[0]
		table._selected_card = card
		table._on_discard()
		check(table.game.turn == 1, "discarding hands the turn to a bot")

		# Seeing the maal from the table UI.
		var p: Player = table.game.players[0]
		p.hand.clear()
		for card2: Card in [c(2, 0), c(3, 0), c(4, 0), c(2, 1), c(3, 1), c(4, 1),
				c(2, 2), c(3, 2), c(4, 2), c(9, 0), c(10, 0), c(11, 0), c(5, 3)]:
			p.hand.append(card2)
		table.game.turn = 0
		table.game.phase = Game.Phase.ACT
		table.game.drawn = c(5, 3)
		table._on_see()
		check(p.seen, "seeing lays down three melds")
		check(table.game.tiplu != null, "tiplu is revealed after seeing")
		check(table.maal_info_label.text != "", "maal details are shown")
		check(table.maal_dialog.dialog_text != "", "maal dialog explains the wild cards")
		var tiplu_before: Card = table.game.tiplu
		table._update_buttons()
		check(table.see_button.text == tr("table.show"), "the button becomes 'show' after seeing")
		table._on_see_or_show()
		check(table.game.tiplu == tiplu_before, "the maal cannot be seen twice")

		# The show dialog lets the player pick which melds to lay.
		table._on_show()
		check(table.show_chooser_box.get_child_count() > 0, "the show dialog lists pure melds")
		var melds_before_show: int = p.melds.size()
		table._on_show_chooser_confirmed()
		check(p.melds.size() > melds_before_show, "showing from the dialog lays melds")

		# Start groups can be shown for points.
		p.pending_shows = [[c(6, 1, 0), c(6, 1, 1), c(6, 1, 2)]]
		for card4: Card in p.pending_shows[0]:
			p.hand.append(card4)
		var melds_before_start: int = p.melds.size()
		table._offer_start_shows()
		check(not table.show_dialog.visible, "the start-group option is off")
		table._on_show_confirmed()
		check(p.melds.size() == melds_before_start + 1, "showing a start group still works when asked")
		check(p.bonus_points >= Game.START_SHOW_POINTS, "showing a start group scores")

		# Dragging a card inside the hand places it freely.
		p.hand.clear()
		for card5: Card in [c(2, 0), c(5, 1), c(9, 2), c(13, 3)]:
			p.hand.append(card5)
		table._refresh()
		var hv: HandView = table.hand_view
		hv.size = Vector2(1048, 330)
		hv.position = Vector2(16, 1500)
		hv.layout_cards()
		check(table.stock_pile.count == table.game.stock.size(),
			"the stock pile shows the stock count")
		var first: CardView = hv.views[0]
		var fan_pos := first.position
		var target := Vector2(700, -100)
		hv._on_drag_started(first)
		hv._on_drag_moved(first, target - first.position)
		hv._on_drag_ended(first)
		hv.layout_cards()
		check(not first.position.is_equal_approx(target),
			"a card dropped off the hand is not left floating")
		check(first.position.is_equal_approx(fan_pos),
			"a card dropped off the hand returns to its fan row")

		# Dropping onto another hand card slots into the row instead of floating.
		var second: CardView = hv.views[mini(1, hv.views.size() - 1)]
		hv._on_drag_started(second)
		hv._on_drag_moved(second, first.position - second.position)
		hv._on_drag_ended(second)
		hv.layout_cards()
		check(hv._free_positions.is_empty(), "a hand drop sets no free placement")
		var landed: CardView = hv.views[mini(1, hv.views.size() - 1)]
		check(landed.position.y > 0.0 and landed.position.y <= hv.size.y,
			"a hand drop lands in the hand row")

		# Dropping between the others does not reorder the hand.
		var order_before: Array[String] = []
		for card6: Card in p.hand:
			order_before.append(card6.key())
		var mover: CardView = hv.views[0]
		var onto: CardView = hv.views[2]
		hv._on_drag_started(mover)
		hv._on_drag_moved(mover, onto.position - mover.position)
		hv._on_drag_ended(mover)
		var order_after: Array[String] = []
		for card6: Card in p.hand:
			order_after.append(card6.key())
		check(order_before != order_after, "dropping between cards regroups the hand")

		# A lifted (selected) card still inserts where it is dropped.
		var sel: CardView = hv.views[0]
		sel.set_selected(true)
		hv.layout_cards()
		var moved_key: String = sel.card.key()
		var drop_on: CardView = hv.views[2]
		hv._on_drag_started(sel)
		hv._on_drag_moved(sel, drop_on.position - sel.position)
		hv._on_drag_ended(sel)
		var pos := -1
		for i in p.hand.size():
			if p.hand[i].key() == moved_key:
				pos = i
		check(pos == 1, "a lifted card inserts in the middle (index %d)" % pos)


		# Dropping a card outside the hand is reported to the table.
		var dropped := {"view": null}
		hv.card_dropped_outside.connect(func(v: CardView, _at: Vector2) -> void: dropped["view"] = v)
		var far: CardView = hv.views[0]
		hv._on_drag_started(far)
		hv._on_drag_moved(far, Vector2(0, -500))
		hv._on_drag_ended(far)
		check(dropped["view"] == far, "dropping outside the hand is reported")

		# A card dropped in the middle of the table returns to its hand row.
		var middle_card: CardView = hv.views[0]
		var home := middle_card.position
		var middle_target := Vector2(300, -300)
		hv._on_drag_started(middle_card)
		hv._on_drag_moved(middle_card, middle_target - middle_card.position)
		hv._on_drag_ended(middle_card)
		hv.layout_cards()
		check(not middle_card.position.is_equal_approx(middle_target),
			"a card dropped in the middle of the table does not float there")
		check(middle_card.position.is_equal_approx(home),
			"a card dropped in the middle of the table returns to its hand row")

		# A refresh clears any stale free placement and slots a hand drop.
		hv.place_free(middle_card, middle_target)
		hv._on_drag_started(middle_card)
		hv._on_drag_moved(middle_card, Vector2(100, 200) - middle_card.position)
		hv._on_drag_ended(middle_card)
		check(not hv._free_positions.has(middle_card.card.key()),
			"a card dropped in the hand has no free placement")
		check(middle_card.position.y > 0.0 and middle_card.position.y <= hv.size.y,
			"the card sits in its hand row (y %s)" % middle_card.position.y)

		# Dropping a card on the discard pile throws it.
		table.game.turn = 0
		table.game.phase = Game.Phase.ACT
		var dragged: CardView = hv.views[0]
		var dragged_card: Card = dragged.card
		var discard_centre: Vector2 = table.discard_view.get_global_rect().get_center()
		table._on_card_dropped_outside(dragged, discard_centre)
		check(table.game.discard.back().same_card(dragged_card),
			"dropping a card on the discard pile throws it")

	print("%d checks, %d failures" % [checks, failures])
	_finishing = true
	_finish_at_msec = Time.get_ticks_msec() + 1500
	return false
