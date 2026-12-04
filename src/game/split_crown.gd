extends RefCounted
## Surface positions are relative to a stable 64-bit campaign chunk.

const ID := "split_crown"
const TITLE := "Split Crown"
const LEGACY_VERSION := 1
const VERSION := 2
const CIRCLES_FIELD := "stone_circles"
const ACTIVE_FIELD := "active_stone_circle"
const CHUNK_SIZE := 128.0
const MAX_CHUNK := 1099511627776
const LEGACY_COORDINATE_LIMIT := 8192.0
const Generator = preload("res://src/world/generator.gd")

# Saved names depend on this vocabulary and the dedicated draw stream.
const NAME_STREAM := "stone-circle-name-v1"
const DESCRIPTORS := ["Ashen", "Broken", "Dusk", "Grey", "Lichen", "Mourning",
	"Riven", "Silent", "Slate", "Veiled", "Weathered", "Windworn"]
const FORMS := ["Barrow", "Cairn", "Circle", "Crown", "Stones", "Vault"]


static func generated_name(layout_seed: String) -> String:
	var descriptor := (Generator.draw(layout_seed, NAME_STREAM, "descriptor") >> 16) % DESCRIPTORS.size()
	var form := (Generator.draw(layout_seed, NAME_STREAM, "form") >> 16) % FORMS.size()
	return "%s %s" % [DESCRIPTORS[descriptor], FORMS[form]]


static func site_name(saved: Dictionary) -> String:
	return saved.get("name", TITLE)


static func key(chunk_x: int, chunk_z: int) -> String:
	return "circle/%d/%d" % [chunk_x, chunk_z]


static func active_record(state: Dictionary) -> Dictionary:
	var circles: Dictionary = state.get(CIRCLES_FIELD, {})
	return circles.get(state.get(ACTIVE_FIELD, ""), {})


static func record(site: Dictionary, arrival: Vector3) -> Dictionary:
	var point: Vector2 = site.position
	var trail: Vector2 = site.get("trail", point)
	var saved := {
		"version": site.get("version", VERSION), "chunk": [int(site.chunk[0]), int(site.chunk[1])],
		"position": [point.x, point.y], "trail": [trail.x, trail.y], "yaw": site.yaw, "layout_seed": site.layout_seed,
		"return_position": [arrival.x, arrival.y, arrival.z],
		"practice_open": false, "shortcut_open": false, "ossuary_read": false,
	}
	if saved.version == VERSION:
		saved.name = site.get("name", generated_name(site.layout_seed))
	return saved


static func site(saved: Dictionary, id: String = ID) -> Dictionary:
	if saved.is_empty(): return {}
	return {
		"id": id, "chunk": [int(saved.chunk[0]), int(saved.chunk[1])],
		"version": int(saved.version), "name": site_name(saved),
		"position": Vector2(saved.position[0], saved.position[1]),
		"trail": Vector2(saved.trail[0], saved.trail[1]),
		"yaw": float(saved.yaw), "layout_seed": saved.layout_seed,
	}


static func valid(saved: Variant, id: String = ID) -> bool:
	if not saved is Dictionary: return false
	var chunk: Variant = saved.get("chunk")
	if not _coordinates(chunk, 2, MAX_CHUNK): return false
	for coordinate in chunk:
		if float(coordinate) != floorf(float(coordinate)): return false
	if id != ID and (id != key(int(chunk[0]), int(chunk[1])) or saved.get("version") != VERSION):
		return false
	# Old absolute coordinates are accepted for migration even if their
	# trail happens to connect across several chunks.
	var trail_limit := LEGACY_COORDINATE_LIMIT * 2.0 if id == ID else CHUNK_SIZE * 3.0
	if not _valid_record(saved, trail_limit): return false
	for coordinate in saved.position:
		if float(coordinate) < 0.0 or float(coordinate) >= CHUNK_SIZE: return false
	var return_chunk_x := int(chunk[0]) + floori(float(saved.return_position[0]) / CHUNK_SIZE)
	var return_chunk_z := int(chunk[1]) + floori(float(saved.return_position[2]) / CHUNK_SIZE)
	return absi(return_chunk_x) <= MAX_CHUNK and absi(return_chunk_z) <= MAX_CHUNK


static func valid_legacy(saved: Variant) -> bool:
	return saved is Dictionary and not saved.has("chunk") and _valid_record(saved, LEGACY_COORDINATE_LIMIT)


static func _valid_record(saved: Dictionary, coordinate_limit: float) -> bool:
	var version: Variant = saved.get("version")
	if not _number(version, VERSION) or (version != LEGACY_VERSION and version != VERSION): return false
	var seed: Variant = saved.get("layout_seed")
	if not seed is String or seed.is_empty() or seed != Generator.canonical_seed(seed): return false
	var expected_name := generated_name(seed) if version == VERSION else TITLE
	var name: Variant = saved.get("name", TITLE if version == LEGACY_VERSION else null)
	if not name is String or name != expected_name: return false
	if not _number(saved.get("yaw"), TAU): return false
	if not _coordinates(saved.get("position"), 2, coordinate_limit) \
			or not _coordinates(saved.get("trail"), 2, coordinate_limit) \
			or not _coordinates(saved.get("return_position"), 3, coordinate_limit):
		return false
	var dx := float(saved.return_position[0]) - float(saved.position[0])
	var dz := float(saved.return_position[2]) - float(saved.position[1])
	if dx * dx + dz * dz > 144.0 or absf(saved.return_position[1]) > 100.0: return false
	for flag in ["practice_open", "shortcut_open", "ossuary_read"]:
		if not saved.get(flag) is bool: return false
	return not saved.shortcut_open or saved.practice_open


static func _coordinates(value: Variant, count: int, limit: float) -> bool:
	if not value is Array or value.size() != count: return false
	for coordinate in value:
		if not _number(coordinate, limit): return false
	return true


static func _number(value: Variant, limit: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and absf(float(value)) <= limit
