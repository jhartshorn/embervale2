extends Node3D
## The surface owns this layer, so an origin shift moves it with the roads.
## World lattice keys keep each stand, flower drift and colour across visits.

const Coast := preload("res://src/world/authored_coast_story.gd")
const Flora := preload("res://src/world/authored_flora_meshes.gd")
const Keepsakes := preload("res://src/game/authored_keepsakes.gd")
const Junctions := preload("res://src/world/authored_junction_signs.gd")
const Terrain := preload("res://src/world/campaign_terrain.gd")
const CELL := 32
const STRIDE := 2
const RADIUS := 2
const SPACING := Terrain.CHUNK_SIZE / Terrain.COASTAL_CELLS
const ROW := Terrain.COASTAL_CELLS + 1
# Ground, foliage, blossom and exposed stone. The two-tone ground is painted
# in continuous swathes across cell boundaries.
const PALETTE := {
	"hearth": [Color("627539"), Color("b5be5f"), Color("75964b"), Color("fff2b3"), Color("918c72")],
	"basin": [Color("4e6e44"), Color("90aa6b"), Color("60845e"), Color("b9ccf4"), Color("86807d")],
	"forest": [Color("365b35"), Color("809b42"), Color("416f4b"), Color("df9e65"), Color("716f5c")],
	"lake": [Color("497568"), Color("90b777"), Color("4c7560"), Color("ddabda"), Color("879a97")],
	"mire": [Color("435c41"), Color("859953"), Color("607449"), Color("b494da"), Color("716b58")],
	"coast": [Color("778454"), Color("d1bb7a"), Color("809353"), Color("e3b3bd"), Color("9a9287")],
	"hills": [Color("626430"), Color("ae9f52"), Color("936734"), Color("cb79a3"), Color("96816f")],
	"upland": [Color("56614c"), Color("959a69"), Color("436460"), Color("d7e3da"), Color("7e868c")],
	"desert": [Color("956236"), Color("d5a34c"), Color("609179"), Color("fa7543"), Color("af673d")],
	"ridge": [Color("625c41"), Color("afa566"), Color("57734f"), Color("eda170"), Color("8f827a")],
	"plains": [Color("8f8539"), Color("e6c375"), Color("999337"), Color("dc664b"), Color("887e65")],
}

var geography: RefCounted
var motion := 1.0
var _tiles := {}
var _reserves: Array[Vector4] = []
var _meshes := {}
var _canopy: ShaderMaterial
var _ground_cover: ShaderMaterial


func _ready() -> void:
	_meshes = Flora.library()
	_canopy = Flora.material(true, motion)
	_ground_cover = Flora.material(false, motion)
	# These footpaths are painted separately from the overland road network.
	for point in Coast.shore_path():
		_reserves.append(Vector4(point.x, point.y, 2.9, 1.55))
	for landmark: Dictionary in geography.landmarks():
		var point: Vector2 = landmark.point
		var radius: float = landmark.get("clearing", 25.0 if landmark.kind == "settlement" else 13.0)
		if landmark.id in ["headworks", "stillmere_outlook", "larchglass_grove", "saltfen_causeway", "reedharbor", "tidewatch"]:
			radius = 41.0
		_reserves.append(Vector4(point.x, point.y, radius, 3.0))
	for keep: Dictionary in Keepsakes.SITES.values():
		_reserves.append(Vector4(keep.point.x, keep.point.y, 6.0, 4.5))
		var steps := ceili(keep.point.distance_to(keep.verge) / 1.5)
		for i in steps:
			var stone: Vector2 = keep.verge.lerp(keep.point, float(i) / steps)
			_reserves.append(Vector4(stone.x, stone.y, 2.5, 1.15))
	for fork: Array in Junctions.JUNCTIONS:
		_reserves.append(Vector4(fork[1].x, fork[1].y, 4.5, 1.0))
	# The three gangways cut across the beach. Keep rocks and grass out
	# of the boards, especially along the west arm beyond the town pad.
	for ramp: Vector3 in [Vector3(655, 150, 175), Vector3(667, 138, 150), Vector3(684, 149, 158)]:
		for z in range(int(ramp.y), int(ramp.z) + 3, 4):
			_reserves.append(Vector4(ramp.x, z, 6.0, 3.4))
	# Keep the inn's walkable floor and both house footprints free of grass.
	_reserves.append(Vector4(-4, -10, 11, 6.4))
	_reserves.append(Vector4(-15, -12, 9, 5.8))


func update_nearby(point: Vector2, immediate: bool = false) -> void:
	var cell := Vector2i((point / CELL).floor())
	var window := Rect2i(cell - Vector2i.ONE * RADIUS, Vector2i.ONE * (2 * RADIUS + 1))
	for key: Vector2i in _tiles.keys():
		if window.has_point(key): continue
		var expired: Node3D = _tiles[key]
		if expired != null:
			remove_child(expired)
			expired.queue_free()
		_tiles.erase(key)
	var terrain: Node3D = get_parent().terrain
	var origin_chunk := Vector2i(terrain.origin_chunk_x, terrain.origin_chunk_z)
	for ring in RADIUS + 1:
		for z in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				if maxi(absi(x), absi(z)) != ring: continue
				var key := cell + Vector2i(x, z)
				if _tiles.has(key): continue
				var origin := Vector2(key * CELL)
				var chunk_key := Vector2i((origin / Terrain.CHUNK_SIZE).floor()) - origin_chunk
				var chunk: Node3D = terrain.chunks.get(chunk_key)
				if chunk == null: continue
				# Borrow the installed mesh's elevations without re-sampling the
				# height function or retaining a chunk beyond its lifetime.
				var ground: Array = chunk.get_meta(Terrain.RETURN_GROUND_ARRAYS)
				var detail := _assemble(origin, _placements(key, ground[Mesh.ARRAY_VERTEX]))
				_tiles[key] = detail
				if detail != null: add_child(detail)
				if not immediate: return


func _placements(key: Vector2i, vertices: PackedVector3Array) -> Dictionary:
	var origin := Vector2(key * CELL)
	var footprint := Rect2(origin, Vector2.ONE * CELL)
	var protected: Array[Vector4] = []
	for site in _reserves:
		if footprint.grow(site.z).has_point(Vector2(site.x, site.y)): protected.append(site)
	var groups := {}
	var regions := {}
	var offset := origin.posmod(Terrain.CHUNK_SIZE)
	for z in range(0, CELL, STRIDE):
		for x in range(0, CELL, STRIDE):
			var grid := key * (CELL / STRIDE) + Vector2i(x / STRIDE, z / STRIDE)
			var jitter := Vector2(_fraction(grid, 1), _fraction(grid, 2))
			var local := Vector2(x, z) + jitter * STRIDE
			var point := origin + local
			var height := _facet(vertices, (offset + local) / SPACING)
			var level: float = geography.water_level(point.x, point.y)
			if height.x < level - 0.22: continue
			var road: float = geography.road_weight(point.x, point.y)
			if road > 0.8: continue
			var reserved := false
			var clear := false
			for site in protected:
				var d := point.distance_squared_to(Vector2(site.x, site.y))
				reserved = reserved or d < site.z * site.z
				clear = clear or d < site.w * site.w
			if clear: continue
			var region := Vector2i((point / 16.0).floor())
			if not regions.has(region):
				var mid := Vector2(region) * 16.0 + Vector2.ONE * 8.0
				regions[region] = geography.biome_at(mid.x, mid.y)
			var biome: String = regions[region]
			var palette: Array = PALETTE[biome]
			var patch := 0.5 + 0.27 * sin(point.x * 0.28 - point.y * 0.18) \
				+ 0.23 * cos(point.y * 0.44 + point.x * 0.11)
			var roll := _fraction(grid, 3)
			var size := lerpf(0.76, 1.36, _fraction(grid, 4))
			var turn := _fraction(grid, 5) * TAU
			var base := Vector3(local.x, height.x, local.y)
			var scale_y := 0.84 + 0.34 * jitter.x
			var steep := height.y > 0.61
			var wet := height.x - level < 1.7
			if (not reserved and road < 0.06 and not wet and not steep
					and grid.x % 2 == 0 and grid.y % 2 == 0):
				var tree := _tree(biome, point, patch, roll)
				if tree != "":
					var leaf: Color = palette[2]
					if tree == "Fir": leaf = leaf.lerp(Color("2e544e"), 0.42)
					if tree == "Rowan" and patch > 0.77: leaf = leaf.lerp(Color("c48635"), 0.78)
					var axis := Basis(Vector3.UP, turn).scaled_local(Vector3(1, scale_y, 1) * size)
					_record(groups, tree, base, axis, leaf, turn / TAU)
			var choice := _fraction(grid, 6)
			var colour: Color = palette[0].lerp(palette[1], clampf(patch * 0.74 + 0.26 * roll, 0, 1))
			var kind := "Tussock"
			if wet and not steep:
				if choice > 0.82 or biome == "coast": continue
				kind = "Bulrush"
			elif steep or choice < (0.11 if biome in ["desert", "ridge", "upland"] else 0.038):
				if (steep and choice > 0.28) or height.y > 1.9 or reserved: continue
				kind = "Talus"
				colour = palette[4]
				size *= 0.45 + patch * (1.54 if steep else 0.67)
				scale_y *= 1.8 if biome == "desert" else 0.65
			elif biome == "desert":
				if patch < 0.61 or choice > 0.60: continue
				if choice > 0.36:
					kind = "Agave"
					colour = palette[2]
			elif patch > 0.68 and roll < 0.32:
				kind = "Blooms"
				colour = palette[3]
			elif patch > 0.54 and choice < 0.28 and biome != "plains":
				kind = "Bracken" if choice > 0.12 or reserved else "Thicket"
			elif roll > 0.49 + patch * 0.5:
				continue
			elif biome == "plains":
				scale_y *= 1.64
			if reserved or road > 0.25: scale_y *= 0.67
			var basis := Basis(Vector3.UP, turn)
			if kind != "Bulrush":
				basis = Basis(Quaternion(Vector3.UP, Vector3(-height.z, 1, -height.w).normalized())) * basis
			_record(groups, kind, base, basis.scaled_local(Vector3(1, scale_y, 1) * size), colour, roll)
	return groups


func _tree(biome: String, point: Vector2, patch: float, roll: float) -> String:
	match biome:
		"forest":
			if roll < 0.32 + patch * 0.36: return "Fir" if patch < 0.68 else "Rowan"
		"mire":
			if roll < 0.21: return "Snag" if patch < 0.72 else "Rowan"
		"desert", "plains": pass
		"coast":
			if roll < 0.044: return "Snag"
		"ridge", "upland":
			if roll < 0.12 * patch: return "Fir"
		_:
			var stand: float = geography.woodland_at(point.x, point.y)
			if roll < 0.035 + 0.54 * stand * patch: return "Rowan" if patch > 0.35 else "Fir"
	return ""


# Terrain triangles share the diagonal between the east and south vertices.
# Return elevation, grade, dx and dz so ground cover tilts with its footprint.
static func _facet(vertices: PackedVector3Array, uv: Vector2) -> Vector4:
	var i := floori(uv.y) * ROW + floori(uv.x)
	var f := uv - uv.floor()
	var a := vertices[i].y
	var b := vertices[i + 1].y
	var c := vertices[i + ROW].y
	var d := vertices[i + ROW + 1].y
	var delta := Vector2(b - a, c - a)
	var y := a + f.dot(delta)
	if f.x + f.y > 1.0:
		delta = Vector2(d - c, d - b)
		y = d + (f - Vector2.ONE).dot(delta)
	delta /= SPACING
	return Vector4(y, delta.length(), delta.x, delta.y)


func _record(groups: Dictionary, kind: String, at: Vector3, basis: Basis, colour: Color, phase: float) -> void:
	if not groups.has(kind): groups[kind] = []
	var tint := colour * (0.86 + phase * 0.26)
	tint.a = phase
	groups[kind].append([Transform3D(basis, at), tint])


func _assemble(origin: Vector2, groups: Dictionary) -> Node3D:
	if groups.is_empty(): return null
	var tile := Node3D.new()
	tile.name = "BiomeDressingTile"
	tile.position = Vector3(origin.x, 0, origin.y)
	# One body per wooded tile. Its shapes leave the world with the visuals.
	var trunks: StaticBody3D
	for kind: String in groups:
		var plants: Array = groups[kind]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.use_custom_data = true
		# Compatibility multiplies the mesh vertex colour by the instance
		# colour when custom data is bound. Keep that channel explicitly white.
		instances.use_colors = true
		instances.mesh = _meshes[kind]
		instances.instance_count = plants.size()
		var tall := kind in ["Fir", "Rowan", "Snag"]
		if tall and trunks == null:
			trunks = StaticBody3D.new()
			trunks.name = "Trunks"
			trunks.collision_mask = 0
			tile.add_child(trunks)
		for n in plants.size():
			if tall: Flora.add_trunk(trunks, plants[n][0].origin)
			instances.set_instance_transform(n, plants[n][0])
			instances.set_instance_custom_data(n, plants[n][1])
			instances.set_instance_color(n, Color.WHITE)
		var visual := MultiMeshInstance3D.new()
		visual.name = kind
		visual.multimesh = instances
		visual.material_override = _canopy if tall else _ground_cover
		visual.visibility_range_end = 107.0 if tall else 74.0
		if not tall and kind not in ["Talus", "Thicket"]:
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.add_child(visual)
	return tile


static func _fraction(grid: Vector2i, salt: int) -> float:
	return float(posmod(hash(Vector3i(grid.x, grid.y, salt)), 4093)) / 4093.0
