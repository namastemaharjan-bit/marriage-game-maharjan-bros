class_name Mailer
extends RefCounted

## Minimal SMTP client (plain or implicit TLS), enough to send the
## activation code. Settings come from smtp.cfg (git-ignored):
##   [smtp]
##   host="smtp.gmail.com"
##   port=465
##   tls=true
##   user="you@gmail.com"
##   pass="app password"
##   from="you@gmail.com"

const CFG_PATH := "res://smtp.cfg"
const TIMEOUT_MS := 15000

var _settings: Dictionary
var _peer: StreamPeer
var _buffer := ""
var _deadline := 0


func _init(settings: Dictionary) -> void:
	_settings = settings


static func load_settings() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) != OK:
		return {}
	return {
		"host": str(cfg.get_value("smtp", "host", "")),
		"port": int(cfg.get_value("smtp", "port", 465)),
		"tls": bool(cfg.get_value("smtp", "tls", true)),
		"user": str(cfg.get_value("smtp", "user", "")),
		"pass": str(cfg.get_value("smtp", "pass", "")),
		"from": str(cfg.get_value("smtp", "from", "")),
	}


static func is_configured(settings: Dictionary) -> bool:
	return not settings.is_empty() and str(settings.get("host", "")) != "" \
		and str(settings.get("from", "")) != ""


func _connect() -> bool:
	_deadline = Time.get_ticks_msec() + TIMEOUT_MS
	var host := str(_settings["host"])
	var port := int(_settings["port"])
	var tcp := StreamPeerTCP.new()
	if tcp.connect_to_host(host, port) != OK:
		return false
	while true:
		tcp.poll()
		var status := tcp.get_status()
		if status == StreamPeerTCP.STATUS_CONNECTED:
			break
		if status != StreamPeerTCP.STATUS_CONNECTING or Time.get_ticks_msec() > _deadline:
			return false
		OS.delay_msec(5)
	if not bool(_settings.get("tls", true)):
		_peer = tcp
		return true
	var tls := StreamPeerTLS.new()
	if tls.connect_to_stream(tcp, host, TLSOptions.client()) != OK:
		return false
	_peer = tls
	while true:
		tls.poll()
		var tls_status := tls.get_status()
		if tls_status == StreamPeerTLS.STATUS_CONNECTED:
			return true
		if tls_status == StreamPeerTLS.STATUS_ERROR or Time.get_ticks_msec() > _deadline:
			return false
		OS.delay_msec(5)
	return false


func _read_line() -> String:
	while true:
		var idx := _buffer.find("\r\n")
		if idx != -1:
			var line := _buffer.substr(0, idx)
			_buffer = _buffer.substr(idx + 2)
			return line
		_peer.poll()
		var available := _peer.get_available_bytes()
		if available > 0:
			var chunk := _peer.get_partial_data(available)
			_buffer += (chunk[1] as PackedByteArray).get_string_from_utf8()
		elif Time.get_ticks_msec() > _deadline:
			return ""
		else:
			OS.delay_msec(2)
	return ""


## Reads a whole (possibly multi-line) SMTP reply, e.g. "250 ...".
func _read_reply() -> String:
	var code := ""
	while true:
		var line := _read_line()
		if line.length() < 3:
			return ""
		code = line.substr(0, 3)
		if line.length() < 4 or line[3] != "-":
			return (code + " " + line.substr(4)) if line.length() > 4 else code
	return ""


func _send_line(text: String) -> String:
	_peer.put_data((text + "\r\n").to_utf8_buffer())
	return _read_reply()


## Sends the mail. Returns "" on success or a readable error.
func send(to: String, subject: String, body: String) -> String:
	if not is_configured(_settings):
		return "Email is not configured on the server."
	if not _connect():
		return "Could not connect to the mail server."
	if not _read_reply().begins_with("220"):
		return "The mail server refused the connection."
	if not _send_line("EHLO marriage.local").begins_with("250"):
		return "The mail server handshake failed."
	if _send_line("AUTH LOGIN").begins_with("334"):
		if not _send_line(Marshalls.raw_to_base64(str(_settings["user"]).to_utf8_buffer())).begins_with("334"):
			return "The mail login failed."
		if not _send_line(Marshalls.raw_to_base64(str(_settings["pass"]).to_utf8_buffer())).begins_with("235"):
			return "The mail login failed (check the app password)."
	if not _send_line("MAIL FROM:<%s>" % str(_settings["from"])).begins_with("250"):
		return "The mail sender was rejected."
	if not _send_line("RCPT TO:<%s>" % to).begins_with("250"):
		return "The mail recipient was rejected."
	if not _send_line("DATA").begins_with("354"):
		return "The mail server rejected the message."

	var body_b64 := Marshalls.raw_to_base64(body.to_utf8_buffer())
	var wrapped := ""
	for i in range(0, body_b64.length(), 76):
		wrapped += body_b64.substr(i, 76) + "\r\n"
	var message := "From: %s\r\nTo: %s\r\nSubject: %s\r\nMIME-Version: 1.0\r\n" % [
		str(_settings["from"]), to, subject]
	message += "Content-Type: text/plain; charset=utf-8\r\nContent-Transfer-Encoding: base64\r\n\r\n"
	message += wrapped + "."
	if not _send_line(message).begins_with("250"):
		return "The message was not accepted."
	_send_line("QUIT")
	return ""
