extends Node3D

const Towns = preload("res://src/world/campaign_towns.gd")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const Evidence = preload("res://src/world/evidence_props.gd")
const IDLE_RIG = preload("res://assets/kaykit/Rig_Medium_General.glb")
const NATURE := "res://assets/scenery/nature/"
const DETAIL_RANGE := 115.0
const WOOD := Color("755238")
const OLD_WOOD := Color("9f7652")
const STONE := Color("706f62")
const IRON := Color("414e4e")
const GROVES := [
	[Vector2(12, -30), Vector2(26, 19), Vector2(47, 21), Vector2(57, -22),
		Vector2(84, 23), Vector2(91, -8), Vector2(103, 53), Vector2(174, 36),
		Vector2(192, 65), Vector2(231, 15), Vector2(255, -30), Vector2(284, -85)],
	[Vector2(325, -117), Vector2(366, -150), Vector2(397, -105), Vector2(439, -23),
		Vector2(467, -54), Vector2(493, -61), Vector2(519, -10), Vector2(584, 62),
		Vector2(629, 110), Vector2(714, 110)],
]

var geography: RefCounted
var terrain: Node3D
var inn: Node3D
var materials := {}
var places := {}


func _ready() -> void:
	for landmark in geography.landmarks():
		places[landmark.id] = landmark.point
	_wayfarers_rest()
	_river_bridge()
	_ridge()
	_fane()
	_tidewatch()
	_roadside()


func ground(point: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(point.x, geography.height_at(point.x, point.y) + height, point.y)


func anchor(id: String) -> Vector3:
	if not places.has(id): return Vector3.INF
	var point: Vector2 = places[id]
	return to_global(road_position(point) + Vector3.UP * 0.15)


func road_position(point: Vector2) -> Vector3:
	if absf(point.x - 140.0) <= 24.0 and absf(point.y - 48.0) < 3.03:
		return Vector3(point.x, 4.8, point.y)
	return ground(point)


func inside_inn(point: Vector3) -> bool:
	var inner := inn.to_local(point)
	return absf(inner.x) < 4.2 and absf(inner.z) < 4.2 and inner.y < 3.0


func _wayfarers_rest() -> void:
	inn = Towns.add_house(self, ground(Vector2(-4, -10)), 0, false, true)
	inn.terrain = terrain
	Towns.add_house(self, ground(Vector2(-15, -12)), 2, false)
	_resident("Mara", "Rogue", ground(places.wayfarers_rest), 0.3)
	_prop("res://assets/scenery/props/Prop_Wagon.gltf", ground(Vector2(-11, 6)), 0.8, 1.0)
	_waypost(ground(Vector2(4, -4)), "Wayfarer’s Rest")
	_lantern(ground(Vector2(-0.2, -4)), 1.6)


func _river_bridge() -> void:
	var centre := Vector3(140, 4.8, 48)
	_box(centre - Vector3.UP * 0.36, Vector3(48, 0.72, 6.4), WOOD, true)
	var plank := BoxMesh.new()
	plank.size = Vector3(0.55, 0.07, 6.0)
	var boards: Array[Transform3D] = []
	for index in 80:
		boards.append(Transform3D(Basis.IDENTITY, centre + Vector3((index - 39.5) * 0.6, 0.01, 0)))
	_batch("BridgePlanks", plank, boards, OLD_WOOD)
	for side in [-1, 1]:
		_box(centre + Vector3(0, 0.72, side * 3.04), Vector3(48, 0.96, 0.16), WOOD, true, false)
		_box(centre + Vector3(0, 1.06, side * 3.04), Vector3(48, 0.18, 0.20), OLD_WOOD)
		_box(centre + Vector3(0, 0.46, side * 3.04), Vector3(48, 0.13, 0.15), OLD_WOOD)
		for index in range(-20, 21, 5):
			_box(centre + Vector3(index, 0.64, side * 3.04), Vector3(0.25, 1.28, 0.25), WOOD)
	for east in [-1, 1]:
		_box(centre + Vector3(east * 15.0, -2.0, 0), Vector3(2.0, 4.0, 7.4), STONE)
		_lantern(centre + Vector3(east * 22, 1.08, 3.05))
	_waypost(ground(Vector2(110, 53)), "Alder Bridge")


func _ridge() -> void:
	for offset in [Vector2(-5.3, -2), Vector2(5.2, 0.8)]:
		var point := ground(places.ridge_pass + offset)
		_box(point + Vector3.UP * 1.0, Vector3(1.0, 2.0, 0.94), STONE, true)
		_box(point + Vector3.UP * 2.03, Vector3(1.22, 0.2, 1.10), IRON)
	_waypost(ground(places.ridge_pass + Vector2(1.0, 4.0)), "Ashspine Pass")


func _fane() -> void:
	var point := ground(places.sunken_fane)
	_box(point + Vector3(0, 0.06, 0), Vector3(6, 0.34, 3.8), STONE, true)
	for side in [-1, 1]:
		_box(point + Vector3(side * 2, 1.8, -1.35), Vector3(1.06, 3.6, 1.5), STONE, true)
		_box(point + Vector3(side * 2, 3.6, -1.35), Vector3(1.32, 0.39, 1.72), IRON)
		_lantern(point + Vector3(side * 1.35, 0.21, 0.6))
	_box(point + Vector3(0, 4.01, -1.35), Vector3(5.45, 0.62, 1.5), STONE)
	_waypost(ground(places.sunken_fane + Vector2(4.0, 2.5)), "Sunken Fane")


func _tidewatch() -> void:
	var point := ground(places.tidewatch)
	Towns.add_house(self, ground(places.tidewatch + Vector2(-4.5, -10.0)), 1, false, false, 1)
	_resident("Captain Rusk", "Ranger", point, -0.5)
	var base := ground(places.tidewatch + Vector2(6.7, -4.8))
	for side in [-1, 1]:
		_box(base + Vector3(side * 1.3, 2.7, 0), Vector3(0.44, 5.4, 0.52), WOOD, true)
	_box(base + Vector3.UP * 5.56, Vector3(3.55, 0.45, 1.83), IRON)
	var bell := MeshInstance3D.new()
	var bell_mesh := CylinderMesh.new()
	bell_mesh.top_radius = 0.41
	bell_mesh.bottom_radius = 0.79
	bell_mesh.height = 1.04
	bell.mesh = bell_mesh
	bell.material_override = _material(Color("bf9252"))
	bell.position = base + Vector3.UP * 4.67
	add_child(bell)
	_lantern(base, 1.15)
	_waypost(ground(places.tidewatch + Vector2(-3, 3)), "Tidewatch")


func _roadside() -> void:
	var tree_model: PackedScene = load(NATURE + "Tree_4_A_Color1.gltf")
	var sample := tree_model.instantiate()
	var tree: MeshInstance3D = sample.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := tree.mesh
	sample.free()
	for group: Array in GROVES:
		var trees: Array[Transform3D] = []
		for root: Vector2 in group:
			for offset in [Vector2.ZERO, Vector2(2.5, 3.4), Vector2(-3.2, -2.1), Vector2(2.0, -4.6)]:
				var point: Vector2 = root + offset
				var y: float = geography.height_at(point.x, point.y)
				if geography.road_weight(point.x, point.y) > 0.12 or y < geography.water_level(point.x, point.y) + 1.1:
					continue
				var size := 1.4 + 0.38 * sin(point.x * 2.8 + point.y)
				trees.append(Transform3D(Basis(Vector3.UP, point.x * 0.04).scaled(Vector3.ONE * size), ground(point)))
		_batch("RoadsideCopse", mesh, trees)


func _resident(title: String, model: String, at: Vector3, yaw: float) -> void:
	var asset: PackedScene = load("res://assets/kaykit/" + model + ".glb")
	var resident: Node3D = asset.instantiate()
	SkinnedModel.batch(resident)
	resident.name = title.replace(" ", "")
	resident.scale = Vector3.ONE * 0.8
	resident.position = at
	resident.rotation.y = yaw
	add_child(resident)
	var rig := IDLE_RIG.instantiate()
	var source := rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var library := AnimationLibrary.new()
	if source != null and source.has_animation("Idle_A"): library.add_animation("Idle", source.get_animation("Idle_A"))
	rig.free()
	if library.has_animation("Idle"):
		var animation := AnimationPlayer.new()
		resident.add_child(animation)
		animation.add_animation_library("", library)
		animation.play("Idle")


func _waypost(at: Vector3, title: String) -> void:
	_box(at + Vector3.UP * 0.70, Vector3(0.13, 1.4, 0.13), WOOD)
	_box(at + Vector3.UP * 1.4, Vector3(1.8, 0.52, 0.12), WOOD)
	var label := Label3D.new()
	label.position = at + Vector3(0, 1.42, 0.11)
	label.text = title
	label.font_size = 30
	label.pixel_size = 0.0105
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 24.0
	add_child(label)


func _lantern(at: Vector3, raise: float = 0.0) -> void:
	Evidence.lantern(self, at + Vector3.UP * raise).scale = Vector3.ONE * 0.75
	var light := OmniLight3D.new()
	light.position = at + Vector3.UP * (raise + 0.36)
	light.light_color = Color("ffc586")
	light.light_energy = 0.44
	light.omni_range = 5.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 20.0
	add_child(light)


func _prop(path: String, at: Vector3, yaw: float, size: float) -> void:
	var asset: PackedScene = load(path)
	var node: Node3D = asset.instantiate()
	node.position = at
	node.rotation.y = yaw
	node.scale = Vector3.ONE * size
	add_child(node)


func _box(at: Vector3, size: Vector3, colour: Color, solid: bool = false, draw: bool = true) -> void:
	if draw:
		var visual := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		visual.mesh = mesh
		visual.material_override = _material(colour)
		visual.position = at
		visual.visibility_range_end = DETAIL_RANGE
		add_child(visual)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		body.collision_mask = 0
		add_child(body)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)


func _material(colour: Color) -> StandardMaterial3D:
	if not materials.has(colour):
		var material := StandardMaterial3D.new()
		material.albedo_color = colour
		material.roughness = 0.92
		materials[colour] = material
	return materials[colour]


func _batch(title: String, mesh: Mesh, transforms: Array[Transform3D], colour: Color = Color.TRANSPARENT) -> void:
	if transforms.is_empty(): return
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = mesh
	group.instance_count = transforms.size()
	for index in transforms.size():
		group.set_instance_transform(index, transforms[index])
	var batch := MultiMeshInstance3D.new()
	batch.name = title
	batch.multimesh = group
	if colour.a > 0.0: batch.material_override = _material(colour)
	add_child(batch)
