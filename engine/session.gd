class_name Session
extends RefCounted

## Tiny shared state between scenes.

static var player_count := 4
static var player_name := "Player"
static var username := ""
static var net: NetClient = null
static var last_state: Dictionary = {}
static var reconnect_token := ""
## BotAI.Difficulty value for offline games.
static var bot_difficulty := 1
## Selected माल-to-सिक्का exchange rate (0 = practice, no coins).
static var coins_per_maal := 2
## Overlay the traditional Nepali card names (एक्का, दुक्का, ...) on the cards.
static var nepali_ranks := true


const SESSION_FILE := "user://session.cfg"


static func save_token(token: String) -> void:
	reconnect_token = token
	var cfg := ConfigFile.new()
	cfg.set_value("session", "token", token)
	cfg.save(SESSION_FILE)


static func load_token() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_FILE) == OK:
		reconnect_token = str(cfg.get_value("session", "token", ""))
	return reconnect_token


static func clear_token() -> void:
	reconnect_token = ""
	var cfg := ConfigFile.new()
	cfg.save(SESSION_FILE)

## Server addresses tried in order when the typed one does not answer.
const DEFAULT_SERVERS := ["ws://10.0.0.22:9080", "ws://100.92.33.8:9080"]
