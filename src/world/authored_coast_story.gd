extends Node3D

const Landscape = preload("res://src/world/authored_landscape.gd")
const Terrain = preload("res://src/world/campaign_terrain.gd")
const Evidence = preload("res://src/world/evidence_props.gd")
const Flame = preload("res://src/world/torch_flame.gd")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const CREW_MODEL = preload("res://assets/kaykit/Rogue.glb")
const BARREL = preload("res://assets/scenery/props/Barrel.gltf")
const CRATE = preload("res://assets/scenery/props/Crate_Wooden.gltf")
const UNSTARTED := "unstarted"
const BRIEFED := "briefed"
const INSPECTED := "inspected"
const LIT := "lit"
const COMPLETE := "complete"
const CREW_ID := "brine_crew"
const LOG_ID := "brine_log"
const SIGNAL_ID := "brine_signal"
const CREW := Vector2(691, 133.6)
const LOG := Vector2(882.4, 115.1)
const SIGNAL := Vector2(887, 112.9)
const TOWER := Vector2(887, 108.7)
const STONE := Color("7e817d")
const DARK_STONE := Color("636b6a")
const CHALK := Color("c4c6ae")
const WOOD := Color("775b43")
const IRON := Color("39474a")
const BRONZE := Color("8e704f")
const RUST_RED := Color("9e5e48")
const GROUND_SPACING := float(Terrain.CHUNK_SIZE) / float(Terrain.COASTAL_CELLS)

# The upper road goes inland over the headland. This separate walking loop
# follows the high-water line around the bay, then climbs to the signal yard.
const SHORE_TRAIL := [
	Vector2(680, 128), Vector2(680, 139), Vector2(690, 146), Vector2(707, 149),
	Vector2(728, 148), Vector2(746, 151), Vector2(759, 152), Vector2(775, 161),
	Vector2(793, 177), Vector2(811, 191), Vector2(831, 196), Vector2(846, 195),
	Vector2(866, 177), Vector2(889, 171), Vector2(909, 170), Vector2(911, 157),
	Vector2(900, 142), Vector2(886, 136), Vector2(881, 126), Vector2(880, 116),
]
const TRAIL_CAIRNS := [
	Vector2(682.5, 141.5), Vector2(706.5, 151.1), Vector2(731.5, 151.0),
	Vector2(758.5, 154.2), Vector2(778.8, 166.2), Vector2(805.0, 189.2),
	Vector2(831.0, 198.4), Vector2(854.5, 191.0), Vector2(879.3, 176.0),
	Vector2(905.2, 172.0), Vector2(908.4, 150.4), Vector2(893.0, 141.6),
	Vector2(884.3, 129.5), Vector2(881.7, 119.5),
]

var geography: RefCounted
var _state := UNSTARTED
var _positions := {}
var _materials := {}
var _beacon_glow: Node3D
var _crew_lamp: Node3D
var _shutter: MeshInstance3D
var _lever: MeshInstance3D
var _colliders: StaticBody3D


func _ready() -> void:
	_colliders = StaticBody3D.new()
	_colliders.name = "CoastStoryCollision"
	_colliders.collision_mask = 0
	add_child(_colliders)
	_positions = {CREW_ID: _ground(CREW), LOG_ID: _ground(LOG), SIGNAL_ID: _ground(SIGNAL)}
	_build_crew()
	_build_brine_head()
	_build_shore_trail()
	set_state(_state)


func targets(state: String) -> Array[Dictionary]:
	if _positions.is_empty(): return []
	var crew_prompt := "Speak to Iona"
	if state == LIT: crew_prompt = "Tell Iona the light is burning"
	var signal_prompt := "Inspect the signal lamp"
	if state == INSPECTED: signal_prompt = "Replace the wick and light the signal"
	return [
		_target(CREW_ID, crew_prompt),
		_target(LOG_ID, "Read the signal keeper’s log"),
		_target(SIGNAL_ID, signal_prompt),
	]


func act(state: String, id: String) -> Dictionary:
	if state.is_empty(): state = UNSTARTED
	match id:
		CREW_ID:
			match state:
				LIT:
					return _reply(COMPLETE, "Iona", "I saw the light from here. My brother knows he can bring the boats through Brine Narrows now. I’ve put a lamp on the shore trail for anyone coming back on foot.")
				COMPLETE:
					return _reply(state, "Iona", "The light’s holding. I’ll stay here until the last boat is through the Narrows.")
				INSPECTED:
					return _reply(state, "Iona", "A soaked wick would do it. There’s always a spare in the box below the lamp. The keeper made me pack it myself.")
				_:
					return _reply(BRIEFED, "Iona", "The boats are waiting off Brine Head. Their signal went out in the rain. Follow the road east from the bell and look for the copper roof. The keeper leaves a log on the stand beside the tower.")
		LOG_ID:
			var next := state if state == LIT or state == COMPLETE else INSPECTED
			return _reply(next, "Signal keeper’s log", "Rain came down the open shutter. Wick soaked through. There’s a dry one in the box beside the lever. Close the shutter on the landward side before you strike a light.")
		SIGNAL_ID:
			match state:
				INSPECTED:
					return _reply(LIT, "", "You fit the dry wick and close the shutter. A warm light reaches Brine Narrows. The white cairns mark a shore trail back to Iona at Tidewatch.")
				LIT, COMPLETE:
					return _reply(state, "", "The signal is burning steadily. Its light falls across the passage into Tidewatch.")
				_:
					return _reply(state, "", "The wick is black and wet. The keeper’s log is open on the stand beside the tower.")
	return _reply(state, "", "")


func set_state(state: String) -> void:
	_state = UNSTARTED if state.is_empty() else state
	if _beacon_glow == null: return
	var burning := _state == LIT or _state == COMPLETE
	_beacon_glow.visible = burning
	_crew_lamp.visible = _state == COMPLETE
	_shutter.rotation.y = 0.0 if burning else -0.94
	_lever.rotation.z = 0.52 if burning else -0.52


func _target(id: String, prompt: String) -> Dictionary:
	return {"id": id, "prompt": prompt, "position": to_global(_positions[id])}


static func _reply(state: String, speaker: String, message: String) -> Dictionary:
	return {"state": state, "speaker": speaker, "message": message}


func _build_crew() -> void:
	var actor: Node3D = CREW_MODEL.instantiate()
	actor.name = "Iona"
	actor.position = _positions[CREW_ID]
	actor.rotation.y = -1.05
	actor.scale = Vector3.ONE * 0.79
	SkinnedModel.batch(actor)
	add_child(actor)
	for visual: GeometryInstance3D in actor.find_children("*", "GeometryInstance3D", true, false):
		visual.visibility_range_end = 72.0
	_prop(CRATE, _ground(Vector2(693.1, 135.2)), 0.24, 0.84)
	_prop(BARREL, _ground(Vector2(692.0, 136.0)), -0.17, 0.68)
	for post: Vector2 in [Vector2(689.1, 137.0), Vector2(693.4, 137.0)]:
		_box(_ground(post) + Vector3.UP * 0.96, Vector3(0.13, 1.92, 0.13), WOOD)
	var rack := _ground(Vector2(691.25, 137.0))
	_box(rack + Vector3.UP * 1.81, Vector3(4.36, 0.10, 0.12), WOOD)
	_box(rack + Vector3(-1.15, 1.42, 0.06), Vector3(0.94, 0.69, 0.06), RUST_RED)
	_box(rack + Vector3(0.4, 1.22, 0.07), Vector3(1.37, 1.10, 0.06), Color("a89c83"))
	var lamp_post := _ground(Vector2(682.3, 139.0))
	_box(lamp_post + Vector3.UP * 0.79, Vector3(0.13, 1.58, 0.13), WOOD)
	_crew_lamp = Node3D.new()
	_crew_lamp.name = "TidewatchTrailLamp"
	_crew_lamp.position = lamp_post + Vector3.UP * 1.55
	add_child(_crew_lamp)
	var flame := Flame.create(Vector3.ZERO, 4.0)
	flame.scale = Vector3.ONE * 0.32
	_crew_lamp.add_child(flame)
	_sign(Vector2(676.1, 137.3), "Shore trail to Brine Head")
	_sign(Vector2(698.8, 124.3), "Brine Head  →")


func _build_brine_head() -> void:
	var base := _ground(TOWER)
	_cylinder(base + Vector3.UP * 0.12, 1.96, 2.24, 0.70, DARK_STONE)
	_cylinder(base + Vector3.UP * 2.12, 1.43, 1.83, 4.16, STONE)
	for height in [0.55, 1.44, 2.44, 3.40]:
		var radius: float = lerpf(1.85, 1.47, height / 4.16)
		_cylinder(base + Vector3.UP * height, radius, radius + 0.08, 0.11, DARK_STONE)
	_cylinder(base + Vector3.UP * 4.25, 1.72, 1.57, 0.28, CHALK)
	_solid(base + Vector3.UP * 2.10, Vector3(3.12, 4.2, 3.12))
	_box(base + Vector3(0, 0.86, 1.64), Vector3(0.96, 1.73, 0.19), IRON)
	_box(base + Vector3(-0.2, 0.90, 1.78), Vector3(0.08, 0.10, 0.15), BRONZE)
	for side in 6:
		var rim := Vector2.from_angle(float(side) * TAU / 6.0) * 1.19
		_box(base + Vector3(rim.x, 4.93, rim.y), Vector3(0.13, 1.16, 0.13), IRON)
	_cylinder(base + Vector3.UP * 5.75, 0.22, 1.76, 0.75, BRONZE)
	_cylinder(base + Vector3.UP * 6.21, 0.08, 0.12, 0.31, IRON)
	_cylinder(base + Vector3.UP * 4.46, 0.60, 0.85, 0.24, IRON)
	_shutter = _box(base + Vector3(0, 4.99, -1.10), Vector3(1.70, 0.96, 0.13), BRONZE)
	_shutter.name = "LandwardStormShutter"
	_beacon_glow = Node3D.new()
	_beacon_glow.name = "BrineHeadSignal"
	_beacon_glow.position = base + Vector3.UP * 4.55
	add_child(_beacon_glow)
	var flame := Flame.create(Vector3.ZERO, 2.2)
	flame.scale = Vector3(1.35, 1.20, 1.35)
	_beacon_glow.add_child(flame)
	var workbench: Vector3 = _positions[LOG_ID]
	_box(workbench + Vector3.UP * 0.44, Vector3(1.22, 0.82, 0.7), WOOD)
	_box(workbench + Vector3.UP * 0.89, Vector3(1.55, 0.13, 0.9), DARK_STONE)
	Evidence.build(self, workbench + Vector3.UP * 0.97, "ledger")
	var control: Vector3 = _positions[SIGNAL_ID]
	_box(control + Vector3.UP * 0.43, Vector3(0.37, 0.86, 0.36), DARK_STONE)
	_box(control + Vector3.UP * 0.93, Vector3(0.43, 0.16, 0.34), IRON)
	_lever = _box(control + Vector3(0.16, 1.16, 0), Vector3(0.10, 0.43, 0.11), BRONZE)
	_prop(CRATE, control + Vector3(0.86, 0, 0), -0.23, 0.62)
	_prop(BARREL, _ground(Vector2(884.6, 111.0)), 0.3, 0.68)
	_sign(Vector2(877.2, 122.6), "Tidewatch  ·  Shore trail")
	_build_lookout()


func _build_lookout() -> void:
	var railing := [Vector2(871.0, 124.5), Vector2(870.9, 128.2), Vector2(874.5, 129.5), Vector2(878.4, 129.0)]
	var last := Vector3.INF
	for point: Vector2 in railing:
		var base := _ground(point)
		_box(base + Vector3.UP * 0.59, Vector3(0.19, 1.18, 0.19), WOOD)
		var top := base + Vector3.UP * 0.88
		if last.is_finite():
			_rail(last, top)
			_rail(last - Vector3.UP * 0.34, top - Vector3.UP * 0.34, false)
		last = top
	var bench := _ground(Vector2(874.6, 126.0))
	for side: int in [-1, 1]:
		_box(bench + Vector3(side * 0.7, 0.23, 0), Vector3(0.27, 0.46, 0.48), DARK_STONE)
	_box(bench + Vector3.UP * 0.48, Vector3(1.86, 0.15, 0.58), WOOD)


static func shore_path() -> PackedVector2Array:
	var path := PackedVector2Array([SHORE_TRAIL[0]])
	for index in range(1, SHORE_TRAIL.size()):
		var start: Vector2 = SHORE_TRAIL[index - 1]
		var end: Vector2 = SHORE_TRAIL[index]
		var before: Vector2 = SHORE_TRAIL[maxi(0, index - 2)]
		var after: Vector2 = SHORE_TRAIL[mini(SHORE_TRAIL.size() - 1, index + 1)]
		var steps := ceili(start.distance_to(end) / 1.5)
		for step in range(1, steps + 1):
			path.append(start.cubic_interpolate(end, before, after, float(step) / float(steps)))
	return path


func _build_shore_trail() -> void:
	var path := shore_path()
	var trail := SurfaceTool.new()
	trail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := [Color("a6987e"), Color("bbaa8c"), Color("b5a687"), Color("a2957e")]
	var widths := [-1.54, -0.47, 0.49, 1.56]
	var stride := widths.size()
	for index in path.size():
		var across := (path[mini(index + 1, path.size() - 1)] - path[maxi(0, index - 1)]).normalized().orthogonal()
		var variation := 0.90 + sin(index * 2.23) * 0.05
		for column in stride:
			trail.set_color(tint[column] * variation)
			trail.set_normal(Vector3.UP)
			trail.set_uv(Vector2(widths[column], 0))
			trail.add_vertex(_ground(path[index] + across * float(widths[column])) + Vector3.UP * 0.11)
	for row in path.size() - 1:
		for column in stride - 1:
			var a := row * stride + column
			var b := a + 1
			var c := a + stride
			var d := c + 1
			for vertex: int in [a, b, c, b, d, c]: trail.add_index(vertex)
	var trail_material := Landscape.shore_trail()
	_visual("ShoreTrail", trail.commit(), Vector3.ZERO, trail_material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cairns()


func _cairns() -> void:
	var groups: Array[MultiMeshInstance3D] = []
	var profiles := [Vector2(0.36, 0.30), Vector2(0.26, 0.18), Vector2(0.15, 0.22)]
	for tier in profiles.size():
		var profile: Vector2 = profiles[tier]
		var stone := CylinderMesh.new()
		stone.radial_segments = 5
		stone.rings = 0
		stone.top_radius = profile.x * 0.67
		stone.bottom_radius = profile.x
		stone.height = profile.y
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.mesh = stone
		group.instance_count = TRAIL_CAIRNS.size()
		var batch := MultiMeshInstance3D.new()
		batch.name = "ShoreCairnCourse%d" % tier
		batch.multimesh = group
		batch.material_override = _material(CHALK if tier == 2 else DARK_STONE)
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		groups.append(batch)
	var heights := [0.10, 0.33, 0.52]
	for index in TRAIL_CAIRNS.size():
		var base := _ground(TRAIL_CAIRNS[index])
		for tier in groups.size():
			var basis := Basis(Vector3.UP, float(index) * 0.8 + float(tier) * 0.5)
			groups[tier].multimesh.set_instance_transform(index, Transform3D(basis, base + Vector3.UP * float(heights[tier])))


func _ground(point: Vector2) -> Vector3:
	# Match the 4 m terrain collision triangles for props on sloped ground.
	var cell := (point / GROUND_SPACING).floor() * GROUND_SPACING
	var within := (point - cell) / GROUND_SPACING
	var east := cell.x + GROUND_SPACING
	var south := cell.y + GROUND_SPACING
	var b: float = geography.height_at(east, cell.y)
	var c: float = geography.height_at(cell.x, south)
	var height: float
	if within.x + within.y <= 1.0:
		var a: float = geography.height_at(cell.x, cell.y)
		height = a * (1.0 - within.x - within.y) + b * within.x + c * within.y
	else:
		var d: float = geography.height_at(east, south)
		height = d * (within.x + within.y - 1.0) + b * (1.0 - within.y) + c * (1.0 - within.x)
	return Vector3(point.x, height, point.y)


func _rail(from: Vector3, to: Vector3, solid: bool = true) -> void:
	var centre := from.lerp(to, 0.5)
	var size := Vector3(0.13, 0.13, from.distance_to(to))
	var basis := Basis.looking_at(to - from)
	var rail := _box(centre, size, WOOD)
	rail.basis = basis
	if solid: _solid(centre, size + Vector3.UP * 0.28, basis)


func _sign(at: Vector2, copy: String) -> void:
	var base := _ground(at)
	_box(base + Vector3.UP * 0.83, Vector3(0.12, 1.66, 0.12), WOOD)
	_box(base + Vector3.UP * 1.40, Vector3(1.87, 0.40, 0.16), WOOD)
	var label := Label3D.new()
	label.position = base + Vector3.UP * 1.77
	label.text = copy
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 27
	label.outline_size = 6
	label.pixel_size = 0.011
	label.visibility_range_end = 35.0
	add_child(label)


func _prop(scene: PackedScene, at: Vector3, yaw: float, size: float) -> void:
	var node: Node3D = scene.instantiate()
	node.position = at
	node.rotation.y = yaw
	node.scale = Vector3.ONE * size
	add_child(node)


func _cylinder(at: Vector3, top: float, bottom: float, height: float, colour: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 8
	mesh.rings = 0
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	_visual("SignalTower", mesh, at, _material(colour))


func _box(at: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _visual("ShoreDetail", mesh, at, _material(colour))


func _solid(at: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var collision := CollisionShape3D.new()
	collision.transform = Transform3D(basis, at)
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	_colliders.add_child(collision)


func _visual(title: String, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var detail := MeshInstance3D.new()
	detail.name = title
	detail.mesh = mesh
	detail.position = at
	detail.material_override = material
	add_child(detail)
	return detail


func _material(colour: Color) -> StandardMaterial3D:
	if not _materials.has(colour):
		var result := StandardMaterial3D.new()
		result.albedo_color = colour
		result.roughness = 0.89
		_materials[colour] = result
	return _materials[colour]
