extends RefCounted

const DEFAULTS := {"glyphs": "south_a", "volume": 0.5, "bob": 1.0, "fov": 78,
	"sensitivity": 1.0, "invert_y": false, "text_scale": 1.0, "joy_layout": 0}
const RANGES := {"volume": [0.0, 1.0], "bob": [0.0, 1.0], "fov": [65.0, 100.0],
	"sensitivity": [0.3, 2.0], "text_scale": [0.85, 1.4]}


static func path(qa_mode: bool) -> String:
	return "user://qa_settings.json" if qa_mode else "user://settings.json"


static func _read(file_path: String) -> Variant:
	if not FileAccess.file_exists(file_path): return null
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(file_path)) != OK: return null
	return parser.data if parser.data is Dictionary else null


static func load_into(settings: Dictionary, file_path: String) -> void:
	var saved: Variant = _read(file_path)
	if saved == null: saved = _read(file_path + ".previous")
	if saved != null: settings.merge(saved, true)
	for key in DEFAULTS:
		var value: Variant = settings.get(key)
		if key in RANGES:
			if not (value is float or value is int) or not is_finite(float(value)): value = DEFAULTS[key]
			settings[key] = clampf(float(value), RANGES[key][0], RANGES[key][1])
		elif key == "joy_layout":
			if not (value is float or value is int) or not is_finite(float(value)) or float(value) < 0:
				settings[key] = DEFAULTS[key]
		else:
			if typeof(value) != typeof(DEFAULTS[key]): settings[key] = DEFAULTS[key]
	if settings.glyphs not in ["south_a", "south_b"]: settings.glyphs = DEFAULTS.glyphs
	var deadzone: Variant = settings.get("deadzone")
	if deadzone is float or deadzone is int:
		settings.deadzone = clampf(float(deadzone), 0.0, 0.99) if is_finite(float(deadzone)) else 0.18
	else:
		settings.erase("deadzone")
	if not settings.get("last_slot") is String: settings.erase("last_slot")
	for key in ["keys", "joy"]:
		if not settings.get(key) is Dictionary: settings.erase(key)


static func save(settings: Dictionary, file_path: String) -> bool:
	# Keep one verified predecessor. If the current file is unreadable, keep
	# the predecessor that load_into can still use.
	var current: Variant = _read(file_path)
	if current != null and not _publish(current, file_path + ".previous"): return false
	return _publish(settings, file_path)


static func _publish(value: Dictionary, file_path: String) -> bool:
	var staging := file_path + "." + Crypto.new().generate_random_bytes(8).hex_encode() + ".tmp"
	var file := FileAccess.open(staging, FileAccess.WRITE)
	if file == null: return false
	var encoded := JSON.stringify(value)
	file.store_string(encoded)
	file.flush()
	var written := file.get_error() == OK
	file.close()
	if written and FileAccess.get_file_as_string(staging) == encoded and DirAccess.rename_absolute(staging, file_path) == OK:
		return true
	DirAccess.remove_absolute(staging)
	return false
