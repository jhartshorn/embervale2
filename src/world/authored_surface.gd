extends Node3D

const Flora := preload("res://src/world/authored_flora_meshes.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const RiverWorks := preload("res://src/world/authored_river_works.gd")
const Yards := preload("res://src/world/authored_village_yards.gd")
const Towns = preload("res://src/world/campaign_towns.gd")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const Evidence = preload("res://src/world/evidence_props.gd")
const Flame = preload("res://src/world/torch_flame.gd")
const IDLE_RIG = preload("res://assets/kaykit/Rig_Medium_General.glb")
const NATURE := "res://assets/scenery/nature/"
const DETAIL_RANGE := 115.0
const QUAY := Rect2(665.0, 138.5, 4.0, 18.0)
const WOOD := Color("755238")
const OLD_WOOD := Color("9f7652")
const STONE := Color("706f62")
const IRON := Color("414e4e")
const VERGE_CLUSTERS := [
	Vector2(-12, 9), Vector2(-9, 3), Vector2(-5, 6), Vector2(1, -6), Vector2(7, -5),
	Vector2(14, -2), Vector2(16, 13), Vector2(40, 13), Vector2(50, 20),
	Vector2(72, 39), Vector2(103, 53), Vector2(113, 41), Vector2(117, 55),
	Vector2(167, 40), Vector2(169, 54), Vector2(184, 39), Vector2(214, 27),
	Vector2(300, -148), Vector2(389, -107), Vector2(447, -31), Vector2(460, -24),
	Vector2(476, -23), Vector2(485, -34), Vector2(532, 6), Vector2(601, 92),
	Vector2(666, 119), Vector2(676, 134), Vector2(688, 122), Vector2(695, 132),
]
const BANK_REEDS := [
	Vector2(120, 26), Vector2(123, 32), Vector2(125, 38), Vector2(126, 57),
	Vector2(129, 65), Vector2(136, 75), Vector2(147, 85), Vector2(156, 80),
	Vector2(151, 59), Vector2(155, 37), Vector2(153, 27), Vector2(149, 17),
]
const ROAD_BOULDERS := [
	Vector2(97, 36), Vector2(118, 61), Vector2(166, 35), Vector2(188, 58),
	Vector2(301, -158), Vector2(339, -158), Vector2(350, -131), Vector2(374, -129),
	Vector2(389, -106), Vector2(411, -118), Vector2(444, -97), Vector2(465, -48),
	Vector2(486, -42), Vector2(495, -30), Vector2(599, 94), Vector2(675, 141),
]
const GROVES := [
	[Vector2(12, -30), Vector2(26, 19), Vector2(47, 21), Vector2(57, -22),
		Vector2(84, 23), Vector2(91, -8), Vector2(103, 53), Vector2(174, 36),
		Vector2(192, 65), Vector2(231, 15), Vector2(255, -30), Vector2(284, -85)],
	[Vector2(325, -117), Vector2(366, -150), Vector2(397, -105), Vector2(439, -23),
		Vector2(467, -54), Vector2(493, -61), Vector2(519, -10), Vector2(584, 62),
		Vector2(629, 110), Vector2(714, 110)],
]

# Keep the ruin on the north side of the road so through traffic can stay on the tread.
const FANE_ARCH_OFFSET := Vector2(0, -5.5)

var geography: RefCounted
var terrain: Node3D
var inn: Node3D
var watch_bell: MeshInstance3D
var watch_beacon: Node3D
var _warned := false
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
	var house := Towns.add_house(self, ground(Vector2(-15, -12)), 2, false)
	_yard("wayfarers_rest", house)
	_resident("Mara", "Rogue", ground(places.wayfarers_rest), 0.3)
	_prop("res://assets/scenery/props/Prop_Wagon.gltf", ground(Vector2(-11, 6)), 0.8, 1.0)
	_prop("res://assets/scenery/props/Grain_Bag.glb", ground(Vector2(-1.6, -6.0)), -0.5, 0.85)
	_prop("res://assets/scenery/props/Crate_Wooden.gltf", ground(Vector2(-2.2, -6.0)), 0.2, 0.85)
	for x in [6.0, 8.4, 10.8, 13.2]:
		var root := ground(Vector2(x, -6.0))
		_box(root + Vector3.UP * 0.50, Vector3(0.16, 1.0, 0.16), WOOD)
		if x < 13.0: _box(root + Vector3(1.2, 0.52, 0), Vector3(2.4, 0.14, 0.10), OLD_WOOD)
	_waypost(ground(Vector2(4, -4)), "Wayfarer’s Rest")
	_waypost(ground(Vector2(-4.3, 5.3)), "Alder Hollow · west road")
	_lantern(ground(Vector2(-0.2, -4)), 1.6)


func _yard(id: String, house: Node3D) -> void:
	var centre: Vector2 = places[id]
	var site := Node3D.new()
	site.name = id.capitalize().replace(" ", "") + "Court"
	site.position = ground(centre)
	add_child(site)
	var art := Art.new(site)
	var yard := Yards.new(art, func(offset: Vector2): return ground(centre + offset) - site.position)
	if id == "wayfarers_rest":
		yard.inn_front(inn, Color("a24936"), Color("bb4130"), true)
		yard.inn_front(house, Color("525c55"), Color("5c7853"))
	else:
		yard.inn_front(house, Color("365f6b"), Color("438487"))
	yard.courtyard(id)
	art.finish()


func _river_bridge() -> void:
	var centre := Vector3(140, 4.8, 48)
	_box(centre - Vector3.UP * 0.36, Vector3(48, 0.72, 6.4), WOOD, true)
	RiverWorks.bridge(self, centre)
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
		RiverWorks.pass_lamp(self, point)
		_box(point + Vector3.UP * 1.0, Vector3(1.0, 2.0, 0.94), STONE, true)
		_box(point + Vector3.UP * 2.03, Vector3(1.22, 0.2, 1.10), IRON)
	_waypost(ground(places.ridge_pass + Vector2(1.0, 4.0)), "Ashspine Pass")
	_waypost(ground(Vector2(275.0, -135.6)), "Cinder Overlook · north trail")


func _fane() -> void:
	var centre: Vector2 = places.sunken_fane + FANE_ARCH_OFFSET
	var point := ground(centre)
	RiverWorks.shrine(self, point)
	_box(point + Vector3(0, 0.06, 0), Vector3(6, 0.34, 3.8), STONE, true)
	for side in [-1, 1]:
		_box(point + Vector3(side * 2, 1.8, -1.35), Vector3(1.06, 3.6, 1.5), STONE, true)
		_box(point + Vector3(side * 2, 3.6, -1.35), Vector3(1.32, 0.39, 1.72), IRON)
		_lantern(point + Vector3(side * 1.35, 0.21, 0.6))
	_box(point + Vector3(0, 4.01, -1.35), Vector3(5.45, 0.62, 1.5), STONE)
	_waypost(ground(centre + Vector2(4.0, 2.5)), "Sunken Fane")


func _tidewatch() -> void:
	var point := ground(places.tidewatch)
	var house := Towns.add_house(self, ground(places.tidewatch + Vector2(-4.5, -10.0)), 1, false, false, 1)
	_yard("tidewatch", house)
	_resident("Captain Rusk", "Ranger", point, -0.5)
	var base := ground(places.tidewatch + Vector2(6.7, -4.8))
	for side in [-1, 1]:
		_box(base + Vector3(side * 1.3, 2.7, 0), Vector3(0.44, 5.4, 0.52), WOOD, true)
	_box(base + Vector3.UP * 5.56, Vector3(3.55, 0.45, 1.83), IRON)
	watch_bell = MeshInstance3D.new()
	var bell_mesh := CylinderMesh.new()
	bell_mesh.top_radius = 0.41
	bell_mesh.bottom_radius = 0.79
	bell_mesh.height = 1.04
	watch_bell.mesh = bell_mesh
	watch_bell.material_override = _material(Color("bf9252"))
	watch_bell.position = base + Vector3.UP * 4.67
	add_child(watch_bell)
	watch_beacon = Node3D.new()
	watch_beacon.position = base + Vector3.UP * 5.85
	add_child(watch_beacon)
	var flame := Flame.create(Vector3.ZERO, 3.1)
	flame.scale = Vector3.ONE * 0.62
	watch_beacon.add_child(flame)
	watch_beacon.hide()
	_lantern(base, 1.15)
	_waypost(ground(places.tidewatch + Vector2(-3, 3)), "Tidewatch")
	_tidewatch_quay()


func _tidewatch_quay() -> void:
	var shore := ground(Vector2(667, 139.0))
	var deck := shore + Vector3(0, -0.16, 8.5)
	_box(deck, Vector3(4.0, 0.32, 18.0), WOOD, true)
	var plank := BoxMesh.new()
	plank.size = Vector3(3.90, 0.06, 0.39)
	var boards: Array[Transform3D] = []
	for index in 42:
		boards.append(Transform3D(Basis.IDENTITY, deck + Vector3(0, 0.18, (index - 20.5) * 0.43)))
	_batch("TidewatchQuayBoards", plank, boards, OLD_WOOD)
	for depth in [0.8, 6.4, 12.2, 17.0]:
		for side in [-1, 1]:
			var post := shore + Vector3(side * 1.83, -0.72, depth)
			_box(post, Vector3(0.26, 2.45, 0.27), WOOD)
	_prop("res://assets/scenery/props/Barrel.gltf", shore + Vector3(-1.32, 0.1, 1.4), 0.0, 0.78)
	_prop("res://assets/scenery/props/Crate_Wooden.gltf", shore + Vector3(1.1, 0.12, 3.8), 0.2, 0.72)
	_skiff(Vector3(670.9, 0.12, 151.7))


func _skiff(point: Vector3) -> void:
	var outline := PackedVector2Array([Vector2(0, -2.6), Vector2(0.79, -1.37), Vector2(0.83, 1.65),
		Vector2(0.58, 2.4), Vector2(-0.58, 2.4), Vector2(-0.83, 1.65), Vector2(-0.79, -1.37)])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in outline.size():
		var a := outline[index]
		var b := outline[(index + 1) % outline.size()]
		var top_a := Vector3(a.x, 0.55, a.y)
		var top_b := Vector3(b.x, 0.55, b.y)
		var keel_a := Vector3(a.x * 0.63, -0.16, a.y * 0.89)
		var keel_b := Vector3(b.x * 0.63, -0.16, b.y * 0.89)
		for vertex in [top_a, top_b, keel_b, top_a, keel_b, keel_a,
				top_b, top_a, keel_b, top_a, keel_a, keel_b]:
			tool.add_vertex(vertex)
	tool.generate_normals()
	var hull := MeshInstance3D.new()
	hull.mesh = tool.commit()
	hull.material_override = _material(Color("59645b"))
	hull.position = point
	add_child(hull)
	_box(point + Vector3.UP * 0.08, Vector3(0.94, 0.09, 3.2), WOOD)
	for z in [-0.9, 0.7]:
		_box(point + Vector3(0, 0.34, z), Vector3(1.42, 0.10, 0.32), OLD_WOOD)


func set_tidewatch_warning(active: bool) -> void:
	watch_beacon.visible = active
	if not active or _warned: return
	_warned = true
	var swing := create_tween()
	swing.tween_property(watch_bell, "rotation:z", 0.45, 0.19).set_trans(Tween.TRANS_SINE)
	swing.tween_property(watch_bell, "rotation:z", -0.37, 0.32).set_trans(Tween.TRANS_SINE)
	swing.tween_property(watch_bell, "rotation:z", 0.16, 0.28).set_trans(Tween.TRANS_SINE)
	swing.tween_property(watch_bell, "rotation:z", 0.0, 0.22).set_trans(Tween.TRANS_SINE)


func _roadside() -> void:
	var mesh := _nature_mesh("Tree_4_A_Color1.gltf")
	var trunks := StaticBody3D.new()
	trunks.name = "CopseTrunks"
	trunks.collision_mask = 0
	add_child(trunks)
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
		for tree in trees: Flora.add_trunk(trunks, tree.origin)
		_batch("RoadsideCopse", mesh, trees)
	var grasses: Array[Transform3D] = []
	var reeds: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	for centre: Vector2 in VERGE_CLUSTERS:
		for offset in [Vector2.ZERO, Vector2(1.3, 0.6), Vector2(-0.2, 1.4), Vector2(-1.5, -0.4), Vector2(0.8, -1.6)]:
			var point: Vector2 = centre + offset
			if geography.road_weight(point.x, point.y) > 0.40: continue
			var height := 1.1 + 0.35 * sin(point.x * 1.3 + point.y)
			grasses.append(Transform3D(Basis(Vector3.UP, point.y).scaled(Vector3.ONE * height), ground(point)))
	for centre: Vector2 in BANK_REEDS:
		for offset in [Vector2.ZERO, Vector2(0.8, 1.5), Vector2(-0.55, 2.5), Vector2(0.3, -1.2)]:
			var point: Vector2 = centre + offset
			reeds.append(Transform3D(Basis(Vector3.UP, point.y).scaled(Vector3(0.68, 2.1, 0.68)), ground(point)))
	for point: Vector2 in ROAD_BOULDERS:
		var size := 0.8 + 0.25 * sin(point.y)
		rocks.append(Transform3D(Basis(Vector3.UP, point.y).scaled(Vector3.ONE * size), ground(point)))
	_batch("VergeMeadow", _nature_mesh("Grass_1_A_Color1.gltf"), grasses)
	_batch("RiverRushes", _nature_mesh("Grass_2_A_Color1.gltf"), reeds)
	_batch("RoadsideStone", _nature_mesh("Rock_2_A_Color1.gltf"), rocks)


func _nature_mesh(filename: String) -> Mesh:
	var model: PackedScene = load(NATURE + filename)
	var source := model.instantiate()
	var visual: MeshInstance3D = source.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := visual.mesh
	source.free()
	return mesh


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
	label.position = at + Vector3(0, 1.79, 0.15)
	label.text = title
	label.font_size = 30
	label.pixel_size = 0.0105
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 39.0
	add_child(label)


func _lantern(at: Vector3, raise: float = 0.0) -> void:
	Evidence.lantern(self, at + Vector3.UP * raise).scale = Vector3.ONE * 0.75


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
	elif title != "RoadsideStone": batch.material_override = Art.foliage_tint()
	add_child(batch)
