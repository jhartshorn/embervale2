extends Node3D

const Residents = preload("res://src/world/campaign_npcs.gd")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const Dressing = preload("res://src/world/valley_dressing.gd")
const WAGON = preload("res://assets/scenery/props/Prop_Wagon.gltf")
const BAG = preload("res://assets/scenery/props/Grain_Bag.glb")
const BARREL = preload("res://assets/scenery/props/Barrel.gltf")
const CRATE = preload("res://assets/scenery/props/Crate_Wooden.gltf")
const ESCORT_SPEED := 3.0
const LEASH := 7.0
const LIGHT_RADIUS := 2.1
const BOTH := 3
# Each crack runs from the common source across the crew's route. Use the
# same polyline for the glow, the spreading tip and the lantern's reach.
const CRACKS := [
	[Vector2(8, 6), Vector2(6.1, 5.1), Vector2(6.5, 4.1), Vector2(5.1, 3.3),
		Vector2(5.7, 2.1), Vector2(5.2, 0.4), Vector2(5.7, -0.5), Vector2(4.6, -2.2)],
	[Vector2(8, 6), Vector2(9.8, 5.2), Vector2(9.2, 4.5), Vector2(10.8, 3.6),
		Vector2(10.1, 2.8), Vector2(10.6, 1.8), Vector2(10, 0.1), Vector2(11.3, -1.7)],
]

var world: Node3D
var crew := Node3D.new()
var sign_text: Label3D
var completion: Area3D
var progress := 0.0
var plan := ""
var outcome := ""
var mended := 0
var _animators: Array[AnimationPlayer] = []
var _cracks: Array[Node3D] = []
var _pulse: MeshInstance3D
var _spread := 0.0


static func finish_offset(assignment: String) -> Vector3:
	return Vector3(17, 0, 1.5) if assignment == "refuge" else Vector3(12, 0, 4)


func _ready() -> void:
	name = "ThornrestRelief"
	add_child(crew)
	_add_traveller("Ranger", Vector3.ZERO, 0.68)
	if world.session.data.thornrest_work.plan == "refuge":
		_add_traveller("Mage", Vector3(-1.25, 0, -0.65), 0.61)
		_add_traveller("Rogue", Vector3(-1.15, 0, 0.65), 0.47)
	else:
		_build_fault()
	completion = Area3D.new()
	completion.collision_mask = 0
	completion.monitoring = false
	completion.set_meta("interaction", {"kind": "thornrest_finish", "id": "thornrest_finish", "prompt": "Check the Thornrest crew"})
	var volume := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.85
	volume.shape = sphere
	completion.add_child(volume)
	add_child(completion)
	sign_text = Label3D.new()
	sign_text.position = Vector3.UP * 1.4
	sign_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_text.font_size = 27
	sign_text.pixel_size = 0.013
	sign_text.outline_size = 9
	sign_text.modulate = Color("f6dc9c")
	completion.add_child(sign_text)
	refresh()
	_build_roadside()


func _build_roadside() -> void:
	# Keep the shelter and spilled cargo north of the walking line. All pieces
	# are visual only, grouped by material for the life of the streamed site.
	var parts := Node3D.new()
	add_child(parts)
	var shelter := _ground(Vector3(15.7, 0, -3.45))
	Dressing.paving(parts, shelter + Vector3(0, 0.035, 1.5), Vector2(7.4, 7.2), 2)
	Dressing.paving(parts, _ground(Vector3(0, 0, 0)) + Vector3.UP * 0.032, Vector2(5.5, 4.6), 2)
	# The two rifts cut right across the old cobbled track between the refuges.
	Dressing.paving(parts, _ground(Vector3(8.0, 0, 0.68)) + Vector3.UP * 0.018, Vector2(20.0, 3.6), 2)
	var wood := Color("694431")
	var canvas := Color("307d76")
	var linen := Color("ffe1a1")
	for side in [-1, 1]:
		for end in [-1, 1]:
			var corner := shelter + Vector3(2.18 * side, 0, 1.38 * end)
			_piece(parts, corner + Vector3.UP * 1.16, Vector3(0.17, 2.5, 0.17), wood)
			_piece(parts, corner + Vector3.UP * 2.04, Vector3(0.25, 0.18, 0.25), linen)
		# Canvas falls from the ridge towards the front and back of the awning.
		for panel in range(-3, 4):
			var centre := shelter + Vector3(panel * 0.72, 2.67, side * 0.91)
			var cloth := canvas if absi(panel) != 2 else linen
			_piece(parts, centre, Vector3(0.722, 0.08, 2.02), cloth).rotation.x = side * 0.43
			_piece(parts, centre + Vector3(0, -0.55, side * 0.91), Vector3(0.72, 0.33, 0.075), cloth)
	_piece(parts, shelter + Vector3.UP * 3.08, Vector3(5.45, 0.14, 0.15), wood)
	_piece(parts, shelter + Vector3(0, 0.8, -1.4), Vector3(4.42, 1.6, 0.12), canvas)
	for bed in [-0.86, 0.86]:
		var foot := shelter + Vector3(bed, 0.23, 0.62)
		_piece(parts, foot, Vector3(1.22, 0.32, 2.2), wood)
		_piece(parts, foot + Vector3.UP * 0.22, Vector3(1.12, 0.17, 2.08), linen)
		_piece(parts, foot + Vector3(0, 0.3, 0.5), Vector3(1.18, 0.085, 1.08), Color("bd6647"))
	_prop(parts, BARREL, Vector3(18.6, 0, -2.3), 0.84, -0.14)
	_prop(parts, CRATE, Vector3(19.2, 0, -3.4), 0.9, 0.25)
	var wagon := _prop(parts, WAGON, Vector3(3.4, 0, -4.3), 1.0, 1.1)
	wagon.position.y += 0.22
	wagon.rotation.z = 0.29
	for point in [Vector3(2.9, 0, -2.55), Vector3(1.8, 0, -3.05), Vector3(4.2, 0, -2.9)]:
		_prop(parts, BAG, point, 4.2, point.x * 1.8)
	Dressing.merge_walls(self, [parts], "ThornrestCamp")


func _piece(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	piece.mesh = box
	piece.position = at
	piece.material_override = Dressing.material(tint)
	parent.add_child(piece)
	return piece


func _prop(parent: Node3D, source: PackedScene, at: Vector3, size: float, yaw: float) -> Node3D:
	var prop: Node3D = source.instantiate()
	prop.position = _ground(at)
	prop.scale = Vector3.ONE * size
	prop.rotation.y = yaw
	parent.add_child(prop)
	return prop


func _add_traveller(role: String, offset: Vector3, size: float) -> void:
	var model: Node3D = Residents.MODEL_SCENES[role].instantiate()
	SkinnedModel.batch(model)
	model.scale = Vector3.ONE * size
	model.position = offset
	model.rotation.y = PI / 2.0
	crew.add_child(model)
	var animator := AnimationPlayer.new()
	model.add_child(animator)
	animator.add_animation_library("", Residents._library())
	animator.play("Idle_A")
	_animators.append(animator)


func refresh() -> void:
	var record: Dictionary = world.session.data.get("thornrest_work", {})
	plan = record.get("plan", "")
	outcome = record.get("outcome", "")
	progress = 1.0 if outcome == "completed" else float(record.get("progress", 0.0))
	mended = BOTH if outcome == "completed" and plan == "anchor" else int(record.get("mended", 0))
	completion.position = _ground(finish_offset(plan)) + Vector3.UP
	completion.collision_layer = 8 if outcome.is_empty() and not plan.is_empty() else 0
	crew.visible = outcome.is_empty() or outcome == "completed"
	_place_crew()
	_update_sign()
	_update_fault()


func ready_to_finish() -> bool:
	return outcome.is_empty() and not plan.is_empty() and progress >= 1.0 and (plan == "refuge" or mended == BOTH)


func _player_feet() -> Vector2:
	var player := to_local(world.player.global_position)
	return Vector2(player.x, player.z)


func guidance() -> Dictionary:
	if plan.is_empty() or not outcome.is_empty() or ready_to_finish(): return {}
	var feet := _player_feet()
	if plan == "refuge":
		if feet.distance_to(Vector2(crew.position.x, crew.position.z)) > LEASH:
			return {"name": "Waiting families", "position": crew.global_position, "action": "Go back for the families"}
		return {"name": "Thornrest shelter", "position": completion.global_position, "action": "Lead the families. Stay close."}
	if mended == BOTH:
		return {"name": "East road marker", "position": completion.global_position, "action": "Meet the crew across the road"}
	var hits := _in_reach(feet)
	var nearest := Vector2.INF
	for index in CRACKS.size():
		if mended & (1 << index): continue
		var point := _closest(index, feet)
		if point.distance_to(feet) < nearest.distance_to(feet): nearest = point
	var destination := to_global(_surface(nearest))
	if hits == 0:
		return {"name": "Thornrest road", "position": destination,
			"action": "Approach either crack" if mended == 0 else "Reach the other crack"}
	return {"name": "Thornrest road", "position": destination, "input": "lantern",
		"action": "Mend both cracks at once" if hits == BOTH else "Mend the crack with your lantern"}


func _closest(index: int, feet: Vector2) -> Vector2:
	var points: Array = CRACKS[index]
	var nearest: Vector2 = points[0]
	for end in range(1, points.size()):
		var point := Geometry2D.get_closest_point_to_segment(feet, points[end - 1], points[end])
		if point.distance_squared_to(feet) < nearest.distance_squared_to(feet): nearest = point
	return nearest


func _in_reach(feet: Vector2) -> int:
	var hits := 0
	for index in CRACKS.size():
		if feet.distance_to(_closest(index, feet)) <= LIGHT_RADIUS: hits |= (1 << index)
	return hits & ~mended


func raise_lantern() -> bool:
	if plan != "anchor" or not outcome.is_empty() or mended == BOTH: return false
	var feet := _player_feet()
	var hits := _in_reach(feet)
	if hits == 0:
		if feet.distance_to(CRACKS[0][0]) > 13.0: return false
		world.app.toast("Move closer to a glowing crack. Light reaches both where they meet.")
		return true
	mended |= hits
	world.session.data.thornrest_work.mended = mended
	world.app.autosave_pending = true
	_pulse.position = _surface(feet) + Vector3.UP * 0.22
	_pulse.scale = Vector3.ONE * 0.2
	_pulse.show()
	_update_fault()
	_update_sign()
	if world.app.audio != null:
		world.app.audio.tone(660.0 if mended == BOTH else 440.0, 0.62, 0.4)
	world.app.toast("Both cracks close in one flash!" if hits == BOTH else (
		"The road is whole. The crew can cross!" if mended == BOTH else "One crack sealed. The other is still spreading."), true)
	return true


func _physics_process(delta: float) -> void:
	if not world.spawn_checked or not world.app.playing() or plan.is_empty() or not outcome.is_empty(): return
	if plan == "anchor": _advance_light(delta)
	var previous := progress
	if progress < 1.0:
		if plan == "refuge":
			var feet := _player_feet()
			var close := feet.distance_to(Vector2(crew.position.x, crew.position.z)) <= LEASH
			var destination := finish_offset(plan)
			var ahead := feet.x > crew.position.x + 0.8 or feet.distance_to(Vector2(destination.x, destination.z)) <= 2.8
			if close and ahead: progress = minf(1.0, progress + delta * ESCORT_SPEED / 14.0)
		else:
			# Each open crack stops the crew just short of its edge, in either repair order.
			var limit := 0.12 if not (mended & 1) else (0.66 if mended != BOTH else 1.0)
			progress = minf(limit, progress + delta * ESCORT_SPEED / 9.0)
	var moving := progress > previous
	var clip := "Walking_A" if moving else "Idle_A"
	for animator in _animators:
		if animator.current_animation != clip: animator.play(clip, 0.15)
	if moving:
		world.session.data.thornrest_work.progress = progress
		if floori(previous * 4.0) != floori(progress * 4.0):
			world.app.autosave_pending = true
		_place_crew()
		if ready_to_finish(): _update_sign()


func _place_crew() -> void:
	var start := Vector3(3.0, 0, -0.5)
	var finish := finish_offset(plan) + Vector3(0, 0, -1.6)
	crew.position = _ground(start.lerp(finish, progress))


func _ground(point: Vector3) -> Vector3:
	var actual := to_global(point)
	point.y = world.terrain.height_at(actual.x, actual.z) - global_position.y
	return point


func _surface(point: Vector2) -> Vector3:
	return _ground(Vector3(point.x, 0, point.y))


func _update_sign() -> void:
	match outcome:
		"completed":
			sign_text.text = "THORNREST · FAMILIES IN SHELTER" if plan == "refuge" else "THORNREST · ROAD MENDED"
		"failed", "withdrawn":
			sign_text.text = "THORNREST · CREW HAS FALLEN BACK"
		_:
			if plan == "refuge":
				sign_text.text = "THORNREST SHELTER · CHECK THE CREW" if ready_to_finish() else "THORNREST SHELTER · STAY CLOSE"
			elif mended == BOTH:
				sign_text.text = "CHECK THE CREW" if ready_to_finish() else "ROAD MENDED"
			else:
				sign_text.text = "LIGHT THE CRACKS" if mended == 0 else "ONE CRACK LEFT"


func _build_fault() -> void:
	# A dark rim keeps the hot seam readable on pale stones and at midday.
	var rim := _glow(Color("331c36"))
	var fire := _glow(Color("ff7049"))
	var gold := _glow(Color("ffdf7f"))
	var rock := Dressing.material(Color("70564a"), Dressing.STONE)
	for path: Array in CRACKS:
		var branch := Node3D.new()
		add_child(branch)
		_cracks.append(branch)
		for index in range(1, path.size()):
			var start := _surface(path[index - 1])
			var end := _surface(path[index])
			var segment := Node3D.new()
			segment.position = start
			branch.add_child(segment)
			segment.look_at(to_global(end))
			var length := start.distance_to(end)
			for edge in [true, false]:
				var stripe := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(0.46 if edge else 0.16, 0.06, length + 0.1)
				stripe.mesh = box
				stripe.position = Vector3(0, 0.083 if edge else 0.13, -0.5 * length)
				stripe.material_override = rim if edge else fire
				stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				segment.add_child(stripe)
			# Lift broken stones along alternating lips of the fault.
			var stone := MeshInstance3D.new()
			var slab := BoxMesh.new()
			var side := -1.0 if index % 2 == 0 else 1.0
			slab.size = Vector3(0.48, 0.3, length * 0.62)
			stone.mesh = slab
			stone.material_override = rock
			stone.position = Vector3(0.49 * side, 0.06, -length * 0.48)
			stone.rotation = Vector3(0.16 * side, 0.1, -0.5 * side)
			segment.add_child(stone)
		var spark := MeshInstance3D.new()
		var shard := CylinderMesh.new()
		shard.top_radius = 0
		shard.bottom_radius = 0.24
		shard.height = 0.85
		shard.radial_segments = 5
		spark.mesh = shard
		spark.material_override = gold
		branch.add_child(spark)
	_pulse = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.95
	ring.outer_radius = 1.05
	ring.rings = 32
	ring.ring_segments = 5
	_pulse.mesh = ring
	_pulse.material_override = gold
	_pulse.hide()
	add_child(_pulse)


func _glow(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	return material


func _update_fault() -> void:
	for index in _cracks.size():
		_cracks[index].visible = outcome.is_empty() and not (mended & (1 << index))
	if _pulse != null and not outcome.is_empty(): _pulse.hide()


func _advance_light(delta: float) -> void:
	var motion: float = world.app.settings.get("bob", 1.0)
	if _pulse.visible:
		_pulse.scale += Vector3.ONE * 5.0 * delta
		if motion <= 0.0 or _pulse.scale.x >= LIGHT_RADIUS: _pulse.hide()
	if mended == BOTH: return
	var steps: int = CRACKS[0].size() - 1
	_spread = fposmod(_spread + delta * 3.1, float(steps))
	for index in _cracks.size():
		if not _cracks[index].visible: continue
		var spark: MeshInstance3D = _cracks[index].get_child(-1)
		var path: Array = CRACKS[index]
		var step := floori(_spread) if motion > 0.0 else 0
		var start: Vector2 = path[step]
		var point := start.lerp(path[step + 1], _spread - step if motion > 0.0 else 0.0)
		spark.position = _surface(point) + Vector3.UP * 0.55
