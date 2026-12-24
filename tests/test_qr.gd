extends SceneTree

## Renders QR codes to build/qr_<i>.png for decoding with zbarimg:
##   ~/bin/godot-bin --headless --path . -s res://tests/test_qr.gd
##   zbarimg -q --raw build/qr_*.png

const TEXTS := [
	"hello",
	"Marriage room ABCD ws://10.0.0.22:9080",
	"https://example.com/?room=ABCD&server=100.92.33.8",
]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var scale := 8
	var quiet := 4
	for i in TEXTS.size():
		var qr := QR.encode(TEXTS[i])
		var dim := (qr.size + quiet * 2) * scale
		var img := Image.create(dim, dim, false, Image.FORMAT_RGB8)
		img.fill(Color.WHITE)
		for y in qr.size:
			for x in qr.size:
				if qr.modules[y][x]:
					for dy in scale:
						for dx in scale:
							img.set_pixel((x + quiet) * scale + dx, (y + quiet) * scale + dy, Color.BLACK)
		img.save_png("res://build/qr_%d.png" % i)
		print("EXPECTED_%d: %s (version %d)" % [i, TEXTS[i], qr.version])
	quit(0)
