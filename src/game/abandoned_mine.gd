extends RefCounted

const Generator = preload("res://src/world/generator.gd")
const SurfaceChunks = preload("res://src/game/split_crown.gd")
const ID := "abandoned_mine"
const MINES_FIELD := "abandoned_mines"
const ACTIVE_FIELD := "active_abandoned_mine"
const VERSION := 1
const GUARD_ROOMS := ["pump_a", "pump_b"]
const NAME_STREAM := "abandoned-mine-name-v1"
const NAMES := ["Blackwater", "Briarbank", "Cinderbank", "Coppervein", "Crow’s Cut",
	"Emberdeep", "Foxburrow", "Harrowfell", "Ironbeck", "Mossvein", "Redscar",
	"Rook’s Rest", "Siltstone", "Slagburn", "Slatebrook", "Wren’s Hollow"]
const FORMS := ["Mine", "Adit", "Workings"]


static func key(chunk_x: int, chunk_z: int) -> String:
	return "mine/%d/%d" % [chunk_x, chunk_z]


static func generated_name(layout_seed: String) -> String:
	var name := (Generator.draw(layout_seed, NAME_STREAM, "name") >> 16) % NAMES.size()
	var form := (Generator.draw(layout_seed, NAME_STREAM, "form") >> 16) % FORMS.size()
	return "%s %s" % [NAMES[name], FORMS[form]]


static func active_record(state: Dictionary) -> Dictionary:
	return state.get(MINES_FIELD, {}).get(state.get(ACTIVE_FIELD, ""), {})


static func record(plan: Dictionary, arrival: Vector3) -> Dictionary:
	var point: Vector2 = plan.position
	var trail: Vector2 = plan.trail
	return {
		"version": VERSION, "chunk": plan.chunk.duplicate(),
		"position": [point.x, point.y], "trail": [trail.x, trail.y],
		"return_position": [arrival.x, arrival.y, arrival.z],
		"yaw": plan.yaw, "layout_seed": plan.layout_seed, "name": plan.name,
		"pump_a": false, "pump_b": false, "cache_taken": false, "shortcut_open": false,
	}


static func site(saved: Dictionary, id: String) -> Dictionary:
	return {
		"id": id, "chunk": saved.chunk, "version": int(saved.version),
		"position": Vector2(saved.position[0], saved.position[1]),
		"trail": Vector2(saved.trail[0], saved.trail[1]),
		"yaw": float(saved.yaw), "layout_seed": saved.layout_seed, "name": saved.name,
	}


static func surface_position(saved: Dictionary) -> Vector2:
	return Vector2(saved.chunk[0], saved.chunk[1]) * SurfaceChunks.CHUNK_SIZE \
		+ Vector2(saved.position[0], saved.position[1])


static func pumps_started(saved: Dictionary) -> int:
	return int(saved.pump_a) + int(saved.pump_b)


static func guard_id(site_id: String, room: String) -> String:
	return site_id + "/" + room


static func valid_guard(state: Dictionary, id: String) -> bool:
	var room := id.get_file()
	var site_id := id.get_base_dir()
	var saved: Dictionary = state.get(MINES_FIELD, {}).get(site_id, {})
	# Older mine saves can have a running pump without a combat record.
	return room in GUARD_ROOMS and not saved.is_empty() and id == guard_id(site_id, room) \
		and saved[room] == state.kills.has(id)


static func valid(saved: Variant, id: Variant) -> bool:
	if not saved is Dictionary or not id is String or saved.get("version") != VERSION: return false
	if not _coordinates(saved.get("chunk"), 2, SurfaceChunks.MAX_CHUNK): return false
	for value in saved.chunk:
		if value != floorf(float(value)): return false
	if id != key(int(saved.chunk[0]), int(saved.chunk[1])): return false
	var seed: Variant = saved.get("layout_seed")
	if not seed is String or seed.is_empty() or seed != Generator.canonical_seed(seed): return false
	if saved.get("name") != generated_name(seed) or not _number(saved.get("yaw"), TAU): return false
	if not _coordinates(saved.get("position"), 2, SurfaceChunks.CHUNK_SIZE) \
			or not _coordinates(saved.get("trail"), 2, SurfaceChunks.CHUNK_SIZE) \
			or not _coordinates(saved.get("return_position"), 3, SurfaceChunks.CHUNK_SIZE):
		return false
	for value in saved.position + saved.trail:
		if value < 0.0 or value >= SurfaceChunks.CHUNK_SIZE: return false
	var landing: Array = saved.return_position
	var offset := Vector2(landing[0] - saved.position[0], landing[2] - saved.position[1])
	if offset.length_squared() > 144.0 or absf(landing[1]) > 100.0: return false
	for flag in ["pump_a", "pump_b", "cache_taken", "shortcut_open"]:
		if not saved.get(flag) is bool: return false
	return (not saved.cache_taken and not saved.shortcut_open) or pumps_started(saved) == 2


static func _coordinates(value: Variant, count: int, limit: float) -> bool:
	if not value is Array or value.size() != count: return false
	for coordinate in value:
		if not _number(coordinate, limit): return false
	return true


static func _number(value: Variant, limit: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and absf(float(value)) <= limit
