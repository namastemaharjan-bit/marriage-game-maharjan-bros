class_name QRView
extends Control

## Draws a QR code for a short text.

var qr: QR = null


func set_text(text: String) -> void:
	qr = QR.encode(text)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
	if qr == null:
		return
	var quiet := 4
	var total := qr.size + quiet * 2
	var module := floorf(minf(size.x, size.y) / total)
	var offset := (size - Vector2(total, total) * module) / 2.0
	for y in qr.size:
		for x in qr.size:
			if qr.modules[y][x]:
				draw_rect(Rect2(
					offset + Vector2(x + quiet, y + quiet) * module,
					Vector2(module, module)), Color.BLACK)
