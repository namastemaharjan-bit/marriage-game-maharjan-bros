class_name SeatLayer
extends Control

## Arranges opponent panels around the table like seats: left and right of
## the table with the others along the top.

const SPOTS := {
	1: [Vector2(0.5, 0.18)],
	2: [Vector2(0.24, 0.18), Vector2(0.76, 0.18)],
	3: [Vector2(0.16, 0.42), Vector2(0.5, 0.1), Vector2(0.84, 0.42)],
	4: [Vector2(0.14, 0.55), Vector2(0.35, 0.1), Vector2(0.65, 0.1), Vector2(0.86, 0.55)],
}


func _init() -> void:
	custom_minimum_size = Vector2(0, 240)


## Replaces the seats with [param panels] (already-built controls).
func set_panels(panels: Array) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var spots: Array = SPOTS.get(panels.size(), SPOTS[4])
	for i in panels.size():
		var panel: Control = panels[i]
		add_child(panel)
		var spot: Vector2 = spots[i]
		panel.anchor_left = spot.x
		panel.anchor_right = spot.x
		panel.anchor_top = spot.y
		panel.anchor_bottom = spot.y
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_END
