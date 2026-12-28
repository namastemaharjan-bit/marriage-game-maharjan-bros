class_name UpdateChecker
extends RefCounted

## Checks the game server for a newer APK and prompts the user to update.
## The current version comes from AppVersion (single source of truth).

var _http: HTTPRequest
var _parent: Node
var _download_path := ""
var _progress_dialog: AcceptDialog
var _info_dialog: AcceptDialog


## Call from a scene to check for updates. parent is the scene node.
static func check(parent: Node, server_url: String) -> void:
	var checker := UpdateChecker.new()
	checker._parent = parent
	checker._start_check(server_url)


func _version_url(server_url: String) -> String:
	var secure := server_url.begins_with("https://") or server_url.begins_with("wss://")
	var rest := server_url.strip_edges()
	for prefix in ["wss://", "https://", "ws://", "http://"]:
		if rest.begins_with(prefix):
			rest = rest.trim_prefix(prefix)
			break
	var host_port := rest.split("/")[0].strip_edges()
	if host_port == "":
		return ""
	# The version endpoint lives on the HTTP port: 9081 when the game
	# server is on its usual 9080 (other ports are left untouched).
	var segs := host_port.split(":")
	if segs.size() >= 2 and segs[segs.size() - 1] == "9080":
		segs[segs.size() - 1] = "9081"
		host_port = ":".join(segs)
	return ("https://" if secure else "http://") + host_port + "/version"


func _start_check(server_url: String) -> void:
	var http_url := _version_url(server_url)
	if http_url == "":
		return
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

	if remote_code <= AppVersion.VERSION_CODE:
		return  # Up to date

	# Show update dialog
	_show_update_dialog(remote_name, changelog, download_url)


## [param dialog] is deliberately untyped: a freed dialog reference loses
## its type, so a typed parameter would error before the validity check.
## Hiding first releases window exclusivity, so the next dialog can pop
## up in the same frame (queue_free only deletes at end of frame).
func _close_dialog(dialog) -> void:
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()


func _dismiss_info(dialog: AcceptDialog) -> void:
	_close_dialog(dialog)
	if _info_dialog == dialog:
		_info_dialog = null


func _show_message(title: String, text: String) -> void:
	_close_dialog(_info_dialog)
	var dialog := AcceptDialog.new()
	_info_dialog = dialog
	dialog.title = title
	dialog.dialog_text = text
	dialog.confirmed.connect(func() -> void: _dismiss_info(dialog))
	dialog.canceled.connect(func() -> void: _dismiss_info(dialog))
	_parent.add_child(dialog)
	dialog.popup_centered()


func _show_update_dialog(version_name: String, changelog: String, download_url: String) -> void:
	_close_dialog(_info_dialog)
	var dialog := AcceptDialog.new()
	_info_dialog = dialog
	dialog.title = "Update Available"
	dialog.dialog_text = "A new version (%s) is available.\n\n%s\n\nDownload and install now?" % [version_name, changelog]
	dialog.ok_button_text = "Update"
	dialog.add_cancel_button("Later")
	dialog.confirmed.connect(func() -> void:
		_dismiss_info(dialog)
		_download_update(download_url))
	dialog.canceled.connect(func() -> void: _dismiss_info(dialog))
	_parent.add_child(dialog)
	dialog.popup_centered()


func _download_update(url: String) -> void:
	if OS.get_name() == "Android":
		# A file in the app's internal storage can't be opened by other
		# apps (and file:// install intents are blocked), so hand the URL
		# to the browser instead: the APK lands in public Downloads,
		# where Android offers to install it.
		_show_message("Update",
			"Opening the download in your browser.\nWhen it finishes, tap the downloaded APK to install it.")
		OS.shell_open(url)
		return
	_close_dialog(_progress_dialog)
	var progress := AcceptDialog.new()
	_progress_dialog = progress
	progress.title = "Downloading Update"
	progress.dialog_text = "Please wait..."
	progress.ok_button_text = "Cancel"
	progress.confirmed.connect(func() -> void: _cancel_download())
	_parent.add_child(progress)
	progress.popup_centered()
	_download_path = OS.get_user_data_dir() + "/update.apk"
	_http = HTTPRequest.new()
	_parent.add_child(_http)
	_http.request_completed.connect(_on_download_complete)
	_http.download_file = _download_path
	var err := _http.request(url)
	if err != OK:
		_cancel_download()
		_show_message("Update Failed", "The download could not start. Please try again.")


func _cancel_download() -> void:
	_cleanup_http()


func _on_download_complete(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_cleanup_http()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not FileAccess.file_exists(_download_path):
		_show_message("Update Failed",
			"The download failed. Make sure you are still connected to the game server, then try again.")
		return
	_show_message("Update Downloaded", "Update saved to: %s" % _download_path)


func _cleanup_http() -> void:
	_close_dialog(_progress_dialog)
	_progress_dialog = null
	if _http != null and is_instance_valid(_http):
		_http.queue_free()
	_http = null


func _cleanup() -> void:
	_cleanup_http()
