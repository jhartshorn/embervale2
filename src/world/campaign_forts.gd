extends Node3D

const CastleSites = preload("res://src/world/castle_sites.gd")
const ValleyDressing = preload("res://src/world/valley_dressing.gd")
const SurfacePalette = preload("res://src/world/surface_palette.gd")
const FORT_NAMES = ["HEARTH WATCH", "MARCH WATCH", "EASTERN HOLD", "PALE COURT"]

# Each centre belongs to one terrain chunk; its south gate faces the highway.
const CENTRES = [Vector2(176, -80), Vector2(688, -80), Vector2(1200, -80), Vector2(1480, -80)]
const HALF_WIDTH = 21.0

var terrain: Node3D
var region := 0
var south_meshes: Array[MeshInstance3D] = []
var tower_meshes: Array[MeshInstance3D] = []
var tower: Node3D
var courtyard_buildings: Array[Dictionary] = []
static var town_materials: Dictionary = {}

# The shared terrain generator applies this weight to its height at every
# sample, so the whole fort, its gateway and approach meet the level road.
static func ground_weight(world_x: float, world_z: float) -> float:
	var weight = 1.0
	for center in CENTRES:
		var dx = maxf(absf(world_x - center.x) - 24.0, 0.0)
		var dz = maxf(absf(world_z - center.y) - 24.0, 0.0)
		weight = minf(weight, smoothstep(0.0, 18.0, sqrt(dx * dx + dz * dz)))
		# A four metre wide clear path links the gate to the east-west road.
		dx = maxf(absf(world_x - center.x) - 6.0, 0.0)
		dz = maxf(maxf(center.y + HALF_WIDTH - world_z, world_z), 0.0)
		weight = minf(weight, smoothstep(0.0, 12.0, sqrt(dx * dx + dz * dz)))
	return weight

# Colour the protected approach in the same terrain mesh as the main road.
static func road_weight(world_x: float, world_z: float) -> float:
	var weight = 0.0
	for center in CENTRES:
		var across = 1.0 - smoothstep(3.0, 7.0, absf(world_x - center.x))
		var from_gate = smoothstep(center.y + HALF_WIDTH - 3.0, center.y + HALF_WIDTH + 3.0, world_z)
		var at_highway = 1.0 - smoothstep(1.0, 7.0, world_z)
		weight = maxf(weight, across * from_gate * at_highway)
	return weight

static func is_reserved(world_x: float, world_z: float, margin: float = 0.0) -> bool:
	for center in CENTRES:
		if absf(world_x - center.x) <= 24.0 + margin and absf(world_z - center.y) <= 24.0 + margin: return true
		if absf(world_x - center.x) <= 6.0 + margin and world_z >= center.y + HALF_WIDTH - margin and world_z <= margin: return true
	return false

# terrain owns the chunk and supplies focus after player creation. The local
# centre already accounts for its floating origin. The entire fort follows the
# chunk through unloading and regeneration.
static func build(terrain_owner: Node3D, parent: Node3D, local_center: Vector3) -> Node3D:
	var site = load("res://src/world/campaign_forts.gd").new()
	site.name = "CampaignFort"
	site.add_to_group("campaign_fort")
	site.terrain = terrain_owner
	site.region = terrain_owner.region_index(local_center.x, local_center.z)
	site.position = local_center
	parent.add_child(site)
	return site

func _ready() -> void:
	_build()

func _wall_collision(parent: Node3D, position: Vector3, size: Vector3) -> void:
	var body = StaticBody3D.new()
	body.position = position
	body.collision_layer = 1
	body.collision_mask = 0
	var collision = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)

func _remember_meshes(piece: Node3D, target: Array[MeshInstance3D]) -> void:
	for mesh in piece.find_children("*", "MeshInstance3D", true, false):
		target.append(mesh)

func _castle_piece(parent: Node3D, model: String, at: Vector3, direction := 0.0) -> Node3D:
	var part := CastleSites.add_piece(parent, model, at, direction)
	var stone: Color = ValleyDressing.COLORS[region][0]
	var tint := Color.WHITE.lerp(stone, 0.45)
	if model.ends_with("-roof"):
		var roof: Color = ValleyDressing.COLORS[region][1]
		tint = Color.WHITE.lerp(roof, 0.65)
	ValleyDressing.tint_kit(part, tint)
	return part


func _build() -> void:
	var kit = Node3D.new()
	kit.name = "CastleWalls"
	kit.scale = Vector3.ONE * CastleSites.KIT_SCALE
	add_child(kit)
	var sections := [[], [], [], []]
	for index in 12:
		var end_piece = index == 0 or index == 11
		var along = (-5.25 if index == 0 else 5.25) if end_piece else -5.5 + float(index)
		var sides := [[Vector3(along, 0, -6), -PI / 2], [Vector3(-6, 0, along), 0.0], [Vector3(6, 0, along), PI]]
		for side in sides.size():
			var wall := _castle_piece(kit, "wall", sides[side][0], sides[side][1])
			CastleSites.lift_ground_vertices(wall)
			if end_piece: wall.scale.z = 0.5
			sections[side].append(wall)
		if index not in [4, 5, 6, 7]:
			var south = _castle_piece(kit, "wall", Vector3(along, 0, 6), PI / 2)
			CastleSites.lift_ground_vertices(south)
			if end_piece: south.scale.z = 0.5
			sections[3].append(south)
	for side in 3:
		ValleyDressing.merge_walls(kit, sections[side], "CurtainWall")
	south_meshes.append_array(ValleyDressing.merge_walls(kit, sections[3], "SouthWall"))
	for x in [-6, 6]:
		for z in [-6, 6]:
			var base = _castle_piece(kit, "tower-square-mid-windows", Vector3(x, 0, z), -PI / 2)
			CastleSites.lift_ground_vertices(base)
			_castle_piece(kit, "tower-square-top", Vector3(x, 1.01, z))
	for x in [-1.5, 1.5]:
		for level in 2:
			var post = _castle_piece(kit, "tower-square-mid-windows", Vector3(x, level * 1.01, 6), -PI / 2)
			if level == 0: CastleSites.lift_ground_vertices(post)
			_remember_meshes(post, south_meshes)
		var top = _castle_piece(kit, "tower-square-top-roof" if x < 0 else "tower-square-top", Vector3(x, 2.02, 6))
		_remember_meshes(top, south_meshes)
	for x in [-21.0, 21.0]:
		_wall_collision(self, Vector3(x, 2, 0), Vector3(1.1, 4, 42))
	_wall_collision(self, Vector3(0, 2, -21), Vector3(42, 4, 1.1))
	for side in [-1, 1]:
		_wall_collision(self, Vector3(side * 12.25, 2, 21), Vector3(17.5, 4, 1.1))
	ValleyDressing.paving(self, Vector3(0, 0.017, 9.5), Vector2(9.6, 19.5), region)
	south_meshes.append(ValleyDressing.banners(self, region))
	for side in [-1.0, 1.0]:
		ValleyDressing.plinth(self, Vector3(side * 5.2, 0.0, -7.2), Vector3(1.45, 0.59, 1.45), region)
	_build_watchtower()
	_build_courtyard_building(Vector3(-12, 0, -12), false, "Barracks")
	_build_courtyard_building(Vector3(12, 0, -12), true, "Stores")
	var label = Label3D.new()
	label.name = "FortSign"
	label.text = FORT_NAMES[region]
	label.position = Vector3(0, 5, 22)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 26
	label.pixel_size = 0.014
	label.outline_size = 8
	add_child(label)
	var road_sign = Label3D.new()
	road_sign.name = "FortRoadSign"
	road_sign.text = FORT_NAMES[region] + " · NORTH"
	road_sign.position = Vector3(10, 2.6, 68)
	road_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	road_sign.font_size = 24
	road_sign.pixel_size = 0.012
	road_sign.outline_size = 9
	road_sign.modulate = Color("fff2cf")
	road_sign.outline_modulate = Color("253a2f")
	road_sign.no_depth_test = true
	add_child(road_sign)

func _town_piece(parent: Node3D, model: String, position: Vector3, rotation: float = 0.0, roof: bool = false) -> Node3D:
	var piece: Node3D = load("res://assets/scenery/kenney-town/%s.glb" % model).instantiate()
	piece.position = position
	piece.rotation.y = rotation
	parent.add_child(piece)
	for mesh in piece.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source = mesh.get_active_material(surface)
			if not source is BaseMaterial3D: continue
			var key = "%s:%d:%s:%d" % [model, surface, roof, region]
			if not town_materials.has(key):
				var material = source.duplicate()
				var regional: Color = ValleyDressing.COLORS[region][1 if roof else 0]
				material.albedo_color *= Color.WHITE.lerp(regional, 0.57)
				material.roughness = 0.95
				material.metallic = 0.0
				town_materials[key] = material
			mesh.set_surface_override_material(surface, town_materials[key])
	return piece

func _build_courtyard_building(center: Vector3, wood: bool, title: String) -> void:
	var building = Node3D.new()
	building.name = title
	building.position = center
	building.add_to_group("campaign_fort_building")
	add_child(building)
	for side in [-1, 1]:
		_wall_collision(building, Vector3(side * 4.35, 1.5, 0), Vector3(0.3, 3, 9))
		_wall_collision(building, Vector3(side * 2.55, 1.5, 4.35), Vector3(3.9, 3, 0.3))
	_wall_collision(building, Vector3(0, 1.5, -4.35), Vector3(9, 3, 0.3))
	var kit = Node3D.new()
	kit.name = "TownKit"
	kit.scale = Vector3.ONE * 3.0
	building.add_child(kit)
	var wall = "wall-wood" if wood else "wall"
	var window = wall + "-window-shutters"
	for col in 3:
		var x = float(col) - 1.0
		_town_piece(kit, wall + "-doorway-square" if col == 1 else window, Vector3(x, 0, 1), -PI / 2)
		_town_piece(kit, wall, Vector3(x, 0, -1), PI / 2)
	for row in 3:
		var z = float(row) - 1.0
		_town_piece(kit, window if row == 1 else wall, Vector3(1, 0, z))
		_town_piece(kit, wall, Vector3(-1, 0, z), PI)
	var roof_meshes: Array[MeshInstance3D] = []
	for col in 3:
		for row in 3:
			var grid = Vector3(float(col) - 1.0, 0, float(row) - 1.0)
			var floor := _town_piece(kit, "planks", grid + Vector3.UP * 0.027)
			SurfacePalette.apply_inn_floor(floor)
			var roof = _town_piece(kit, "roof-high-gable" if wood else "roof-gable", grid + Vector3.UP, -PI / 2, true)
			_remember_meshes(roof, roof_meshes)
	courtyard_buildings.append({"node": building, "roof_meshes": roof_meshes})

func _build_watchtower() -> void:
	tower = Node3D.new()
	tower.name = "Watchtower"
	tower.add_to_group("campaign_watchtower")
	tower.position = Vector3(0, 0, -8)
	add_child(tower)
	for side in [-1, 1]:
		_wall_collision(tower, Vector3(side * 1.52, 1.65, 0), Vector3(0.3, 3.3, 3.35))
		_wall_collision(tower, Vector3(side * 1.27, 1.65, 1.52), Vector3(0.5, 3.3, 0.3))
	_wall_collision(tower, Vector3(0, 1.65, -1.52), Vector3(3.35, 3.3, 0.3))
	var kit = Node3D.new()
	kit.name = "WatchtowerKit"
	kit.scale = Vector3.ONE * CastleSites.KIT_SCALE
	tower.add_child(kit)
	for spec in [["tower-square-arch", Vector3.ZERO, -PI / 2], ["tower-square-mid-windows", Vector3(0, 1, 0), -PI / 2], ["tower-square-top-roof", Vector3(0, 2, 0), 0.0]]:
		var piece = _castle_piece(kit, spec[0], spec[1], spec[2])
		_remember_meshes(piece, tower_meshes)

func _process(_delta: float) -> void:
	if not is_instance_valid(terrain) or not is_instance_valid(terrain.focus): return
	var offset = terrain.focus.global_position - global_position
	var inside = absf(offset.x) < HALF_WIDTH and absf(offset.z) < HALF_WIDTH
	for mesh in south_meshes:
		if is_instance_valid(mesh): CastleSites.set_faded(mesh, inside)
	var tower_offset = terrain.focus.global_position - tower.global_position
	var in_tower = absf(tower_offset.x) < 1.4 and absf(tower_offset.z) < 1.4
	for mesh in tower_meshes:
		if is_instance_valid(mesh): CastleSites.set_faded(mesh, in_tower)
	for record in courtyard_buildings:
		var building_offset: Vector3 = terrain.focus.global_position - record.node.global_position
		var in_building = absf(building_offset.x) < 4.2 and absf(building_offset.z) < 4.2
		for mesh in record.roof_meshes:
			if is_instance_valid(mesh): CastleSites.set_faded(mesh, in_building)
