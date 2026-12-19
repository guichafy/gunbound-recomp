extends RefCounted
## Offline desktop accounts. File access and key derivation run off the UI thread.
const Store = preload("res://scripts/json_store.gd")
const ROUNDS := 600000
const INVALID := "ID ou senha incorretos."
const STORAGE := "Não foi possível acessar a conta neste computador."
const DUPLICATE := "Esse ID já existe. Escolha outro."
const ID_HINT := "Use de 3 a 12 letras, números ou _ no ID."
const PASSWORD_HINT := "Use de 8 a 128 caracteres na senha."

var base: String

func _init(directory: String = "user://") -> void:
	base = ProjectSettings.globalize_path(directory)

static func valid_id(id: String) -> bool:
	return id.length() >= 3 and id.length() <= 12 and ("_" + id).is_valid_ascii_identifier()

## PBKDF2-HMAC-SHA256, one 32-byte block (RFC 8018 §5.2).
static func verifier(password: String, salt: PackedByteArray) -> PackedByteArray:
	var crypto := Crypto.new()
	var key := password.to_utf8_buffer()
	var block := salt + PackedByteArray([0, 0, 0, 1])
	var u := crypto.hmac_digest(HashingContext.HASH_SHA256, key, block)
	if u.size() != 32:
		return PackedByteArray()
	var result := u.duplicate()
	for i in range(1, ROUNDS):
		u = crypto.hmac_digest(HashingContext.HASH_SHA256, key, u)
		if u.size() != 32:
			return PackedByteArray()
		for offset in range(0, 32, 8):
			result.encode_s64(offset, result.decode_s64(offset) ^ u.decode_s64(offset))
	return result

func submit(id: String, password: String, create: bool) -> Dictionary:
	if not valid_id(id):
		return {"error": ID_HINT if create else INVALID}
	if password.length() < 8 or password.length() > 128 or password.strip_edges().is_empty():
		return {"error": PASSWORD_HINT if create else INVALID}
	var parent := base.path_join("accounts")
	var directory := parent.path_join("id-" + id.to_lower())
	if create:
		return _register(parent, directory, id, password)
	var record = Store.read_dict(directory.path_join("login.json"))
	if record == null or record.get("version") != 1 or not record.get("id") is String \
			or record.id.to_lower() != id.to_lower() or not valid_id(record.id):
		return {"error": INVALID}
	var salt = record.get("salt")
	var expected = record.get("verifier")
	if not _valid_hex(salt, 32) or not _valid_hex(expected, 64):
		return {"error": INVALID}
	var actual := verifier(password, salt.hex_decode())
	if actual.size() != 32 or not Crypto.new().constant_time_compare(actual, expected.hex_decode()):
		return {"error": INVALID}
	for filename in ["profile.json", "profile-options.json"]:
		var path := directory.path_join(filename)
		if FileAccess.file_exists(path) and Store.read_dict(path) == null:
			return {"error": STORAGE}
	return {"id": record.id, "path": directory.path_join("profile.json")}

static func _valid_hex(value, length: int) -> bool:
	return value is String and value.length() == length and value.is_valid_hex_number() \
		and not value.begins_with("-") and not value.begins_with("+")

func _register(parent: String, directory: String, id: String, password: String) -> Dictionary:
	if DirAccess.dir_exists_absolute(directory):
		return {"error": DUPLICATE}
	var salt := Crypto.new().generate_random_bytes(16)
	if salt.size() != 16:
		return {"error": STORAGE}
	var digest := verifier(password, salt)
	if digest.size() != 32:
		return {"error": STORAGE}
	# Only publish the account once the verifier and any legacy saves are complete.
	var staging := base.path_join("new-" + salt.hex_encode())
	if DirAccess.make_dir_recursive_absolute(parent) != OK or DirAccess.make_dir_absolute(staging) != OK:
		return {"error": STORAGE}
	var record := {"version": 1, "id": id, "salt": salt.hex_encode(), "verifier": digest.hex_encode()}
	var ok := Store.write_atomic(staging.path_join("login.json"), record)
	if ok and DirAccess.get_directories_at(parent).is_empty():
		for filename in ["profile.json", "profile-options.json"]:
			var source := base.path_join(filename)
			if FileAccess.file_exists(source):
				var data = Store.read_dict(source)
				if data == null or not Store.write_atomic(staging.path_join(filename), data):
					ok = false
					break
	if ok and DirAccess.rename_absolute(staging, directory) == OK:
		return {"id": id}
	for filename in DirAccess.get_files_at(staging):
		DirAccess.remove_absolute(staging.path_join(filename))
	DirAccess.remove_absolute(staging)
	return {"error": STORAGE}
