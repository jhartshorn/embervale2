extends Node3D

const Towns = preload("res://src/world/campaign_towns.gd")
const Terrain = preload("res://src/world/campaign_terrain.gd")
const Evidence = preload("res://src/world/evidence_props.gd")
const Rocks = preload("res://src/world/countryside_rocks.gd")
const CRATE = preload("res://assets/scenery/props/Crate_Wooden.gltf")
const BARREL = preload("res://assets/scenery/props/Barrel.gltf")
const ALDER := "alder_hollow"
const CINDER := "cinder_overlook"
const SPACING := float(Terrain.CHUNK_SIZE) / float(Terrain.COASTAL_CELLS)
const WOOD := Color("705741")
const IRON := Color("535852")
const CHALK := Color("c4ba9e")
const DETAILS := {
	ALDER: {
		"prompt": "Read the shelter ledger",
		"speaker": "Alder Hollow shelter ledger",
		"message": "Beds during spring tide: six. Last year we fit eleven once someone moved the firewood. If you have a dry cloak, hang it on the outside peg so the next arrival knows there’s room.",
	},
	CINDER: {
		"prompt": "Read the surveyor’s field note",
		"speaker": "Iven’s field note",
		"message": "Three lamps are visible from the road when the weather clears. On a still night, there are four in the river’s reflection. I checked the glass and got the same count from the Fane.",
	},
}

var geography: RefCounted
var _approaches := {}
var _materials := {}


func _ready() -> void:
	for site: Dictionary in geography.landmarks():
		match site.id:
			ALDER: _build_alder(site.point)
			CINDER: _build_overlook(site.point)


func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in [ALDER, CINDER]:
		if _approaches.has(id):
			result.append({"id": id, "prompt": DETAILS[id].prompt, "position": to_global(_approaches[id])})
	return result


func act(id: String) -> Dictionary:
	var details: Dictionary = DETAILS.get(id, {})
	return {"speaker": details.get("speaker", ""), "message": details.get("message", "")}


func _build_alder(point: Vector2) -> void:
	var site := _site_root("AlderHollow", point)
	var house := Towns.add_house(site, _at(site, point + Vector2(-9.5, 0.3)) - Vector3.UP * 0.22, 2, false)
	house.rotation.y = PI / 2.0
	house.scale = Vector3.ONE * 0.72
	var peg := _at(site, point + Vector2(-5.4, -2.0))
	_box(site, peg + Vector3.UP * 0.91, Vector3(0.13, 1.82, 0.13), WOOD)
	_box(site, peg + Vector3(0.15, 1.51, 0.0), Vector3(0.34, 0.08, 0.09), IRON)
	_box(site, peg + Vector3(0.28, 1.21, 0.04), Vector3(0.31, 0.67, 0.08), Color("a37850")).rotation.y = -0.44
	var board_point := point + Vector2(-4.3, 0.2)
	var board := _at(site, board_point)
	_box(site, board + Vector3.UP * 0.57, Vector3(1.0, 0.94, 0.70), WOOD)
	_box(site, board + Vector3.UP * 1.02, Vector3(1.20, 0.12, 0.76), IRON)
	Evidence.build(site, board + Vector3.UP * 1.08, "ledger")
	_approaches[ALDER] = _ground(board_point + Vector2(0.75, 0.0))
	_prop(site, CRATE, _at(site, point + Vector2(-6.0, 3.2)), 0.62, 0.85)
	_prop(site, BARREL, _at(site, point + Vector2(-7.3, 3.1)), -0.17, 0.68)
	_rocks(site, [
		[point + Vector2(-10.2, 4.8), Vector3(2.6, 0.8, 1.20)],
		[point + Vector2(-8.1, 5.0), Vector3(2.2, 0.6, 1.10)],
		[point + Vector2(-6.45, 5.1), Vector3(1.4, 0.55, 1.00)],
	], 0)
	_sign(site, point + Vector2(-6.5, 5.9), "Alder Hollow · Storm shelter")


func _build_overlook(point: Vector2) -> void:
	var site := _site_root("CinderOverlook", point)
	var stone_point := point + Vector2(3.21, -2.45)
	var foot := _at(site, stone_point)
	_rocks(site, [
		[stone_point, Vector3(2.1, 2.95, 1.54)],
		[stone_point + Vector2(1.32, 0.35), Vector3(1.2, 0.48, 1.02)],
		[stone_point + Vector2(-1.28, -0.38), Vector3(1.94, 0.43, 1.21)],
		[point + Vector2(-3.4, -3.1), Vector3(2.7, 0.66, 1.03)],
		[point + Vector2(-1.14, -4.6), Vector3(2.48, 0.74, 1.0)],
		[point + Vector2(1.12, -4.95), Vector3(2.22, 0.60, 1.2)],
	], 1)
	var survey_stone := StaticBody3D.new()
	survey_stone.name = "SurveyStone"
	survey_stone.collision_mask = 0
	survey_stone.position = foot + Vector3.UP * 1.28
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.38, 2.61, 1.06)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	survey_stone.add_child(collider)
	site.add_child(survey_stone)
	for height in [1.46, 1.64, 1.82]:
		_box(site, foot + Vector3(0.06, height, 0.60), Vector3(0.56, 0.065, 0.095), CHALK).rotation.z = 0.09
	var pedestal := _at(site, point + Vector2(2.05, 0.55))
	_box(site, pedestal + Vector3.UP * 0.28, Vector3(0.63, 0.70, 0.60), IRON)
	_box(site, pedestal + Vector3.UP * 0.66, Vector3(0.94, 0.13, 0.62), WOOD)
	Evidence.build(site, pedestal + Vector3.UP * 0.73, "order").rotation.y = -0.30
	_approaches[CINDER] = _ground(point + Vector2(0.92, 0.82))
	_sign(site, point + Vector2(3.9, 3.9), "Cinder Overlook")


func _site_root(title: String, point: Vector2) -> Node3D:
	var site := Node3D.new()
	site.name = title
	site.position = _ground(point)
	add_child(site)
	return site


func _at(site: Node3D, point: Vector2) -> Vector3:
	return _ground(point) - site.position


func _ground(point: Vector2) -> Vector3:
	var corner := (point / SPACING).floor() * SPACING
	var fraction := (point - corner) / SPACING
	var across := corner.x + SPACING
	var along := corner.y + SPACING
	var east: float = geography.height_at(across, corner.y)
	var south: float = geography.height_at(corner.x, along)
	var height: float
	if fraction.x + fraction.y <= 1.0:
		var north_west: float = geography.height_at(corner.x, corner.y)
		height = north_west * (1.0 - fraction.x - fraction.y) + east * fraction.x + south * fraction.y
	else:
		var south_east: float = geography.height_at(across, along)
		height = south_east * (fraction.x + fraction.y - 1.0) + east * (1.0 - fraction.y) + south * (1.0 - fraction.x)
	return Vector3(point.x, height, point.y)


func _rocks(site: Node3D, placements: Array, variant: int) -> void:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = Rocks.mesh(variant)
	group.instance_count = placements.size()
	for index in placements.size():
		var placement: Array = placements[index]
		var basis := Basis(Vector3.UP, 0.07 * (index - 2)).scaled(placement[1])
		group.set_instance_transform(index, Transform3D(basis, _at(site, placement[0]) - Vector3.UP * 0.10))
	var batch := MultiMeshInstance3D.new()
	batch.name = "DryStone"
	batch.multimesh = group
	batch.material_override = Rocks.material()
	batch.visibility_range_end = 145.0
	site.add_child(batch)


func _sign(site: Node3D, point: Vector2, title: String) -> void:
	var at := _at(site, point)
	_box(site, at + Vector3.UP * 0.63, Vector3(0.14, 1.26, 0.14), WOOD)
	var label := Label3D.new()
	label.position = at + Vector3.UP * 1.42
	label.text = title
	label.font_size = 27
	label.pixel_size = 0.012
	label.outline_size = 6
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 25.0
	site.add_child(label)


func _prop(site: Node3D, asset: PackedScene, at: Vector3, yaw: float, scale_factor: float) -> void:
	var node: Node3D = asset.instantiate()
	node.position = at
	node.rotation.y = yaw
	node.scale = Vector3.ONE * scale_factor
	site.add_child(node)


func _box(site: Node3D, at: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	if not _materials.has(colour):
		var material := StandardMaterial3D.new()
		material.albedo_color = colour
		material.roughness = 0.92
		_materials[colour] = material
	var detail := MeshInstance3D.new()
	detail.position = at
	detail.mesh = mesh
	detail.material_override = _materials[colour]
	detail.visibility_range_end = 90.0
	site.add_child(detail)
	return detail
