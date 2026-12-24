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
static func sign_up(username: String, password: String, confirm := "", email := "") -> String:
	username = _clean(username)
	if username.length() < 3 or username.length() > 16:
		return "auth.err_username"
	if password.length() < 4:
		return "auth.err_password_short"
	if confirm != "" and confirm != password:
		return "auth.err_confirm"
	email = email.strip_edges().to_lower()
	if email == "":
		return "auth.err_email_required"
	if not _valid_email(email):
		return "auth.err_email"
	var cfg := _load()
	if cfg.has_section_key("users", username):
		return "auth.err_exists"
	if _find_by_email(cfg, email) != "":
		return "auth.err_exists"
	var salt := Crypto.new().generate_random_bytes(8).hex_encode()
	cfg.set_value("users", username, {"salt": salt, "hash": _hash(password, salt), "email": email})
	var err := cfg.save(file_path)
	if err != OK:
		return "auth.err_save"
	return ""


static func _valid_email(email: String) -> bool:
	var at := email.find("@")
	return at > 0 and email.find(".", at) > at + 1 and not email.ends_with(".")


static func _find_by_email(cfg: ConfigFile, email: String) -> String:
	if not cfg.has_section("users"):
		return ""
	for username: String in cfg.get_section_keys("users"):
		var record: Dictionary = cfg.get_value("users", username)
		if str(record.get("email", "")) == email:
			return username
	return ""


## Checks the credentials (username or email). Returns "" on success or an
## error key.
static func login(identifier: String, password: String) -> String:
	identifier = identifier.strip_edges().to_lower()
	var cfg := _load()
	var username := identifier
	if identifier.contains("@"):
		username = _find_by_email(cfg, identifier)
		if username == "":
			return "auth.err_no_user"
	if not cfg.has_section_key("users", username):
		return "auth.err_no_user"
	var record: Dictionary = cfg.get_value("users", username)
	if str(record.get("hash", "")) != _hash(password, str(record.get("salt", ""))):
		return "auth.err_password"
	return ""


## The account shown for the current session, if any.
static func display_name(username: String) -> String:
	var cfg := _load()
	if cfg.has_section_key("users", username):
		var record: Dictionary = cfg.get_value("users", username)
		if str(record.get("email", "")) != "":
			return str(record["email"])
	return username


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
