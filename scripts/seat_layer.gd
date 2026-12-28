class_name SeatLayer
extends Control

## Arranges opponent panels around the table like seats. It floats over the
## whole table, so seats can sit on the sides as well as along the top.

## Spots are anchor points; panels grow downwards from them. Side seats sit
## higher than before so the (now larger) panels clear the "your melds"
## label at the bottom, and top seats sit above the centre pile.
const SPOTS := {
	1: [Vector2(0.5, 0.04)],
	2: [Vector2(0.09, 0.19), Vector2(0.91, 0.19)],
	3: [Vector2(0.09, 0.19), Vector2(0.5, 0.04), Vector2(0.91, 0.19)],
	4: [Vector2(0.09, 0.20), Vector2(0.32, 0.04), Vector2(0.68, 0.04), Vector2(0.91, 0.20)],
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
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var spot: Vector2 = spots[i]
		panel.anchor_left = spot.x
		panel.anchor_right = spot.x
		panel.anchor_top = spot.y
		panel.anchor_bottom = spot.y
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_END
