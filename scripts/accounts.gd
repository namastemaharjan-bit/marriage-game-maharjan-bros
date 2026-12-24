class_name Accounts
extends RefCounted

## Local player accounts. Passwords are stored as salted SHA-256 hashes.
## Errors are returned as translation keys ("" means success).

const FILE := "user://accounts.cfg"
const SESSION_FILE := "user://session_user.cfg"

## Overridable so tests never touch real accounts.
static var file_path := FILE
static var session_path := SESSION_FILE


static func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(file_path)
	return cfg


static func _hash(password: String, salt: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update((salt + password).to_utf8_buffer())
	return ctx.finish().hex_encode()


static func _clean(username: String) -> String:
	return username.strip_edges().to_lower()


## Creates an account. Returns "" on success or an error key.
static func sign_up(username: String, password: String, confirm := "") -> String:
	username = _clean(username)
	if username.length() < 3 or username.length() > 16:
		return "auth.err_username"
	if password.length() < 4:
		return "auth.err_password_short"
	if confirm != "" and confirm != password:
		return "auth.err_confirm"
	var cfg := _load()
	if cfg.has_section_key("users", username):
		return "auth.err_exists"
	var salt := Crypto.new().generate_random_bytes(8).hex_encode()
	cfg.set_value("users", username, {"salt": salt, "hash": _hash(password, salt)})
	var err := cfg.save(file_path)
	if err != OK:
		return "auth.err_save"
	return ""


## Checks the credentials. Returns "" on success or an error key.
static func login(username: String, password: String) -> String:
	username = _clean(username)
	var cfg := _load()
	if not cfg.has_section_key("users", username):
		return "auth.err_no_user"
	var record: Dictionary = cfg.get_value("users", username)
	if str(record.get("hash", "")) != _hash(password, str(record.get("salt", ""))):
		return "auth.err_password"
	return ""


static func remember(username: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("session", "user", _clean(username))
	cfg.save(session_path)


static func remembered() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(session_path) == OK:
		return str(cfg.get_value("session", "user", ""))
	return ""


static func forget() -> void:
	var cfg := ConfigFile.new()
	cfg.save(session_path)
