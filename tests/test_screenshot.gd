extends SceneTree

## Renders a scene to a PNG for visual checks (needs a display):
##   ~/bin/godot-bin --path . -s res://tests/test_screenshot.gd -- table

const SCENES := {
	"login": "res://scenes/login.tscn",
	"signup": "res://scenes/login.tscn",
	"menu": "res://scenes/main.tscn",
	"table": "res://scenes/table.tscn",
	"table_seen": "res://scenes/table.tscn",
	"lobby": "res://scenes/lobby.tscn",
	"lobby_room": "res://scenes/lobby.tscn",
	"rules": "res://scenes/rules.tscn",
	"online": "res://scenes/online_table.tscn",
}

var frames := 0
var scene_name := "menu"
var out_path := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		scene_name = args[0]
	out_path = "res://build/screenshot_%s.png" % scene_name
	Session.player_count = 4
	var window_size := Vector2i(540, 960)
	if args.size() > 1:
		var wh := str(args[1]).split("x")
		if wh.size() == 2:
			window_size = Vector2i(int(wh[0]), int(wh[1]))
	DisplayServer.window_set_size(window_size)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	root.add_child(load(SCENES[scene_name]).instantiate())


func _process(_delta: float) -> bool:
	frames += 1
	if scene_name == "signup" and frames == 6:
		var login := root.get_child(root.get_child_count() - 1)
		login._on_switch()
	if scene_name == "lobby_room" and frames == 6:
		var lobby := root.get_child(root.get_child_count() - 1)
		lobby._server_url = "ws://10.0.0.22:9080"
		lobby._room = {"code": "AB7K", "seats": ["Kaji", "Sita"], "max": 4, "started": false, "host": 0, "you": 0}
		lobby._show_room()
	if scene_name == "table" and frames == 6:
		# Give the bots a thrown card so the seat strips are visible.
		var table := root.get_child(root.get_child_count() - 1)
		for i in range(1, table.game.players.size()):
			var pl = table.game.players[i]
			var card: Card = pl.hand.pop_back()
			pl.thrown.append(card)
			pl.last_thrown = card
		table._refresh()
	if scene_name == "table_seen" and frames == 6:
		var table := root.get_child(root.get_child_count() - 1)
		table.game.tiplu = Card.make(7, Card.Suit.HEARTS, 0)
		table.game.maal = Maal.new(table.game.tiplu)
		table.game.players[0].seen = true
		table._refresh()
	if frames == 12:
		var img := root.get_texture().get_image()
		img.save_png(out_path)
		var scene := root.get_child(root.get_child_count() - 1)
		if scene.has_method("_refresh") and scene.get("hand_view") != null:
			print("hand_view pos=%s size=%s" % [scene.hand_view.global_position, scene.hand_view.size])
			print("window size=%s" % root.size)
		print("saved %s %dx%d" % [out_path, img.get_width(), img.get_height()])
		return true
	return false
