extends SceneTree

const Relay = preload("res://src/world/campaign_relay.gd")
const Draw = preload("res://src/world/listener_draw.gd")


class TestWorld extends Node3D:
	var player := Node3D.new()
	var session := {"data": {}}
	var spawn_checked := true
	var terrain: Node3D = self
	var app: Node3D = self
	var settings := {"bob": 1.0}
	var audio: Node
	var paused := false
	var last_toast := ""

	func playing() -> bool: return not paused
	func toast(message: String) -> void: last_toast = message
	func height_at(_x: float, _z: float) -> float: return 4.0


var world := TestWorld.new()
var relay: Relay
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(world)
	world.add_child(world.player)
	_start()
	_check(not relay.wheel_ready() and relay.release_target.collision_layer == 0,
		"priming leaves the wheel inert")
	var start := relay.dawnfire.position
	world.paused = true
	_step(30)
	_check(relay.dawnfire.position == start, "paused gameplay freezes the theft")
	world.paused = false
	_step(1)
	_check(relay.dawnfire.position.x > start.x and relay.dawnfire.position.x < relay.draw.resting_point.x,
		"the flame crosses the courtyard on its way to the Listener")
	_step(120)
	_check(relay.dawnfire.position.is_equal_approx(relay.draw.resting_point), "late arrivals still get a chance")
	world.player.global_position = relay.to_global(Relay.RELEASE_HANDLE_OFFSET)
	_check(relay.raise_lantern() and not relay.draw.carrying, "raising a distant lantern cannot skip the catch")
	_catch()
	_walk_to(Draw.SNARE)
	_check(not relay.draw.carrying and not relay.wheel_ready() and world.last_toast.contains("thorns"),
		"walking into the snare gives a retry with a clue")
	_catch()
	_walk_to(Vector3(0.7, 0, 0.5))
	_check(relay.guidance().get("input") == "lantern" and relay.raise_lantern(),
		"the guide offers the lantern within reach of the thorns")
	_walk_to(Relay.RELEASE_HANDLE_OFFSET)
	_check_delivery()
	relay.show_release_handle("primed", 0.0)
	_check_delivery()
	relay.show_release_handle("ready", 0.0)
	_check(relay.guidance().is_empty() and not relay.raise_lantern() and relay.release_target.collision_layer == 0,
		"turning the wheel retires the encounter")
	_start()
	_step(0.25)
	world.player.global_position = relay.to_global(Vector3(-0.6, 0.0, 0.3))
	_check(relay.raise_lantern() and relay.draw.carrying and not relay.draw.thorns.visible,
		"an early catch breaks thorns that would otherwise spawn underfoot")
	_walk_to(Relay.RELEASE_HANDLE_OFFSET)
	_check_delivery()
	world.settings.bob = 0.0
	for side in [-1.0, 1.0]:
		_start({"thornrest_work": {"plan": "anchor", "outcome": "withdrawn"}})
		_check(relay.dawnfire.position == relay.draw.resting_point, "motion off starts with a stationary flame")
		_catch()
		_check(relay.draw.thorns.find_children("*", "Skeleton3D", true, false).is_empty(),
			"the crew that withdrew never appears at the snare")
		_walk_to(Vector3(3, 0, side * 1.5))
		var goal: Dictionary = relay.guidance()
		_check(goal.name == "Thorns" and relay.to_local(goal.position).z * side > 0.0,
			"the guide respects the chosen approach without help from a withdrawn crew")
		for frame in 180:
			if relay.wheel_ready(): break
			var target := relay.to_local(relay.guidance().position)
			_walk_to(target, 1)
		_check_delivery()
	var crew := {"thornrest_work": {"plan": "anchor", "outcome": "completed"}}
	var watch := {"fort_relief": {"plan": "defend", "task": true, "resolution": "resolved"}}
	for allies in [crew, watch, crew.merged(watch)]:
		_start(allies)
		var snare := relay.draw.thorns
		_check(not snare.is_visible_in_tree(), "helpers wait until the lantern catches the flame")
		_catch()
		_check(world.last_toast.contains("pinned") and relay.guidance().name == "Release wheel",
			"allies hold the direct path open")
		_check(snare.is_visible_in_tree() and snare.has_node("Ranger") == allies.has("thornrest_work")
			and snare.has_node("Barbarian") == allies.has("fort_relief"),
			"only the allies earned on this journey appear")
		_check(snare.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"helpers never obstruct the player or steal interaction focus")
		for pose: AnimationPlayer in snare.find_children("*", "AnimationPlayer", true, false):
			_check(not pose.is_playing(), "the helpers hold their pose with motion off")
		_walk_to(Relay.RELEASE_HANDLE_OFFSET)
		_check_delivery()
		_check(not snare.is_visible_in_tree(), "the helpers leave when the wheel has the fire")
		_check(world.session.data == allies, "the physical trial creates no extra save facts")
	_start()
	_catch()
	_walk_to(Vector3(18, 0, 0))
	_check(not relay.draw.carrying and not relay.raise_lantern(), "walking away returns the flame and releases lantern input")
	world.free()
	for issue in failures: push_error(issue)
	print("LISTENER_CHECK · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _start(data: Dictionary = {}) -> void:
	if is_instance_valid(relay): relay.free()
	world.session.data = data.duplicate(true)
	relay = Relay.new()
	relay.build("last_relay", "Court relay")
	world.add_child(relay)
	relay.position = Vector3(-37.0, 4.0, 23.0)
	world.player.global_position = relay.to_global(Vector3(0, 0, 2.0))
	relay.show_dawnfire(true)
	relay.show_release_handle("primed", 0.0)


func _step(duration: float) -> void:
	if relay.draw.is_physics_processing(): relay.draw._physics_process(duration)


func _walk_to(offset: Vector3, frames: int = 240) -> void:
	var goal := relay.to_global(offset)
	goal.y = relay.global_position.y
	for frame in frames:
		world.player.global_position = world.player.global_position.move_toward(goal, 5.25 / 60.0)
		_step(1.0 / 60.0)
		if world.player.global_position == goal: break


func _catch() -> void:
	_walk_to(Vector3(3, 0, 0))
	_check(relay.guidance().get("input") == "lantern" and relay.raise_lantern() and relay.draw.carrying,
		"the moving objective tells the player when to catch the flame")


func _check_delivery() -> void:
	_check(relay.wheel_ready() and relay.release_target.collision_layer == 8 and relay.guidance().is_empty(),
		"delivering the flame restores the physical wheel and its normal guide")


func _check(passed: bool, message: String) -> void:
	checks += 1
	if not passed: failures.append(message)
