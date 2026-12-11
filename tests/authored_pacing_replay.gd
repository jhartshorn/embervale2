extends SceneTree
## Run at fixed 60 FPS. Walks the live guide using movement actions, without teleporting.
## Reading time is reported separately from simulated play.

const App := preload("res://src/app/campaign_app.gd")
const Quest := preload("res://src/game/authored_quest.gd")
const Store := preload("res://src/save/authored_store.gd")
const LegacyStore := preload("res://src/save/campaign_store.gd")
const MOVE := ["move_left", "move_right", "move_forward", "move_back"]
const WORDS_PER_MINUTE := 180.0
const TICKS_PER_SECOND := 60.0
const GALLERY_CONTROLS := {
	"pressure_gallery_intake": ["gallery_intake_plate", "gallery_feed_selector", "gallery_flush_cock"],
	"pressure_gallery_balance": ["gallery_balance_plate", "gallery_west_weight", "gallery_west_weight", "gallery_east_weight"],
	"pressure_gallery_delivery": ["gallery_delivery_plate", "gallery_delivery_vent", "gallery_outlet_selector", "gallery_delivery_vent"],
}

var app: Node
var last_position := Vector2.ZERO
var last_motion_sample := Vector2.ZERO
var last_world: Node3D
var distance := 0.0
var leg_distance := 0.0
var leg_start := 0
var ticks := 0
var words := 0
var field_ticks := 0
var chapter_ticks := {}
var gallery_controls_used := 0
var stops := 0
var interactions := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var calling := "Mage" if "--mage" in OS.get_cmdline_user_args() else "Fighter"
	var charter := "Retire the crossing" if calling == "Mage" else "Keep the crossing under watch"
	app = App.new()
	root.add_child(app)
	var directory := OS.get_cache_dir().path_join("embervale-paced-" + str(OS.get_process_id()))
	app.authored_store = Store.new(directory.path_join("authored"))
	app.store = LegacyStore.new(directory.path_join("legacy"))
	await process_frame
	if not _press(app, "Handcrafted campaign") or not _press(app, "New journey · " + calling):
		_fail("could not start a new " + calling + " from the title")
		return
	var journey: Node = app.authored
	if not is_instance_valid(journey):
		_fail("the new journey did not mount")
		return
	var waiting := 0
	print("PACED REPLAY ", calling)
	while not Quest.finished(journey.session.quest) and ticks < 5 * 3600 * TICKS_PER_SECOND:
		if not journey.playing():
			waiting += 1
			if waiting >= 600:
				_fail("journey stopped before %s at %s" % [journey.session.quest.stage, journey.session.area])
				return
			await physics_frame
			continue
		waiting = 0
		var world: Node3D = journey.world
		var player: CharacterBody3D = world.player
		var location := _position(world)
		if last_world == world:
			var step := location.distance_to(last_position)
			if step > 2.0:
				_fail("unexpected movement jump: %s to %s" % [last_position, location])
				return
			distance += step
			leg_distance += step
		else:
			last_world = world
			last_motion_sample = location
			stops = 0
		last_position = location
		var objective := Quest.objective(journey.session.quest)
		var chapter: int = objective.get("chapter", 0)
		chapter_ticks[chapter] = chapter_ticks.get(chapter, 0) + 1
		if world.active_area == "surface": field_ticks += 1
		var marker: Dictionary = world.guide_target(objective)
		var controls: Array = GALLERY_CONTROLS.get(objective.id, [])
		var local_control: bool = world.active_area == "pressure_gallery" and gallery_controls_used < controls.size()
		if local_control:
			var id: String = controls[gallery_controls_used]
			marker = {"id": id, "position": world.interior.guidance_path(id, player.global_position)}
		if not marker.get("position", Vector3.INF).is_finite():
			_fail("guide lost %s in %s" % [objective, journey.session.area])
			return
		var target: Dictionary = world.focused()
		if target.get("id") == marker.id:
			_stop()
			var stage: String = objective.id
			var area: String = journey.session.area
			print("LEG ", area, " / ", marker.id, " · ", snapped(leg_distance, 0.1), " m · ",
				snapped(float(ticks - leg_start) / TICKS_PER_SECOND, 0.1), " s · at ", location)
			var notice := journey.get("notification") as Label
			var previous_text := notice.text
			journey.interact()
			await process_frame
			if notice.text != previous_text:
				words += notice.text.split(" ", false).size()
			var page: String = journey.modal
			if page in ["dialogue", "charter"]:
				words += _read_words(journey.overlay)
				if page == "charter":
					if not _press(journey.overlay, charter):
						_fail("charter cannot be selected")
						return
					await process_frame
					if journey.modal == "dialogue": words += _read_words(journey.overlay)
				if journey.modal == "dialogue" and not _press(journey.overlay, "Continue"):
					_fail("dialogue cannot be closed")
					return
			if local_control:
				if journey.session.quest.stage != stage or journey.session.area != area:
					_fail("a local control advanced the main quest before a successful test")
					return
				gallery_controls_used += 1
			elif journey.session.quest.stage == stage and journey.session.area == area:
				_fail("interaction did not advance: " + str(target) + ", notice: " + notice.text)
				return
			else:
				gallery_controls_used = 0
			interactions += 1
			leg_distance = 0.0
			leg_start = ticks
			stops = 0
			last_motion_sample = location
		else:
			if not world.coastal_hazard(player.global_position).is_empty():
				_fail("route entered water or the perimeter at " + str(location))
				return
			if ticks % 120 == 0:
				stops = stops + 1 if location.distance_to(last_motion_sample) < 1.0 else 0
				last_motion_sample = location
				if stops >= 3:
					_fail("stalled in %s at %s on stage %s with guide %s and focus %s" %
						[journey.session.area, location, objective.id, marker, target])
					return
			_walk(player, marker.position)
		ticks += 1
		await physics_frame
	_stop()
	if not Quest.finished(journey.session.quest):
		_fail("replay reached its five hour safety cap")
		return
	var resumed: RefCounted = app.authored_store.load_session(journey.slot)
	if resumed == null or resumed.quest.stage != Quest.COMPLETE or resumed.quest.charter != journey.session.quest.charter:
		_fail("the final charter was not saved")
		return
	var travel := float(ticks) / TICKS_PER_SECOND
	var reading := float(words) * 60.0 / WORDS_PER_MINUTE
	print("RESULT ", calling, " · ", interactions, " interactions · ", snapped(distance, 0.1), " m · ",
		snapped(travel, 0.1), " active seconds · ", words, " dialogue words · ",
		snapped(reading, 0.1), " estimated reading seconds at ", WORDS_PER_MINUTE, " wpm · ",
		snapped(travel + reading, 0.1), " seconds combined · charter ", resumed.quest.charter)
	print("BREAKDOWN ", snapped(float(field_ticks) / TICKS_PER_SECOND, 0.1), " surface seconds · ",
		snapped(float(ticks - field_ticks) / TICKS_PER_SECOND, 0.1), " interior seconds")
	for chapter in chapter_ticks:
		print("CHAPTER ", chapter, " · ", snapped(float(chapter_ticks[chapter]) / TICKS_PER_SECOND, 0.1), " active seconds")
	_finish(0)


func _position(world: Node3D) -> Vector2:
	if world.active_area == "surface": return world.global_map_point()
	return Vector2(world.player.position.x, world.player.position.z)


func _read_words(page: Node) -> int:
	var total := 0
	for label: Label in page.find_children("*", "Label", true, false):
		total += label.text.split(" ", false).size()
	var buttons := page.find_children("*", "Button", true, false)
	if buttons.size() > 1:
		for button: Button in buttons:
			total += button.text.split(" ", false).size()
	return total


func _press(parent: Node, title: String) -> bool:
	for button: Button in parent.find_children("*", "Button", true, false):
		if button.text == title and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			return true
	return false


func _walk(player: CharacterBody3D, waypoint: Vector3) -> void:
	var delta := waypoint - player.global_position
	delta.y = 0.0
	var direction := delta.normalized()
	var right: Vector3 = player.camera.global_basis.x
	var back := right.cross(Vector3.UP)
	var x := direction.dot(right)
	var y := direction.dot(back)
	_strength(MOVE[0], -x)
	_strength(MOVE[1], x)
	_strength(MOVE[2], -y)
	_strength(MOVE[3], y)


func _strength(action: String, strength: float) -> void:
	if strength > 0.01: Input.action_press(action, strength)
	else: Input.action_release(action)


func _stop() -> void:
	for action in MOVE: Input.action_release(action)


func _fail(reason: String) -> void:
	printerr("FAIL ", reason)
	_finish(1)


func _finish(status: int) -> void:
	_stop()
	if is_instance_valid(app):
		app.queue_free()
		await process_frame
		await process_frame
	quit.call_deferred(status)
