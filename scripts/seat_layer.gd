class_name SeatLayer
extends Control

## Arranges opponent panels around the table like seats. It floats over the
## whole table, so seats can sit on the sides as well as along the top.

const SPOTS := {
	1: [Vector2(0.5, 0.08)],
	2: [Vector2(0.09, 0.26), Vector2(0.91, 0.26)],
	3: [Vector2(0.09, 0.26), Vector2(0.5, 0.06), Vector2(0.91, 0.26)],
	4: [Vector2(0.09, 0.34), Vector2(0.32, 0.06), Vector2(0.68, 0.06), Vector2(0.91, 0.34)],
}


## Replaces the seats with [param panels] (already-built controls).
func set_panels(panels: Array) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var spots: Array = SPOTS.get(panels.size(), SPOTS[4])
	for i in panels.size():
		var panel: Control = panels[i]
		add_child(panel)
		_ignore_input(panel)
		var spot: Vector2 = spots[i]
		panel.anchor_left = spot.x
		panel.anchor_right = spot.x
		panel.anchor_top = spot.y
		panel.anchor_bottom = spot.y
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_END


## Seats are display-only: they must never swallow taps meant for the table.
func _ignore_input(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_input(child)
