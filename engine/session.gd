class_name Session
extends RefCounted

## Tiny shared state between scenes.

static var player_count := 4
static var player_name := "Player"
static var net: NetClient = null
static var last_state: Dictionary = {}
