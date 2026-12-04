extends Node3D

const CastleSites = preload("res://src/world/castle_sites.gd")
const ValleyDressing = preload("res://src/world/valley_dressing.gd")
const SurfacePalette = preload("res://src/world/surface_palette.gd")
const FORT_NAMES = ["HEARTH WATCH", "MARCH WATCH", "EASTERN HOLD", "PALE COURT"]

# Each centre belongs to one terrain chunk; its south gate faces the highway.
const CENTRE_Z = -80.0
const CENTRES = [Vector2(176, CENTRE_Z), Vector2(688, CENTRE_Z), Vector2(1200, CENTRE_Z), Vector2(1480, CENTRE_Z)]
const HALF_WIDTH = 21.0
const FOUNDATION_HALF_WIDTH = 24.0
const FOUNDATION_BLEND = 18.0
const APPROACH_HALF_WIDTH = 6.0
const APPROACH_BLEND = 12.0
const CURTAIN_BEARINGS = [-PI / 2.0, 0.0, PI, PI / 2.0]

var terrain: Node3D
var region := 0
var south_meshes: Array[MeshInstance3D] = []
var tower_meshes: Array[MeshInstance3D] = []
var tower: Node3D
var courtyard_buildings: Array[Dictionary] = []
static var town_materials: Dictionary = {}
static var town_scenes: Dictionary[String, PackedScene] = {}
static var curtain_meshes: Array[ArrayMesh] = []

# The shared terrain generator applies this weight to its height at every
# sample, so the whole fort, its gateway and approach meet the level road.
static func ground_weight(world_x: float, world_z: float) -> float:
	var wall_z := maxf(absf(world_z - CENTRE_Z) - FOUNDATION_HALF_WIDTH, 0.0)
	var approach_z := maxf(maxf(CENTRE_Z + HALF_WIDTH - world_z, world_z), 0.0)
	if wall_z >= FOUNDATION_BLEND and approach_z >= APPROACH_BLEND: return 1.0
	var across := _nearest_x_distance(world_x)
	if across >= FOUNDATION_HALF_WIDTH + FOUNDATION_BLEND: return 1.0
	var wall_x := maxf(across - FOUNDATION_HALF_WIDTH, 0.0)
	var approach_x := maxf(across - APPROACH_HALF_WIDTH, 0.0)
	var wall_distance_squared := wall_x * wall_x + wall_z * wall_z
	var approach_distance_squared := approach_x * approach_x + approach_z * approach_z
	var weight := 1.0
	if wall_distance_squared < FOUNDATION_BLEND * FOUNDATION_BLEND:
		weight = smoothstep(0.0, FOUNDATION_BLEND, sqrt(wall_distance_squared))
	if approach_distance_squared < APPROACH_BLEND * APPROACH_BLEND:
		weight = minf(weight, smoothstep(0.0, APPROACH_BLEND, sqrt(approach_distance_squared)))
	return weight

# Colour the protected approach in the same terrain mesh as the main road.
static func road_weight(world_x: float, world_z: float) -> float:
	if world_z <= CENTRE_Z + HALF_WIDTH - 3.0 or world_z >= 7.0: return 0.0
	var distance := _nearest_x_distance(world_x)
	if distance >= 7.0: return 0.0
	var across := 1.0 - smoothstep(3.0, 7.0, distance)
	var from_gate := smoothstep(CENTRE_Z + HALF_WIDTH - 3.0, CENTRE_Z + HALF_WIDTH + 3.0, world_z)
	var at_highway := 1.0 - smoothstep(1.0, 7.0, world_z)
	return across * from_gate * at_highway

static func is_reserved(world_x: float, world_z: float, margin: float = 0.0) -> bool:
	var within_walls := absf(world_z - CENTRE_Z) <= FOUNDATION_HALF_WIDTH + margin
	var on_approach := world_z >= CENTRE_Z + HALF_WIDTH - margin and world_z <= margin
	if not within_walls and not on_approach: return false
	var across := _nearest_x_distance(world_x)
	return (within_walls and across <= FOUNDATION_HALF_WIDTH + margin) or (on_approach and across <= APPROACH_HALF_WIDTH + margin)


# All forts share a latitude, so only the nearest centre can contribute the
# strongest terrain or road weight. Reservations also expand along that axis.
static func _nearest_x_distance(world_x: float) -> float:
	var nearest := INF
	for centre: Vector2 in CENTRES:
		nearest = minf(nearest, absf(world_x - centre.x))
	return nearest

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


func _build_curtains(kit: Node3D) -> void:
	# The four forts use the same layout and a different tint. Build the wall
	# meshes once while keeping each site's material and south-wall fade local.
	var template := _castle_piece(kit, "wall", Vector3.ZERO)
	CastleSites.lift_ground_vertices(template)
	var module: MeshInstance3D = template.find_children("*", "MeshInstance3D", true, false)[0]
	var finish := module.get_active_material(0)
	if curtain_meshes.is_empty():
		var module_pose := template.global_transform.affine_inverse() * module.global_transform
		for side in CURTAIN_BEARINGS.size():
			var surface := SurfaceTool.new()
			for index in 12:
				var end_piece := index == 0 or index == 11
				if side == 3 and index >= 4 and index <= 7: continue
				var along := (-5.25 if index == 0 else 5.25) if end_piece else -5.5 + float(index)
				var anchors := [Vector3(along, 0, -6), Vector3(-6, 0, along), Vector3(6, 0, along), Vector3(along, 0, 6)]
				var facing := Basis(Vector3.UP, CURTAIN_BEARINGS[side])
				if end_piece: facing = facing.scaled_local(Vector3(1, 1, 0.5))
				surface.append_from(module.mesh, 0, Transform3D(facing, anchors[side]) * module_pose)
			curtain_meshes.append(surface.commit())
	template.free()
	for side in curtain_meshes.size():
		var wall := MeshInstance3D.new()
		wall.name = "SouthWall" if side == 3 else "CurtainWall"
		wall.mesh = curtain_meshes[side]
		wall.material_override = finish
		kit.add_child(wall)
		if side == 3: south_meshes.append(wall)


func _build() -> void:
	var kit = Node3D.new()
	kit.name = "CastleWalls"
	kit.scale = Vector3.ONE * CastleSites.KIT_SCALE
	add_child(kit)
	_build_curtains(kit)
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
	if not terrain.map_preview: _build_road_sign()


func _build_road_sign() -> void:
	var roadside := Vector3(10, 0, 68)
	roadside.y = terrain.height_at(position.x + roadside.x, position.z + roadside.z) - position.y
	var post := BoxMesh.new()
	post.size = Vector3(0.24, 2.28, 0.24)
	ValleyDressing._place(self, "FortRoadSignPost", post, roadside + Vector3.UP * 1.14,
		ValleyDressing.material(Color("654d37")))

	var label := Label3D.new()
	label.name = "FortRoadSign"
	label.text = FORT_NAMES[region] + " · NORTH"
	label.font_size = 23
	label.pixel_size = 0.012
	label.outline_size = 1
	label.modulate = Color("fff2cf")
	label.layers = terrain.WAYPOST_LABEL_MASK
	label.visibility_range_end = 42.0
	label.position = roadside + Vector3(0, 2.1, 0.244)
	var board := BoxMesh.new()
	var text_width := ThemeDB.fallback_font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
	board.size = Vector3(text_width * label.pixel_size + 0.34, 0.56, 0.14)
	ValleyDressing._place(self, "FortRoadSignBoard", board, roadside + Vector3(0, 2.1, 0.17),
		ValleyDressing.material(Color("5d4532")))
	add_child(label)


func _town_piece(parent: Node3D, model: String, position: Vector3, rotation: float = 0.0, roof: bool = false) -> Node3D:
	if not town_scenes.has(model):
		town_scenes[model] = load("res://assets/scenery/kenney-town/%s.glb" % model)
	var piece := town_scenes[model].instantiate() as Node3D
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
			if is_instance_valid(mesh): CastleSites.set_faded(mesh, in_building, CastleSites.ROOF_CUTAWAY_OPACITY)
