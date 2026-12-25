class_name UpdateChecker
extends RefCounted

## Checks the game server for a newer APK and prompts the user to update.

const CURRENT_VERSION_CODE := 72
const CURRENT_VERSION_NAME := "7.2"

var _http: HTTPRequest
var _parent: Node
var _download_path := ""


## Call from a scene to check for updates. parent is the scene node.
static func check(parent: Node, server_url: String) -> void:
	var checker := UpdateChecker.new()
	checker._parent = parent
	checker._start_check(server_url)


func _start_check(server_url: String) -> void:
	# Derive base URL from ws:// or http:// server URL
	var base := server_url.replace("ws://", "http://").replace("wss://", "https://")
	# Strip trailing path/port info to get host:port
	var http_url := base
	if not http_url.begins_with("http"):
		http_url = "http://" + http_url
	# Ensure we hit the HTTP port (9081), not the WS port (9080)
	if ":" in http_url:
		var parts := http_url.split(":")
		# Replace port with 9081 if it's 9080
		if parts.size() >= 3 and parts[2].begins_with("9080"):
			parts[2] = "9081"
			http_url = ":".join(parts)
	http_url = http_url.trim_suffix("/") + "/version"

	_http = HTTPRequest.new()
	_parent.add_child(_http)
	_http.request_completed.connect(_on_version_response)
	var err := _http.request(http_url)
	if err != OK:
		_cleanup()


func _on_version_response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_cleanup_http()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var json = JSON.parse_string(body.get_string_from_utf8())
	if not (json is Dictionary):
		return
	var remote_code := int(json.get("version_code", 0))
	var remote_name := str(json.get("version_name", ""))
	var download_url := str(json.get("download_url", ""))
	var changelog := str(json.get("changelog", ""))

	if remote_code <= CURRENT_VERSION_CODE:
		return  # Up to date

	# Show update dialog
	_show_update_dialog(remote_name, changelog, download_url)


func _show_update_dialog(version_name: String, changelog: String, download_url: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Update Available"
	dialog.dialog_text = "A new version (%s) is available.\n\n%s\n\nDownload and install now?" % [version_name, changelog]
	dialog.ok_button_text = "Update"
	dialog.add_cancel_button("Later")
	dialog.confirmed.connect(func() -> void:
		_download_update(download_url))
	_parent.add_child(dialog)
	dialog.popup_centered()


func _download_update(url: String) -> void:
	_http = HTTPRequest.new()
	_parent.add_child(_http)
	_http.request_completed.connect(_on_download_complete)
	_http.download_file = OS.get_user_data_dir() + "/update.apk"
	var err := _http.request(url)
	if err != OK:
		_cleanup_http()
		return
	# Show progress
	var progress := AcceptDialog.new()
	progress.title = "Downloading Update"
	progress.dialog_text = "Please wait..."
	_parent.add_child(progress)
	progress.popup_centered()


func _on_download_complete(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_cleanup_http()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var apk_path := OS.get_user_data_dir() + "/update.apk"
	if not FileAccess.file_exists(apk_path):
		return
	# On Android, trigger install
	if OS.get_name() == "Android":
		OS.shell_open("file://" + apk_path)
	else:
		# On desktop, just show path
		var dialog := AcceptDialog.new()
		dialog.title = "Update Downloaded"
		dialog.dialog_text = "Update saved to: %s" % apk_path
		_parent.add_child(dialog)
		dialog.popup_centered()


func _cleanup_http() -> void:
	if _http != null and is_instance_valid(_http):
		_http.queue_free()
	_http = null


func _cleanup() -> void:
	_cleanup_http()
