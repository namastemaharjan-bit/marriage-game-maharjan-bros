extends Node

## Autoload "Locale": Nepali is the default UI language; the choice is
## remembered in user://prefs.cfg.

const PREFS := "user://prefs.cfg"
const DEFAULT_LOCALE := "en"


func _ready() -> void:
	var cfg := ConfigFile.new()
	var loc := DEFAULT_LOCALE
	if cfg.load(PREFS) == OK:
		loc = str(cfg.get_value("ui", "locale", DEFAULT_LOCALE))
	TranslationServer.set_locale(loc)


func current() -> String:
	return TranslationServer.get_locale()


func toggle() -> String:
	var next := "en" if current().begins_with("ne") else "ne"
	TranslationServer.set_locale(next)
	var cfg := ConfigFile.new()
	cfg.set_value("ui", "locale", next)
	cfg.save(PREFS)
	return next
