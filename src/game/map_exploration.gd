extends RefCounted

const CELL_SIZE := 8.0
const SAMPLE_SIZE := CELL_SIZE / 4.0
const SURFACE_RADIUS := 24.0
const INTERIOR_RADIUS := 9.0
const FIELD := "map_exploration"
const MIN_LOCAL_CELL := -2147483648
const MAX_LOCAL_CELL := 2147483647

var _saved := new_cell_record()
var _revealed: Dictionary = {}
var _cell_origin := PackedInt64Array([0, 0])
var _last_sample: Variant


static func new_cell_record() -> Dictionary:
	var cells: Dictionary[String, bool] = {}
	return cells


static func is_typed_cell_record(cells: Dictionary) -> bool:
	return cells.get_typed_key_builtin() == TYPE_STRING and cells.get_typed_value_builtin() == TYPE_BOOL


static func string_boolean_cells(cells: Dictionary) -> bool:
	if is_typed_cell_record(cells): return true
	for key in cells:
		if not key is String or not cells[key] is bool: return false
	return true


static func cells(world: Node) -> Dictionary:
	var host := _host(world)
	if host == null: return {}
	return host.map_exploration._load_cells(host.session.data, host.exploration_area(), host.exploration_cell_origin())


static func cell_origin(world: Node) -> PackedInt64Array:
	var host := _host(world)
	return host.exploration_cell_origin() if host != null else PackedInt64Array([0, 0])


static func origin(world: Node) -> Vector2:
	var offset := cell_origin(world)
	return Vector2(offset[0], offset[1]) * CELL_SIZE


static func is_revealed(world: Node, world_position: Vector3) -> bool:
	if not world_position.is_finite(): return false
	var cell := (Vector2(world_position.x, world_position.z) / CELL_SIZE).floor()
	if cell.x < MIN_LOCAL_CELL or cell.x > MAX_LOCAL_CELL: return false
	if cell.y < MIN_LOCAL_CELL or cell.y > MAX_LOCAL_CELL: return false
	return cells(world).has(Vector2i(cell))


static func observe(world: Node) -> void:
	var host := _host(world)
	if host == null or not is_instance_valid(host.player): return
	var position: Vector3 = host.player.global_position
	if not position.is_finite(): return
	var point := Vector2(position.x, position.z)
	if host.map_exploration._observe(host.session.data, host.exploration_area(), host.exploration_cell_origin(), point):
		host.session.dirty = true


static func _host(world: Node) -> Node:
	if not is_instance_valid(world) or not "map_exploration" in world or world.session == null: return null
	if "surface_host" in world and is_instance_valid(world.surface_host): return world.surface_host
	return world


func _load_cells(state: Dictionary, area: String, offset: PackedInt64Array) -> Dictionary:
	var areas: Variant = state.get(FIELD)
	var saved: Variant = areas.get(area) if areas is Dictionary else null
	var same_record := (saved is Dictionary and is_same(saved, _saved)) or (saved == null and _saved.is_empty())
	if same_record and offset == _cell_origin: return _revealed
	_saved = saved if saved is Dictionary else new_cell_record()
	if saved is Dictionary and not is_typed_cell_record(_saved) and string_boolean_cells(_saved):
		_saved = new_cell_record()
		_saved.assign(saved)
		areas[area] = _saved
	_revealed = {}
	_cell_origin = offset
	_last_sample = null
	for key in _saved:
		var explored: Variant = _saved[key]
		if not key is String or not explored is bool or not explored: continue
		var parts: PackedStringArray = key.split(",", false, 2)
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			continue
		var x := int(parts[0])
		var z := int(parts[1])
		# Reproject after a rebase without narrowing the persistent cell indices to 32 bits.
		if x < offset[0] + MIN_LOCAL_CELL or x > offset[0] + MAX_LOCAL_CELL: continue
		if z < offset[1] + MIN_LOCAL_CELL or z > offset[1] + MAX_LOCAL_CELL: continue
		_revealed[Vector2i(x - offset[0], z - offset[1])] = true
	return _revealed


func _observe(state: Dictionary, area: String, offset: PackedInt64Array, point: Vector2) -> bool:
	_load_cells(state, area, offset)
	var sample := Vector2i((point / SAMPLE_SIZE).floor())
	if _last_sample is Vector2i and _last_sample == sample: return false
	_last_sample = sample
	var centre := (Vector2(sample) + Vector2.ONE * 0.5) * SAMPLE_SIZE
	var radius := SURFACE_RADIUS if area in ["surface", "hush"] else INTERIOR_RADIUS
	var reach := Vector2.ONE * radius
	var first := Vector2i(((centre - reach) / CELL_SIZE).floor())
	var last := Vector2i(((centre + reach) / CELL_SIZE).floor())
	var changed := false
	for z in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			if _revealed.has(cell): continue
			var cell_centre := (Vector2(cell) + Vector2.ONE * 0.5) * CELL_SIZE
			if cell_centre.distance_squared_to(centre) > radius * radius: continue
			_revealed[cell] = true
			_saved["%d,%d" % [x + offset[0], z + offset[1]]] = true
			changed = true
	if changed:
		if not state.get(FIELD) is Dictionary: state[FIELD] = {}
		state[FIELD][area] = _saved
	return changed
