extends Node3D
## The pilot gate decision and its physical consequences. The defence is a
## single checkpoint encounter. Retreating never commits a partial outcome.
const Quest := preload("res://src/game/authored_quest.gd")
const Patrols := preload("res://src/world/authored_patrols.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const Landscape := preload("res://src/world/authored_landscape.gd")
const Boat := preload("res://src/world/authored_fishing_boat.gd")
const Evidence := preload("res://src/world/evidence_props.gd")
const GATE := Vector2(-1038, 192)
const CUT := Vector2(-584, 292)
const BANK := Vector2(8, -2.3)
const FLOOD := Vector2(6.0, 5.0)
const DEFEND := "Defend the narrow channel"
const RELEASE := "Open wide and flood the causeway"

var world: Node3D
var attackers: Array[CharacterBody3D] = []
var wave := 0
var _village: Node3D
var _ferry: Node3D
var _family: Node3D
var _water: Node3D
var _last_state := ""
var _sample := 0.0


func _ready() -> void:
	refresh()


func _outcome() -> String:
	return world.session.tales.get("flood", "")


func refresh() -> void:
	var state := _outcome()
	if state == "" and world.session.quest.stage == Quest.MIRECROSS_PILOT: state = "alarm"
	var here: Vector2 = world.global_map_point()
	if state != "" and here.distance_squared_to(GATE) < 85.0 ** 2:
		if not _village: _build_village(state)
		elif _last_state == "alarm" and state != _last_state: _rescue()
	elif _village:
		_village.queue_free()
		_village = null
	if state == "wide" and here.distance_squared_to(CUT) < 80.0 ** 2:
		if not _ferry: _build_ferry()
	elif _ferry:
		_ferry.queue_free()
		_ferry = null
	_last_state = state


func operate() -> void:
	if wave == 3:
		_finish("held")
	elif wave > 0:
		world.app.toast("Keep the Hollowed away from the wheel.")
	else:
		var words := "See the family on the roof? Open wide and we lose the causeway. Or keep the Hollowed off me while I drain it slowly."
		if world.session.side_quests.get("missing_rung", {}).get("result") == "done":
			words += " Your new pin will hold the punt."
		world.app.story_choice("Nole Reedcutter", words, {
			RELEASE: _finish.bind("wide"), DEFEND: _defend,
		})


func _defend() -> void:
	if wave != 0 or world.session.quest.stage != Quest.MIRECROSS_PILOT: return
	world.reset_patrols()
	_spawn(1)
	world.app.toast("Hold the wheel · First wave. Stay by the gate!")


func _spawn(index: int) -> void:
	wave = index
	world.app.ambience.bell(0.86 + wave * 0.13)
	var foe := Patrols.Hunter.new()
	# This stand, like a camp ambush, never writes to the road patrol ledger.
	# Leave encounter_rules unset so this foe can engage within the refuge.
	foe.camp = true
	foe.world = world
	foe.id = "sluice_%d" % index
	foe.kind = "skirmisher" if index == 1 else "charger"
	var approach := GATE + (Vector2(0.8, -6.4) if index == 1 else Vector2(-4.2, 4.4))
	foe.position = to_global(world.surface.ground(approach, 0.22))
	world.add_child(foe)
	world.enemies.append(foe)
	attackers.append(foe)
	foe._remember_target(world.player.global_position)


func shift_origin(shift: Vector3) -> void:
	for foe in attackers:
		if is_instance_valid(foe): foe.shift_origin(shift)


func _physics_process(delta: float) -> void:
	if not world.app.playing(): return
	_sample -= delta
	if _sample > 0: return
	_sample = 0.18
	refresh()
	if wave < 1 or wave >= 3: return
	if world.home or world.global_map_point().distance_to(GATE) > 16.0:
		for foe in attackers:
			if is_instance_valid(foe):
				world.enemies.erase(foe)
				foe.queue_free()
		attackers.clear()
		wave = 0
		world.app.toast("Nole closed the channel. Return to the wheel to try again.")
		return
	var current := attackers.back() as CharacterBody3D
	if is_instance_valid(current) and current.hp > 0: return
	if wave == 1:
		_spawn(2)
		world.app.toast("Last wave · A charger from the reeds!")
	else:
		wave = 3
		world.app.toast("The channel is clear. Secure the wheel.")


func _finish(outcome: String) -> void:
	if world.session.quest.stage != Quest.MIRECROSS_PILOT: return
	world.app._commit_interaction(Quest.MIRECROSS_PILOT, "", {"flood": outcome})
	if _outcome() == outcome:
		wave = 0
		world.app.ambience.bell(1.2)


func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _ferry:
		for side in [-1, 1]:
			result.append({"id": "tale_punt_w" if side < 0 else "tale_punt_e", "prompt": "Cross by Nole’s punt",
				"position": to_global(world.surface.ground(CUT + BANK * side, 0.15))})
	if _village and not _outcome().is_empty():
		result.append({"id": "tale_family", "prompt": "Check on the family", "position": _family.global_position})
	return result


func interact(id: String) -> void:
	if id == "tale_family":
		var line := "Nole’s taking us to school by punt now. I saved a seat for the dog." if _outcome() == "wide" else "We walked all the way back on dry ground. I had to carry the dog. He’s afraid of puddles now."
		world.app._dialogue("Pip", line)
		return
	if not _ferry: return
	if world.patrol_danger():
		world.app.toast("Lose the patrol before boarding.")
		return
	var destination := CUT + BANK * (1.14 if id == "tale_punt_w" else -1.14)
	world._cross_threshold(to_global(world.surface.ground(destination, 0.2)), world.player.rotation.y)
	world.app.ambience.knock(0.69)
	world.app.toast("The punt noses into the opposite bank.")


func flooded(point: Vector2) -> bool:
	var offset := (point - CUT).abs()
	return offset.x < FLOOD.x and offset.y < FLOOD.y and _outcome() == "wide"


func _pool(parent: Node3D, centre: Vector2, half_size: Vector2) -> Node3D:
	# Follow the local ground so a sloping causeway remains visibly awash.
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-int(half_size.x), int(half_size.x)):
		for z in range(-int(half_size.y), int(half_size.y)):
			for d: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				var p := Vector2(x, z) + d
				var edge := minf(half_size.x - absf(p.x), half_size.y - absf(p.y))
				sheet.set_uv(Vector2(edge, 0))
				sheet.add_vertex(world.surface.ground(centre + p, 0.10 + minf(edge, 2) * 0.075))
	sheet.generate_normals()
	var water := MeshInstance3D.new()
	water.mesh = sheet.commit()
	var material := Landscape.water()
	material.set_shader_parameter("motion", float(world.app.settings.bob))
	water.material_override = material
	parent.add_child(water)
	return water


func _build_village(state: String) -> void:
	_village = Node3D.new()
	add_child(_village)
	var alarm := state == "alarm"
	_family = Node3D.new()
	_village.add_child(_family)
	_family.position = world.surface.ground(Vector2(-1041, 177), 3.98) if alarm else _landing()
	var adult := Art.resident(_family, Vector3(-0.42, 0, 0.42), "Tess", "Ranger", -0.38)
	var child := Art.resident(_family, Vector3(0.43, 0, -0.42), "Pip", "Rogue", -0.3)
	child.scale *= 0.68
	for person in [adult, child]:
		person.get_node("Routine").active = world.app.settings.bob > 0
	Evidence.lantern(adult, Vector3(-0.5, 0.85, 0.34)).scale *= 0.58
	if alarm: _water = _pool(_village, Vector2(-1041, 178), Vector2(5, 5))


func _landing() -> Vector3:
	return world.surface.ground(GATE + Vector2(3.4, 2.1), 0.05)


func _rescue() -> void:
	if world.app.settings.bob <= 0:
		_family.position = _landing()
		_water.hide()
		return
	var rescue := _village.create_tween()
	rescue.tween_property(_water, "position:y", -0.4, 1.0)
	rescue.tween_callback(_water.hide)
	rescue.tween_property(_family, "position", world.surface.ground(Vector2(-1038, 180), 0.12), 1.3)
	for person in _family.get_children():
		rescue.tween_callback(person.get_node("Routine").play.bind("Walking_A", 0.1))
	rescue.tween_property(_family, "position", _landing(), 3.4)
	for person in _family.get_children():
		rescue.tween_callback(person.get_node("Routine").play.bind("Idle_A", 0.15))


func _build_ferry() -> void:
	_ferry = Node3D.new()
	add_child(_ferry)
	_pool(_ferry, CUT, FLOOD)
	var art := Art.new(_ferry)
	for side in [-1, 1]:
		var at: Vector3 = world.surface.ground(CUT + BANK * side)
		art.pennant(at + Vector3(0, 0, -1.25), Color("604327"), Color("c94e36"), 2.9)
		Evidence.lantern(_ferry, at + Vector3(0, 1.35, -1.25)).scale *= 0.56
	art.finish()
	var punt := MeshInstance3D.new()
	punt.mesh = Boat.model(false)
	punt.position = world.surface.ground(CUT + BANK * 0.48, 0.29)
	punt.rotation.y = -1.28
	var hull := StandardMaterial3D.new()
	hull.vertex_color_use_as_albedo = true
	hull.cull_mode = BaseMaterial3D.CULL_DISABLED
	punt.material_override = hull
	_ferry.add_child(punt)
