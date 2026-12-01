extends RefCounted

# The campaign's original houses occupied a 9 × 9 m closed collision box.
# Keep that footprint while assembling the same 3 m Kenney modules as the demo.
# Imported scenes and tinted materials are shared between streamed chunks.
const TOWN_PATH = "res://assets/scenery/kenney-town/"
const PROP_PATH = "res://assets/scenery/props/"
const CampaignInn = preload("res://src/world/campaign_inn.gd")
static var scene_cache: Dictionary = {}
static var material_cache: Dictionary = {}

static func _scene(path: String) -> PackedScene:
	if not scene_cache.has(path):
		scene_cache[path] = load(path)
	return scene_cache[path]

static func _piece(parent: Node3D, model: String, at: Vector3, angle: float, roof: bool = false) -> Node3D:
	var piece: Node3D = _scene(TOWN_PATH + model + ".glb").instantiate()
	piece.position = at
	piece.rotation.y = angle
	parent.add_child(piece)
	for mesh in piece.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source = mesh.get_active_material(surface)
			if not source is BaseMaterial3D: continue
			var tint = Color("829077") if roof else Color("baaa8c")
			var key = "%s:%d:%s" % [model, surface, tint.to_html()]
			if not material_cache.has(key):
				var material: BaseMaterial3D = source.duplicate()
				material.albedo_color *= tint
				material.roughness = 0.95
				material.metallic = 0.0
				material_cache[key] = material
			mesh.set_surface_override_material(surface, material_cache[key])
	return piece

static func _prop(parent: Node3D, file: String, at: Vector3, angle: float, scale_factor: float) -> void:
	var prop: Node3D = _scene(PROP_PATH + file).instantiate()
	prop.position = at
	prop.rotation.y = angle
	prop.scale = Vector3.ONE * scale_factor
	parent.add_child(prop)

# faces_north places the front towards negative Z. Props are visual-only and
# outside the building and highway footprint, matching the demo yard treatment.
static func add_house(parent: Node3D, position: Vector3, variant: int, faces_north: bool, is_inn: bool = false) -> Node3D:
	var house: StaticBody3D = CampaignInn.new() if is_inn else StaticBody3D.new()
	house.name = "CampaignInn" if is_inn else "CampaignTownBuilding"
	if is_inn:
		house.terrain = parent.get_parent()
		house.add_to_group("campaign_inn")
	house.add_to_group("town_buildings")
	house.position = position
	house.collision_layer = 1
	house.collision_mask = 0
	parent.add_child(house)
	if is_inn:
		# The unobstructed 1.2 m entrance is wider than the player capsule.
		# Invisible visual parents let the camera ignore the walls while
		# movement and interaction rays still use their collision.
		for side in [-1, 1]:
			_inn_wall(house, Vector3(side * 4.35, 1.5, 0), Vector3(0.3, 3, 9))
		var front = -1.0 if faces_north else 1.0
		_inn_wall(house, Vector3(0, 1.5, -front * 4.35), Vector3(9, 3, 0.3))
		for side in [-1, 1]:
			_inn_wall(house, Vector3(side * 2.55, 1.5, front * 4.35), Vector3(3.9, 3, 0.3))
	else:
		var collider = CollisionShape3D.new()
		collider.name = "HouseCollision"
		var box = BoxShape3D.new()
		box.size = Vector3(9, 5 + variant, 9)
		collider.position.y = box.size.y / 2.0
		collider.shape = box
		house.add_child(collider)

	var kit = Node3D.new()
	kit.name = "KenneyTownKit"
	kit.scale = Vector3.ONE * 3.0
	kit.rotation.y = PI if faces_north else 0.0
	house.add_child(kit)
	var wall = "wall-wood" if variant == 0 else "wall"
	var window = wall + "-window-shutters"
	var doorway = wall + ("-doorway-square" if is_inn else "-door")
	var roof = "roof-high-gable" if variant == 2 else "roof-gable"
	# Each wall mesh extends another half tile from its anchor, so the
	# outer faces land at the edge of the three-tile footprint.
	for col in 3:
		var x = float(col) - 1.0
		_piece(kit, doorway if col == 1 else window, Vector3(x, 0, 1), -PI / 2)
		_piece(kit, wall, Vector3(x, 0, -1), PI / 2)
	for row in 3:
		var z = float(row) - 1.0
		_piece(kit, window if row == 1 else wall, Vector3(1, 0, z), 0)
		_piece(kit, wall, Vector3(-1, 0, z), PI)
	for col in 3:
		for row in 3:
			var grid = Vector3(float(col) - 1.0, 0, float(row) - 1.0)
			if is_inn: _piece(kit, "planks", grid + Vector3.UP * 0.027, 0)
			var part = _piece(kit, roof, grid + Vector3.UP, -PI / 2, true)
			if is_inn:
				for mesh in part.find_children("*", "MeshInstance3D", true, false): house.roof_meshes.append(mesh)
	var chimney = _piece(kit, "chimney", Vector3(1.1, 1.25, -0.9), 0, true)
	if is_inn:
		for mesh in chimney.find_children("*", "MeshInstance3D", true, false): house.roof_meshes.append(mesh)
		# Leave the centre of the room and the doorway clear.
		for z in [-2.5, 0.0, 2.5]:
			_inn_furniture(house, Vector3(-2.5, 0.8, z), Vector3(2.0, 0.3, 1.3))
			for side in [-1, 1]:
				_inn_furniture(house, Vector3(-2.5, 0.25, z + side * 0.9), Vector3(2.0, 0.5, 0.4))

	var yard = Node3D.new()
	yard.name = "TownYardProps"
	yard.position = position + Vector3(6.5, 0, 0)
	parent.add_child(yard)
	_prop(yard, "Barrel.gltf", Vector3.ZERO, 0.25, 0.8)
	_prop(yard, "Crate_Wooden.gltf", Vector3(1, 0.04, 1.2), -0.1, 0.8)
	if variant == 0:
		_prop(yard, "Prop_Wagon.gltf", Vector3(3.0, 0, -1.0), PI / 2, 1.0)
	return house

static func _inn_wall(parent: Node3D, position: Vector3, size: Vector3) -> void:
	var visual = MeshInstance3D.new()
	visual.visible = false
	parent.add_child(visual)
	var body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("camera_pass_through")
	visual.add_child(body)
	var collider = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = size
	collider.position = position
	collider.shape = box
	body.add_child(collider)

static func _inn_furniture(parent: Node3D, position: Vector3, size: Vector3) -> void:
	var visual = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.position = position
	var material = StandardMaterial3D.new()
	material.albedo_color = Color("634b37")
	material.roughness = 1.0
	visual.material_override = material
	parent.add_child(visual)
	var body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	visual.add_child(body)
	var shape = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
