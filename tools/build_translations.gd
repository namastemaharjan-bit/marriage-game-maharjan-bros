extends SceneTree

## Builds the Translation resources from locale/ui.tsv:
##   ~/bin/godot-bin --headless --path . -s res://tools/build_translations.gd

const SOURCE := "res://locale/ui.tsv"
const LOCALES := ["ne", "en"]


func _initialize() -> void:
	var text := FileAccess.get_file_as_string(SOURCE)
	var translations := {}
	for loc in LOCALES:
		var t := Translation.new()
		t.locale = loc
		translations[loc] = t
	var count := 0
	for line in text.split("\n"):
		if line.strip_edges() == "" or line.begins_with("#"):
			continue
		var parts := line.split("\t")
		if parts.size() != 3:
			printerr("Bad line (need key<TAB>ne<TAB>en): " + line)
			continue
		for i in LOCALES.size():
			translations[LOCALES[i]].add_message(parts[0], parts[i + 1])
		count += 1
	for loc in LOCALES:
		var path := "res://locale/ui.%s.translation" % loc
		var err := ResourceSaver.save(translations[loc], path)
		if err != OK:
			printerr("Could not save " + path)
			quit(1)
			return
	print("Wrote %d messages for locales: %s" % [count, ", ".join(LOCALES)])
	quit(0)
