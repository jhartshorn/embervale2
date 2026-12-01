extends Node3D

const CoastalPlan = preload("res://src/world/coastal_plan.gd")
const DraftMule = preload("res://src/world/draft_mule.gd")
const WOOD_TRIM = preload("res://assets/scenery/ground/stylized_wood_planks_002.png")
const WAGON_MODEL = preload("res://assets/scenery/props/Prop_Wagon.gltf")
const GRAIN_BAG = preload("res://assets/scenery/props/Grain_Bag.glb")
const DECK_WIDTH = 9.0
const DECK_THICKNESS = 0.53
const PLANK_PITCH = 0.42
const WAGON_SPEED = 4.0
const TURN_RADIUS = 2.35
const APPROACH_LENGTH = 35.0

var plan: RefCounted
var origin: Vector2
var bridge: Node3D
var wagon: Node3D
var draft_mule: Node3D
var timber_batches: Dictionary[StandardMaterial3D, SurfaceTool] = {}
static var unit_timber: BoxMesh
var elapsed := 0.0
var clock: Callable
var bridge_only := false


func configure(coastal_plan: RefCounted, world_origin: Vector2) -> void:
	var bridge_changed = plan != coastal_plan
	plan = coastal_plan
	origin = world_origin
	if bridge_changed:
		if is_instance_valid(bridge):
			remove_child(bridge)
			bridge.queue_free()
		_build_bridge()
	var local_center: Vector2 = plan.bridge_center - origin
	bridge.position = Vector3(local_center.x, CoastalPlan.ROAD_HEIGHT, local_center.y)
	if bridge_only: return
	if not is_instance_valid(wagon):
		_build_wagon()
	if clock.is_valid(): elapsed = clock.call()
	_update_wagon()


func _process(delta: float) -> void:
	if plan == null or bridge_only:
		return
	var previous := elapsed
	elapsed = clock.call() if clock.is_valid() else elapsed + delta
	_update_wagon()
	var advance := clampf(elapsed - previous, 0.0, 0.15)
	var camera := get_viewport().get_camera_3d()
	if advance > 0.0 and camera != null and camera.global_position.distance_squared_to(wagon.global_position) < 48.0 * 48.0:
		draft_mule.update_gait(WAGON_SPEED * advance, advance, true)


func wagon_position_at(seconds: float) -> Vector3:
	var turn_x: float = plan.bridge_half_span + APPROACH_LENGTH - TURN_RADIUS
	var straight_length = 2.0 * turn_x
	var turn_length = PI * TURN_RADIUS
	# Start at the middle of the eastbound lane; the two semicircles keep
	# the wagon moving through each turnaround without flipping at a stop.
	var distance = fposmod(turn_x + seconds * WAGON_SPEED, 2.0 * (straight_length + turn_length))
	var offset: Vector2
	if distance < straight_length:
		offset = Vector2(distance - turn_x, -TURN_RADIUS)
	elif distance < straight_length + turn_length:
		var angle = (distance - straight_length) / TURN_RADIUS
		offset = Vector2(turn_x + TURN_RADIUS * sin(angle), -TURN_RADIUS * cos(angle))
	elif distance < 2.0 * straight_length + turn_length:
		offset = Vector2(turn_x - (distance - straight_length - turn_length), TURN_RADIUS)
	else:
		var angle = (distance - 2.0 * straight_length - turn_length) / TURN_RADIUS
		offset = Vector2(-turn_x - TURN_RADIUS * sin(angle), TURN_RADIUS * cos(angle))
	var world_x: float = plan.bridge_center.x + offset.x
	return Vector3(world_x - origin.x, CoastalPlan.ROAD_HEIGHT, plan.road_z(world_x) + offset.y - origin.y)


func _update_wagon() -> void:
	wagon.position = wagon_position_at(elapsed)
	var tangent = wagon_position_at(elapsed + 0.025) - wagon_position_at(elapsed - 0.025)
	wagon.rotation.y = atan2(tangent.x, tangent.z)


func _build_wagon() -> void:
	wagon = Node3D.new()
	wagon.name = "Wagon"
	add_child(wagon)
	var model = WAGON_MODEL.instantiate()
	model.position.z = 1.14
	wagon.add_child(model)
	draft_mule = DraftMule.new()
	wagon.add_child(draft_mule)
	for cargo_position in [Vector3(0, 0.84, -0.4), Vector3(0, 0.84, -1.0), Vector3(0, 0.84, -1.6)]:
		var bag = GRAIN_BAG.instantiate()
		bag.position = cargo_position
		bag.scale = Vector3.ONE * 4.5
		wagon.add_child(bag)


func _build_bridge() -> void:
	bridge = Node3D.new()
	bridge.name = "CoastalBridge"
	add_child(bridge)
	var half_span: float = plan.bridge_half_span
	var length = 2.0 * half_span
	if not bridge_only:
		var deck = StaticBody3D.new()
		deck.name = "BridgeDeck"
		deck.add_to_group("hard_footstep")
		deck.collision_layer = 1
		deck.collision_mask = 0
		bridge.add_child(deck)
		var shape = BoxShape3D.new()
		shape.size = Vector3(length, DECK_THICKNESS, DECK_WIDTH)
		var collider = CollisionShape3D.new()
		collider.shape = shape
		collider.position.y = -DECK_THICKNESS * 0.5
		deck.add_child(collider)

	var frame = _wood_material(Color("685344"))
	var rails = _wood_material(Color("9c7856"))
	_box(Vector3(0.0, -0.31, 0.0), Vector3(length, 0.44, DECK_WIDTH), frame)
	_build_timber_supports(half_span, frame)
	_build_planks(half_span)
	var post_intervals = maxi(1, ceili(length / 3.3))
	for side in [-1.0, 1.0]:
		var z = side * (DECK_WIDTH * 0.5 - 0.18)
		_box(Vector3(0.0, -0.60, z), Vector3(length, 0.36, 0.38), frame)
		_box(Vector3(0.0, 0.83, z), Vector3(length, 0.14, 0.19), rails)
		_box(Vector3(0.0, 0.40, z), Vector3(length, 0.11, 0.13), rails)
		for index in post_intervals + 1:
			var x = lerpf(-half_span + 0.17, half_span - 0.17, float(index) / post_intervals)
			_box(Vector3(x, 0.41, z), Vector3(0.24, 1.11, 0.24), frame)
			if index % 3 == 0:
				_box(Vector3(x, 0.986, z), Vector3(0.30, 0.08, 0.30), rails)
	_flush_timbers()


func _build_timber_supports(half_span: float, material: StandardMaterial3D) -> void:
	var center: Vector2 = plan.bridge_center
	var pile_top = -0.63
	for span_fraction in [-0.70, -0.23, 0.23, 0.70]:
		var x = half_span * span_fraction
		_box(Vector3(x, -0.68, 0.0), Vector3(0.54, 0.36, DECK_WIDTH), material)
		for z in [-3.6, 3.6]:
			var ground: float = plan.height_at(center.x + x, center.y + z)
			# Bury the foot beneath the sampled bed so it meets the terrain
			# even where the chunk's collision mesh interpolates the bank.
			var bottom = minf(pile_top - 0.10, ground - CoastalPlan.ROAD_HEIGHT - 0.55)
			_box(Vector3(x, (pile_top + bottom) * 0.5, z), Vector3(0.46, pile_top - bottom, 0.46), material)


func _build_planks(half_span: float) -> void:
	var planks = SurfaceTool.new()
	planks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count = ceili(2.0 * half_span / PLANK_PITCH)
	var half_width = DECK_WIDTH * 0.5
	var timber = Color("eddfc7")
	for index in count:
		var start = lerpf(-half_span, half_span, float(index) / count)
		var finish = lerpf(-half_span, half_span, float(index + 1) / count)
		var a = Vector3(start, 0.0, -half_width)
		var b = Vector3(finish - 0.025, 0.0, -half_width)
		var c = Vector3(start, 0.0, half_width)
		var d = Vector3(finish - 0.025, 0.0, half_width)
		var shade = 0.88 + float((index * 17) % 19) * 0.012
		for vertex in [a, b, c, b, d, c]:
			planks.set_color(timber * shade)
			planks.set_normal(Vector3.UP)
			planks.set_uv(Vector2(vertex.x * 0.25, vertex.z * 0.20))
			planks.add_vertex(vertex)
	var material = _wood_material(Color("d5d1bc"))
	material.albedo_texture = WOOD_TRIM
	material.vertex_color_use_as_albedo = true
	var mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = planks.commit()
	mesh_instance.material_override = material
	mesh_instance.position.y = 0.015
	bridge.add_child(mesh_instance)


func _wood_material(colour: Color) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.94
	return material


func _box(center: Vector3, size: Vector3, material: StandardMaterial3D) -> void:
	if unit_timber == null:
		unit_timber = BoxMesh.new()
		unit_timber.size = Vector3.ONE
	if not timber_batches.has(material):
		timber_batches[material] = SurfaceTool.new()
	timber_batches[material].append_from(unit_timber, 0, Transform3D(Basis.from_scale(size), center))


func _flush_timbers() -> void:
	for material in timber_batches:
		var detail := MeshInstance3D.new()
		detail.mesh = timber_batches[material].commit()
		detail.material_override = material
		bridge.add_child(detail)
	timber_batches.clear()
