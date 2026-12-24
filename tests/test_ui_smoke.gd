extends SceneTree

## Headless UI smoke test:
##   ~/bin/godot-bin --headless --path . -s tests/test_ui_smoke.gd

var checks := 0
var failures := 0
var _ran := false


func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: " + label)


## Runs on the first frame, when the tree is live and _ready has fired.
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	Session.player_count = 3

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

	var table_scene: PackedScene = load("res://scenes/table.tscn")
	var table := table_scene.instantiate()
	root.add_child(table)
	check(table.game != null, "table starts a game")
	if table.game != null:
		check(table.game.players.size() == 3, "table uses the selected player count")
		check(table.game.players[1].is_bot, "other seats are bots")

		table._on_draw()
		check(table.game.phase == Game.Phase.ACT, "drawing from the stock works from the UI")
		check(table.hand_view.views.size() == 22, "hand view shows the drawn card")

		var card: Card = table.game.players[0].hand[0]
		table._selected_card = card
		table._on_discard()
		check(table.game.turn == 1, "discarding hands the turn to a bot")

	print("%d checks, %d failures" % [checks, failures])
	return true
