extends Node3D

const Art := preload("res://src/world/authored_settlement_art.gd")
const CELL := 96
const STRIDE := 8
const SITE_CLEARANCE := 42.0
const OPENING := Rect2(-515, -360, 1450, 686)
const PINE := "Tree_4_A_Color1.gltf"
const ALDER := "Tree_1_C_Color1.gltf"
const SNAG := "Tree_Bare_1_C_Color1.gltf"
const REED := "Grass_2_A_Color1.gltf"
const TUFT := "Grass_1_A_Color1.gltf"
const STONE := "Rock_2_A_Color1.gltf"
const SHRUB := "Bush_1_A_Color1.gltf"

var geography: RefCounted
var _tiles := {}
var _site_points := PackedVector2Array()


func _ready() -> void:
	for landmark: Dictionary in geography.landmarks():
		_site_points.append(landmark.point)


func update_nearby(point: Vector2, immediate: bool = false) -> void:
	var cell := Vector2i((point / CELL).floor())
	var window := Rect2i(cell - Vector2i.ONE, Vector2i(3, 3))
	for key: Vector2i in _tiles.keys():
		if window.has_point(key): continue
		var expired: Node3D = _tiles[key]
		if expired != null:
			remove_child(expired)
			expired.queue_free()
		_tiles.erase(key)
	var order := [cell, cell + Vector2i.LEFT, cell + Vector2i.RIGHT, cell + Vector2i.UP, cell + Vector2i.DOWN,
		cell + Vector2i(-1, -1), cell + Vector2i(-1, 1), cell + Vector2i(1, -1), cell + Vector2i(1, 1)]
	for key: Vector2i in order:
		if _tiles.has(key): continue
		var detail := _build_tile(key)
		_tiles[key] = detail
		if detail != null: add_child(detail)
		if not immediate: break


func _build_tile(key: Vector2i) -> Node3D:
	return _assemble(Vector2(key * CELL), _placements(key))


func _placements(key: Vector2i) -> Dictionary:
	var origin := Vector2(key * CELL)
	if OPENING.encloses(Rect2(origin, Vector2.ONE * CELL)): return {}
	var groups := {}
	var regions := {}
	for z in range(0, CELL, STRIDE):
		for x in range(0, CELL, STRIDE):
			var grid := key * (CELL / STRIDE) + Vector2i(x / STRIDE, z / STRIDE)
			var jitter := Vector2(_fraction(grid, 1), _fraction(grid, 2)) * (STRIDE - 1.0)
			var local := Vector2(x, z) + jitter
			var point := origin + local
			if OPENING.has_point(point) or not geography.bounds().has_point(point): continue
			var region := Vector2i((point / 24.0).floor())
			if not regions.has(region):
				var mid := Vector2(region) * 24.0 + Vector2.ONE * 12.0
				regions[region] = geography.biome_at(mid.x, mid.y)
			var roll := _fraction(grid, 3)
			var kind := _feature(regions[region], point, roll)
			if kind.is_empty() or geography.road_weight(point.x, point.y) > 0.06 or _beside_site(point):
				continue
			var height: float = geography.height_at(point.x, point.y)
			var water: float = geography.water_level(point.x, point.y)
			if height < water - 0.13 or (kind == REED and (water < -10.0 or height - water > 3.8)): continue
			var slope := maxf(absf(height - geography.height_at(point.x + 0.7, point.y)),
				absf(height - geography.height_at(point.x, point.y + 0.7)))
			if slope > 0.48: continue
			var scale_factor := lerpf(0.82, 1.65, _fraction(grid, 4))
			var size := Vector3.ONE * scale_factor
			if kind == REED: size *= Vector3(0.72, 1.64, 0.72)
			if kind == TUFT: size *= Vector3(1.05, 0.81, 1.05)
			var basis := Basis(Vector3.UP, _fraction(grid, 5) * TAU).scaled_local(size)
			if not groups.has(kind): groups[kind] = []
			groups[kind].append(Transform3D(basis, Vector3(local.x, height - 0.08, local.y)))
	return groups


func _feature(biome: String, point: Vector2, roll: float) -> String:
	# Plant only dressing in the authored regions. Vegetation leaves the
	# mapped roads, settlements and discovery placements intact.
	match biome:
		"forest":
			var stand: float = geography.woodland_at(point.x, point.y)
			if roll < lerpf(0.43, 0.92, stand): return PINE if roll <= 0.61 else ALDER
			if roll > 0.95: return SHRUB
		"mire":
			if roll < 0.67: return REED
			if roll > 0.88: return SNAG
		"desert":
			if roll < 0.055: return STONE
			if roll > 0.95: return TUFT
		"plains":
			if roll < 0.24: return TUFT
		"hills", "lake":
			if roll < 0.13: return ALDER
			if roll > 0.89: return SHRUB
		"upland":
			if roll < 0.10: return PINE
			if roll > 0.94: return STONE
	return ""


func _beside_site(point: Vector2) -> bool:
	for site: Vector2 in _site_points:
		if site.distance_squared_to(point) < SITE_CLEARANCE * SITE_CLEARANCE:
			return true
	return false


func _assemble(origin: Vector2, groups: Dictionary) -> Node3D:
	if groups.is_empty(): return null
	var tile := Node3D.new()
	tile.name = "BiomeDressingTile"
	tile.position = Vector3(origin.x, 0, origin.y)
	for kind: String in groups:
		var transforms: Array = groups[kind]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = Art.nature_mesh(kind)
		instances.instance_count = transforms.size()
		for n in transforms.size():
			instances.set_instance_transform(n, transforms[n])
		var visual := MultiMeshInstance3D.new()
		visual.name = kind.get_basename()
		visual.multimesh = instances
		visual.visibility_range_end = 145.0
		if kind == REED or kind == TUFT or kind == SHRUB:
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.add_child(visual)
	return tile


static func _fraction(grid: Vector2i, salt: int) -> float:
	return float(posmod(hash(Vector3i(grid.x, grid.y, salt)), 4093)) / 4093.0
