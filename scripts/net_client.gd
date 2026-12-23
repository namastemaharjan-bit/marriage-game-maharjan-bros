class_name NetClient
extends RefCounted

## Thin JSON-over-WebSocket client used by the lobby and the online table.

signal opened()
signal message(dict: Dictionary)
signal closed()

var _ws := WebSocketPeer.new()
var _was_open := false
var _was_closed := false


func connect_to_url(url: String) -> Error:
	return _ws.connect_to_url(url)


func poll() -> void:
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _was_open:
				_was_open = true
				opened.emit()
			while _ws.get_available_packet_count() > 0:
				var data = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
				if data is Dictionary:
					message.emit(data)
		WebSocketPeer.STATE_CLOSED:
			if not _was_closed:
				_was_closed = true
				closed.emit()


func send(dict: Dictionary) -> void:
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(dict))


func is_open() -> bool:
	return _ws.get_ready_state() == WebSocketPeer.STATE_OPEN


func close() -> void:
	_ws.close()
