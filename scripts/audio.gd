extends Node

## Autoload "Audio": pooled sound-effect player.

const SOUNDS := {
	"draw": "res://assets/sounds/draw.wav",
	"discard": "res://assets/sounds/discard.wav",
	"deal": "res://assets/sounds/deal.wav",
	"shuffle": "res://assets/sounds/shuffle.wav",
	"see": "res://assets/sounds/see.wav",
	"win": "res://assets/sounds/win.wav",
	"tap": "res://assets/sounds/tap.wav",
}

var _players: Array[AudioStreamPlayer] = []
var _streams := {}
var _next := 0
var muted := false


func _ready() -> void:
	for key: String in SOUNDS:
		_streams[key] = load(SOUNDS[key])
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)


func stop_all() -> void:
	for p: AudioStreamPlayer in _players:
		p.stop()


func _exit_tree() -> void:
	# Release streams/players so nothing is left holding audio resources
	# (referencing them here keeps exit-time leak warnings away too).
	for p: AudioStreamPlayer in _players:
		p.stop()
		p.stream = null
	_players.clear()
	_streams.clear()


func play(sound: String, pitch := 1.0, volume_db := 0.0) -> void:
	if muted or not _streams.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()
