extends Node3D

const CampaignTowns = preload("res://src/world/campaign_towns.gd")
const CastleSites = preload("res://src/world/castle_sites.gd")
const Rocks = preload("res://src/world/countryside_rocks.gd")
const ValleyActivity = preload("res://src/world/valley_activity.gd")
const ValleyActivities = preload("res://src/game/valley_activities.gd")
const ValleyRoutes = preload("res://src/world/valley_routes.gd")
const ValleyDressing = preload("res://src/world/valley_dressing.gd")
const BARREL = preload("res://assets/scenery/props/Barrel.gltf")
const CRATE = preload("res://assets/scenery/props/Crate_Wooden.gltf")
const GRAIN = preload("res://assets/scenery/props/Grain_Bag.glb")
const GRASS = preload("res://assets/scenery/nature/Grass_2_A_Color1.gltf")
const WAGON = preload("res://assets/scenery/props/Prop_Wagon.gltf")
const FORT_MODULE := 2.35
const FORT_HALF_WIDTH := 5.0 * FORT_MODULE
const OAK := Color("69513d")

var terrain: Node3D
var region: int
var obstacles: StaticBody3D
var south_wall: Array[MeshInstance3D] = []
var wall_faded := false
static var old_stone: Material


static func build(surface: Node3D, chunk: Node3D, id: String, site: Dictionary, center: Vector3) -> void:
	var place = load("res://src/world/valley_sites.gd").new()
	place.name = id.to_pascal_case()
	place.terrain = surface
	place.region = surface.region_index(center.x, center.z)
	place.position = center
	place.set_meta("id", id)
	place.set_meta("kind", site.kind)
	place.add_to_group("valley_site")
	chunk.add_child(place)
	place.set_process(not surface.map_preview and site.kind == "fort")
	if not surface.map_preview:
		place.obstacles = StaticBody3D.new()
		place.obstacles.name = "SiteObstacles"
		place.obstacles.collision_layer = 1
		place.obstacles.collision_mask = 0
		place.add_child(place.obstacles)
	match site.kind:
		"hamlet": place._hamlet(id)
		"fort": place._fort(id)
		"ruin": place._ruin(id)
	if not surface.map_preview:
		ValleyActivity.build(place, id, site, surface)
		match id:
			"alderbrook": place._search_lamp(Vector3(-5.4, 0, -2.0))
			"bracken_stones": place._search_lamp(Vector3(1.7, 0, -1.7))


static func build_bracken_markers(surface: Node3D, chunk: Node3D, area: Rect2, origin: Vector2) -> void:
	if not area.has_point(ValleyRoutes.SITES.bracken_stones.position): return
	var world := surface.get_parent()
	if not world.has_method("is_campaign") or not world.session.is_primary(): return
	var saved := ValleyActivities.bracken_record(world.session.data)
	var approach: String = saved.get("approach", "")
	if approach.is_empty(): approach = surface.bracken_approach()
	var markers := {ValleyActivities.BRACKEN_SPARE_ID: ValleyRoutes.BRACKEN_SPARE}
	if ValleyRoutes.BRACKEN_CLUES.has(approach):
		markers[approach] = ValleyRoutes.BRACKEN_CLUES[approach].position
	for id: String in markers:
		var point: Vector2 = markers[id] - origin
		var marker := Node3D.new()
		marker.name = id.to_pascal_case()
		marker.position = Vector3(point.x, surface.height_at(point.x, point.y), point.y)
		chunk.add_child(marker)
		ValleyActivity.build_bracken_marker(marker, id, surface.region_index(point.x, point.y))


func _hamlet(id: String) -> void:
	# Three cottages face the common. The fourth quadrant keeps the place's
	# trade visible while the through road stays open across the middle.
	ValleyDressing.paving(self, Vector3(0, 0.035, 0), Vector2(17, 12), region)
	var cottage_positions := [Vector3(-12, 0, -11), Vector3(12, 0, -11), Vector3(-12, 0, 11)]
	for index in cottage_positions.size():
		var point: Vector3 = cottage_positions[index]
		CampaignTowns.add_house(self, point, (index + region) % 3, point.z > 0, false, region)
		ValleyDressing.paving(self, Vector3(point.x * 0.71, 0.032, point.z * 0.33), Vector2(7, 3), region)
	_lamp(Vector3(-4.0, 0, -4.1))
	_lamp(Vector3(4.0, 0, 4.1))
	var yard := Vector3(11.5, 0, 11.5)
	match id:
		"alderbrook":
			for row in 3:
				var bed := yard + Vector3(0, 0.05, 1.32 * row - 1.32)
				_box("GardenBed", bed, Vector3(5.2, 0.12, 1), Color("645139"))
				for column in 5:
					var crop := MeshInstance3D.new()
					crop.mesh = ValleyDressing.wildflowers_mesh()
					crop.material_override = ValleyDressing.wildflowers_material()
					crop.position = bed + Vector3(float(column) - 2.0, 0.08, 0.0)
					crop.scale = Vector3.ONE * 1.8
					crop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(crop)
			_rail(yard + Vector3(0, 0, 3.1), 6.0)
			_rail(yard + Vector3(3, 0, 0), 6.2, PI / 2.0)
		"millfield":
			_shelter(yard, Color("9a8051"))
			_prop(GRAIN, yard + Vector3(-1.6, 0, 0.3), 0.7, 1.5)
			_prop(GRAIN, yard + Vector3(-0.8, 0, 0.9), -0.4, 1.45)
			_prop(CRATE, yard + Vector3(1.8, 0, -0.25), 0.12, 0.95)
			_millfield_hearth(Vector3(-4.3, 0, -3.4))
		"dunridge":
			ValleyDressing.paving(self, yard + Vector3.UP * 0.02, Vector2(10.5, 8), region)
			_prop(WAGON, yard, PI / 2.0, 1.25)
			_prop(BARREL, yard + Vector3(0.6, 0, 2.6), 0.0, 0.95)
			_rail(yard + Vector3(0, 0, 3.6), 6.1)
		"moorcross":
			_shelter(yard, Color("67637b"))
			for side in [-1, 1]:
				var point := yard + Vector3(side * 3.05, 0, 2.9)
				_rail(point, 4.1, PI / 2.0)
				_prop(BARREL, yard + Vector3(side * 1.8, 0, -0.1), 0.3, 1.12)


func _fort(id: String) -> void:
	var kit := Node3D.new()
	kit.name = "OutpostWalls"
	kit.scale = Vector3.ONE * FORT_MODULE
	add_child(kit)
	for side in 4:
		var turn := side * PI / 2.0
		var basis := Basis(Vector3.UP, turn)
		var parts: Array[Node3D] = []
		for index in 10:
			var along := index - 4.5
			if side == 0 and absf(along) < 1.0: continue
			var wall := _castle(kit, "wall", basis * Vector3(along, 0, 5), PI / 2.0 + turn)
			CastleSites.lift_ground_vertices(wall)
			parts.append(wall)
		var meshes := ValleyDressing.merge_walls(kit, parts, "CurtainWall")
		if side == 0:
			south_wall.append_array(meshes)
			for sign_value in [-1, 1]:
				_collide(Vector3(sign_value * 3 * FORT_MODULE, 1.35, FORT_HALF_WIDTH), Vector3(4 * FORT_MODULE, 2.7, 0.92))
		else:
			_collide(basis * Vector3(0, 1.35, FORT_HALF_WIDTH), Vector3(2 * FORT_HALF_WIDTH, 2.7, 0.92), turn)
	for x in [-1.5, 1.5]:
		_outpost_tower(kit, Vector3(x, 0, 5), false)
	for x in [-4.98, 4.98]:
		_outpost_tower(kit, Vector3(x, 0, -4.98), false)
	var colours := ValleyDressing.banners(self, region)
	colours.scale = Vector3(1.5 * FORT_MODULE / 5.25, 0.84, (FORT_HALF_WIDTH + 1.12) / 22.97)
	colours.position.y = 0.65
	south_wall.append(colours)
	ValleyDressing.paving(self, Vector3(0, 0.026, 5.5), Vector2(5.6, 17), region)
	var tower := Vector3(-3.1, 0, -3.5) if id != "lantern_hold" else Vector3(3.1, 0, -3.5)
	_outpost_tower(kit, tower, id != "kilnward")
	var stores := Vector3(6.5, 0, -6.0) if id != "lantern_hold" else Vector3(-6.5, 0, -6.0)
	_shelter(stores, ValleyDressing.COLORS[region][1])
	_prop(CRATE, stores + Vector3(-1.1, 0, 0), 0.1, 1.02)
	_prop(BARREL, stores + Vector3(1.35, 0, -0.2), 0.4, 1.1)
	_lamp(Vector3(-3.2, 0, 7.8))
	_lamp(Vector3(3.2, 0, 7.8))


func _outpost_tower(kit: Node3D, point: Vector3, roof: bool) -> void:
	for level in 2:
		_castle(kit, "tower-square-mid-windows", point + Vector3.UP * level * 1.01, -PI / 2.0)
	_castle(kit, "tower-square-top-roof" if roof else "tower-square-top", point + Vector3.UP * 2.02)
	_collide(point * FORT_MODULE + Vector3.UP * 2.4, Vector3(2.22, 4.8, 2.22))


func _ruin(id: String) -> void:
	match id:
		"bracken_stones":
			for index in 6:
				var angle := (index + 0.5) * TAU / 6.0
				var at := Vector3(cos(angle) * 8.4, 0, sin(angle) * 6.2)
				# The standing stones flank the approach. Two have toppled.
				var size := Vector3(1.65, 3.1 - float(index % 3) * 0.52, 1.15)
				if absf(at.x) < 1.0:
					at.x = -4.3 if at.z > 0 else 4.3
					size = Vector3(2.25, 0.72, 1.28)
				_rock(at, size, angle, index % 2)
				_rock(at + Vector3(cos(angle), 0, sin(angle)) * 1.27, Vector3(0.52, 0.28, 0.47), angle, 1, false)
				var grass := GRASS.instantiate() as Node3D
				grass.position = at + Vector3(-sin(angle), 0, cos(angle)) * 1.18
				grass.rotation.y = angle
				grass.scale *= 1.8
				add_child(grass)
		"flint_kiln":
			var kit := Node3D.new()
			kit.name = "KilnRemains"
			kit.scale = Vector3(2.2, 1.8, 2.2)
			add_child(kit)
			for side in [-1, 1]:
				for index in 3:
					var wall := _castle(kit, "wall", Vector3(side * 2.8, 0, -2.0 + index), 0.0 if side < 0 else PI)
					wall.scale.y = 0.55 + float(2 - index) * 0.19
				_collide(Vector3(side * 6.16, 0.72, -2.2), Vector3(0.88, 1.44, 6.6))
				_rock(Vector3(side * 6.2, 0, 2.0), Vector3(1.8, 0.8, 1.3), side * 0.5, 0)
				_rock(Vector3(side * 5.1, 0, 3.6), Vector3(1.4, 0.45, 1.03), side * 0.9, 1)
			ValleyDressing.paving(self, Vector3(0, 0.025, -0.7), Vector2(8.4, 9), region)
		"bell_cairn":
			for side in [-1, 1]:
				var pillar := Vector3(side * 5.9, 0, -2.3)
				_rock(pillar, Vector3(2.45, 1.22, 1.95), 0.3, 1)
				_rock(pillar + Vector3.UP * 0.94, Vector3(1.72, 1.18, 1.5), 0.9, 0)
				_rock(pillar + Vector3.UP * 1.86, Vector3(1.22, 0.58, 0.85), 1.3, 1)
				for index in 3:
					var at := Vector3(side * (7.0 - index * 0.5), 0, 1.0 + index * 1.8)
					_rock(at, Vector3(1.5, 0.6, 1.2), index * 1.1, index % 2)


func _castle(parent: Node3D, model: String, point: Vector3, angle := 0.0) -> Node3D:
	var part := CastleSites.add_piece(parent, model, point, angle)
	var tint: Color = ValleyDressing.COLORS[region][1 if model.ends_with("-roof") else 0]
	ValleyDressing.tint_kit(part, Color.WHITE.lerp(tint, 0.6))
	return part


func _rail(base: Vector3, length: float, angle := 0.0) -> void:
	var basis := Basis(Vector3.UP, angle)
	for x in [-length / 2.0, 0.0, length / 2.0]:
		_box("FencePost", base + basis * Vector3(x, 0.58, 0.0), Vector3(0.19, 1.16, 0.19), OAK)
	for y in [0.38, 0.84]:
		_box("FenceRail", base + Vector3.UP * y, Vector3(length + 0.17, 0.15, 0.13), OAK, angle)
	_collide(base + Vector3.UP * 0.52, Vector3(length + 0.17, 1.04, 0.21), angle)


func _shelter(base: Vector3, roof: Color) -> void:
	for x in [-2.45, 2.45]:
		for z in [-1.6, 1.6]:
			var point := base + Vector3(x, 1.25, z)
			_box("ShelterPost", point, Vector3(0.22, 2.5, 0.22), OAK)
			_collide(point, Vector3(0.22, 2.5, 0.22))
	var cover := _box("ShelterRoof", base + Vector3.UP * 2.45, Vector3(5.6, 0.18, 4.0), roof)
	cover.rotation.x = -0.14


func _lamp(base: Vector3) -> void:
	_box("LampPost", base + Vector3.UP * 0.85, Vector3(0.15, 1.7, 0.15), OAK)
	_collide(base + Vector3.UP * 0.85, Vector3(0.15, 1.7, 0.15))
	_box("LampCap", base + Vector3.UP * 1.95, Vector3(0.46, 0.09, 0.46), OAK)
	var amber := Color("f4c180")
	var glass := _box("LampGlass", base + Vector3.UP * 1.78, Vector3(0.28, 0.32, 0.28), amber)
	var glow := ValleyDressing.material(amber)
	glow.emission_enabled = true
	glow.emission = amber
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _search_lamp(base: Vector3) -> void:
	_box("SearchLampPost", base + Vector3.UP * 0.9, Vector3(0.18, 1.8, 0.18), OAK)
	_box("SearchLampHood", base + Vector3.UP * 2.27, Vector3(0.62, 0.11, 0.62), OAK)
	_box("SearchLampGlass", base + Vector3.UP * 2.02, Vector3(0.43, 0.43, 0.43), Color("55505b"))
	var amber := Color("ff9e4b")
	var flame := _box("SearchLampFlame", base + Vector3.UP * 2.02, Vector3(0.46, 0.45, 0.46), amber)
	var glow := flame.material_override.duplicate() as StandardMaterial3D
	glow.emission_enabled = true
	glow.emission = amber
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.material_override = glow
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.add_to_group(ValleyActivities.BRACKEN_BEACONS)
	var world := terrain.get_parent()
	flame.visible = world.has_method("is_campaign") and ValleyActivities.bracken_record(world.session.data).get("stage") == "complete"


func _millfield_hearth(base: Vector3) -> void:
	_box("HearthBase", base + Vector3.UP * 0.17, Vector3(1.18, 0.34, 0.89), Color("866452"))
	for side in [-1, 1]:
		_box("Firebricks", base + Vector3(float(side) * 0.47, 0.44, 0), Vector3(0.25, 0.22, 0.89), Color("a87658"))
	if terrain.map_preview: return
	_box("AshBed", base + Vector3.UP * 0.36, Vector3(0.66, 0.06, 0.59), Color("4a3a34"))
	var embers := _box("HearthEmbers", base + Vector3.UP * 0.41, Vector3(0.52, 0.05, 0.41), Color("ee974f"))
	var glow := embers.material_override.duplicate() as StandardMaterial3D
	glow.emission_enabled = true
	glow.emission = Color("ff9849")
	embers.material_override = glow
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.add_to_group(ValleyActivities.MILLFIELD_EMBERS)
	var world := terrain.get_parent()
	embers.visible = world.has_method("is_campaign") and ValleyActivities.millfield_hearth_ready(world.session.data)


func _rock(point: Vector3, size: Vector3, angle: float, variant: int, solid := true) -> void:
	if old_stone == null:
		var weathered := Rocks.material().duplicate() as StandardMaterial3D
		weathered.albedo_color = Color("aab3a8")
		old_stone = weathered
	var visual := MeshInstance3D.new()
	visual.name = "WeatheredStone"
	visual.mesh = Rocks.mesh(variant)
	visual.material_override = old_stone
	visual.position = point
	visual.rotation.y = angle
	visual.scale = size
	add_child(visual)
	if obstacles == null or not solid: return
	var vertices := Rocks.hull_points(variant).duplicate()
	for index in vertices.size():
		vertices[index] *= size
	var hull := ConvexPolygonShape3D.new()
	hull.points = vertices
	_shape(hull, point, angle)


func _prop(scene: PackedScene, point: Vector3, angle: float, scale_factor: float) -> void:
	var model := scene.instantiate() as Node3D
	model.position = point
	model.rotation.y = angle
	model.scale *= scale_factor
	add_child(model)
	if obstacles == null: return
	# Preserve the model's actual pivot. The wagon extends out from its axle.
	var space := model.global_transform.affine_inverse()
	var hull: AABB = model.get_aabb() if model is MeshInstance3D else AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part: AABB = (space * mesh.global_transform) * mesh.get_aabb()
		hull = hull.merge(part) if hull.has_volume() else part
	if hull.has_volume():
		_collide(model.transform * hull.get_center(), hull.size * model.scale, angle)


func _box(title: String, point: Vector3, size: Vector3, tint: Color, angle := 0.0) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.name = title
	visual.mesh = mesh
	visual.material_override = ValleyDressing.material(tint)
	visual.position = point
	visual.rotation.y = angle
	add_child(visual)
	return visual


func _collide(point: Vector3, size: Vector3, angle := 0.0) -> void:
	if obstacles == null: return
	var shape := BoxShape3D.new()
	shape.size = size
	_shape(shape, point, angle)


func _shape(shape: Shape3D, point: Vector3, angle: float) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = point
	collider.rotation.y = angle
	obstacles.add_child(collider)


func _process(_delta: float) -> void:
	if not is_instance_valid(terrain.focus): return
	var offset := to_local(terrain.focus.global_position)
	var inside := absf(offset.x) < FORT_HALF_WIDTH and absf(offset.z) < FORT_HALF_WIDTH
	if inside == wall_faded: return
	wall_faded = inside
	for wall in south_wall:
		CastleSites.set_faded(wall, inside)
