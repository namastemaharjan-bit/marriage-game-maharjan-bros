class_name VoiceChat
extends Node

## Online voice chat: microphone capture, packet sending and playback.
## Audio is sent through the existing WebSocket connection and relayed by
## the server to the other players at the table.

signal mic_changed(on: bool)

const CAPTURE_BUS := "VoiceCapture"
## 50 ms of 16 kHz mono 16-bit audio per packet.
const PACKET_BYTES := Voice.SAMPLE_RATE / 20 * 2

var net: NetClient
var mic_on := false
var speaker_on := true

var _capture: AudioEffectCapture
var _mic_player: AudioStreamPlayer
var _playback_player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _pending := PackedByteArray()


func _ready() -> void:
	_setup_capture()
	_setup_playback()


func _setup_capture() -> void:
	var bus := AudioServer.get_bus_index(CAPTURE_BUS)
	if bus == -1:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, CAPTURE_BUS)
	if AudioServer.get_bus_effect(bus, 0) == null:
		AudioServer.add_bus_effect(bus, AudioEffectCapture.new())
	_capture = AudioServer.get_bus_effect(bus, 0) as AudioEffectCapture
	_mic_player = AudioStreamPlayer.new()
	_mic_player.stream = AudioStreamMicrophone.new()
	_mic_player.bus = CAPTURE_BUS
	add_child(_mic_player)


func _setup_playback() -> void:
	_playback_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = Voice.SAMPLE_RATE
	gen.buffer_length = 0.4
	_playback_player.stream = gen
	add_child(_playback_player)
	_playback_player.play()
	_playback = _playback_player.get_stream_playback() as AudioStreamGeneratorPlayback


## Turns the microphone on or off. On Android it asks for the permission
## first; returns false when the permission is denied.
func set_mic(on: bool) -> bool:
	if on and OS.get_name() == "Android":
		if not OS.request_permission("android.permission.RECORD_AUDIO"):
			return false
	mic_on = on
	if _mic_player != null:
		if on:
			_mic_player.play()
		else:
			_mic_player.stop()
	mic_changed.emit(on)
	return true


## Asks for the microphone permission (Android) before the mic is used.
func ensure_permission() -> bool:
	if OS.get_name() != "Android":
		return true
	return OS.request_permission("android.permission.RECORD_AUDIO")


func toggle_mic() -> bool:
	return set_mic(not mic_on)


func _process(_delta: float) -> void:
	if not mic_on or _capture == null or net == null:
		return
	var available := _capture.get_frames_available()
	if available > 0:
		_pending.append_array(Voice.downsample(_capture.get_buffer(available), AudioServer.get_mix_rate()))
	while _pending.size() >= PACKET_BYTES:
		var packet := _pending.slice(0, PACKET_BYTES)
		_pending = _pending.slice(PACKET_BYTES)
		net.send({"t": "voice", "data": Marshalls.raw_to_base64(packet)})


## Plays a received PCM packet. Late packets are dropped rather than queued,
## so the voice never lags behind the game.
func play_pcm(pcm: PackedByteArray) -> void:
	if not speaker_on or _playback == null or pcm.is_empty():
		return
	var frames := Voice.pcm_to_frames(pcm)
	if frames.size() > _playback.get_frames_available():
		return
	_playback.push_buffer(frames)
