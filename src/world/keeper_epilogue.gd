extends Node3D
## Each return journey takes one continuous walk. Leaving the area without
## finishing the walk returns the traveller to shelter for the next visit.
const Quest := preload("res://src/game/authored_quest.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const Evidence := preload("res://src/world/evidence_props.gd")
const WATCH := Vector3(20.8, 0, -6.55)
const RETIRE := Vector3(35, 2.4, -16.9)
const EAST := Vector3(3.2, 0, 16.2)
const BRIDGE := Vector3(-2.4, 2.4, 20.9)
const TABLE := Vector3(-2.3, 0.12, 2.55)
const LOFT := "wayfarers_rest_0"

var world: Node3D
var companion: Node3D
var following := false
var _goal: Node3D
var _door: Node3D
var _family: Node3D
var _bowl: Node3D
var _trail: Array[Vector3] = []
var _moving := false
var _lit := false
var _called := false
var _first_knock := false


static func notes(session: RefCounted) -> String:
	match session.tales.get("coda", ""):
		"home": return "Knock twice at the inn’s front door at Wayfarer’s Rest."
		"loft": return "Join Mara and Iven upstairs at the inn. Take the east stairs to the Guest Loft."
		"supper": return "We set a third place at the inn. There’s always room for me."
	if session.quest.charter == "watch":
		return "First watch · Raise the lamp on the east landing of the Highwater Hush. Lead Fen to the twin lights."
	return "Last watch · Walk Iven from the Headworks charter table to the twin lights south of the bridge."


func _watch() -> bool:
	return world.session.quest.charter == "watch"


func guiding() -> bool:
	return _watch() and following


func _step() -> String:
	return world.session.tales.get("coda", "")


func refresh() -> void:
	if not Quest.finished(world.session.quest): return
	var step := _step()
	if step == "" and world.active_area == ("headworks_hush" if _watch() else "headworks"):
		if not companion:
			companion = _person(self, WATCH if _watch() else RETIRE, "Fen" if _watch() else "Iven",
				"Ranger" if _watch() else "Rogue_Hooded", -0.83)
			Evidence.lantern(companion, Vector3(-0.45, 0.65, 0.31)).scale *= 0.64
			_goal = _lights(self, EAST if _watch() else BRIDGE)
			_goal.hide()
		if guiding() and _lit != world.lamp_raised:
			world.app.toast("Fen follows your light." if world.lamp_raised else "Fen is waiting. Raise the lamp to guide her.")
		_lit = world.lamp_raised
		return
	if companion and step != "":
		companion.queue_free()
		companion = null
		_goal.queue_free()
		following = false
		_trail.clear()
	if not world.surface: return
	if step == "home" and not _door:
		_door = _lights(world.surface.inn, Vector3(0, 0.08, 5.05))
	elif step != "home" and _door:
		_door.queue_free()
		_door = null
	if not world.home or world.home.building_id != LOFT or step not in ["loft", "supper"]: return
	if not is_instance_valid(_family) or _family.get_parent() != world.home: _supper()
	_bowl.visible = step == "supper"


func _person(parent: Node3D, point: Vector3, title: String, model: String, turn: float) -> Node3D:
	var person := Art.resident(parent, point, title, model, turn)
	person.get_node("Routine").active = world.app.settings.bob > 0
	return person


func _lights(parent: Node3D, point: Vector3) -> Node3D:
	var pair := Node3D.new()
	parent.add_child(pair)
	pair.position = point
	var art := Art.new(pair)
	for side in [-1, 1]:
		art.box(Vector3(1.28 * side, 0.36, 0), Vector3(0.14, 0.72, 0.14), Color("81472c"))
		art.box(Vector3(1.28 * side, 0.73, 0), Vector3(0.43, 0.08, 0.43), Color("ebae56"))
		Evidence.lantern(pair, Vector3(1.28 * side, 0.77, 0)).scale *= 0.78
	art.finish()
	return pair


func _supper() -> void:
	_family = Node3D.new()
	world.home.add_child(_family)
	_person(_family, Vector3(-4.65, 0.02, 1.5), "Mara", "Rogue", 0.62)
	_person(_family, Vector3(-3.32, 0.02, 4.27), "Iven", "Rogue_Hooded", 2.76)
	_bowl = Node3D.new()
	_family.add_child(_bowl)
	var art := Art.new(_bowl)
	var place := Vector3(-4.16, 0.93, 3.48)
	art.oval(place, Vector3(0.48, 0.16, 0.4), Color("fff3c5"))
	art.oval(place + Vector3.UP * 0.06, Vector3(0.38, 0.09, 0.3), Color("e39545"))
	art.box(place + Vector3(0.29, 0, 0), Vector3(0.07, 0.07, 0.44), Color("8a5031"))
	art.finish()
	var glow := OmniLight3D.new()
	glow.position = Vector3(-3.6, 2.15, 2.9)
	glow.light_color = Color("ffcc84")
	glow.light_energy = 1.2
	glow.omni_range = 4.0
	_family.add_child(glow)


func targets() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if companion:
		if following:
			found.append({"id": "tale_coda_arrive", "prompt": "Light the way home" if _watch() else "Leave the keys with Iven",
				"position": _goal.position + Vector3.UP * 0.12})
		else:
			found.append({"id": "tale_coda_walk", "prompt": "Offer your light" if _watch() else "Walk home with Iven",
				"position": companion.position + Vector3.UP * 0.12})
	if _door and not world.home:
		found.append({"id": "tale_coda_knock", "prompt": "Knock again" if _first_knock else "Knock for supper",
			"position": _door.global_position})
	if world.home and world.home.building_id == LOFT and _step() in ["loft", "supper"]:
		found.append({"id": "tale_coda_bowl", "prompt": "Sit with Mara and Iven" if _step() == "supper" else "Set the third bowl",
			"position": world.home.to_global(TABLE)})
	return found


func guide() -> Dictionary:
	# The charter removes the main objective. Local guidance should still
	# lead a player skipping dialogue through the optional first shift.
	var step := _step()
	var here: String = world.active_area
	if step == "supper": return {}
	if here == "surface":
		if world.home:
			if world.home.building_id != LOFT or step != "loft": return {}
		elif step == "loft":
			var door: Vector3 = world.surface.to_global(world.doorways.doors[LOFT].entry)
			return _marker("door_" + LOFT, "Climb to the Guest Loft", door)
		elif step != "home": return {}
	elif here in ["headworks_hush", "headworks"]:
		if step != "":
			var exit := here + "_exit"
			return _marker(exit, "Return to the Headworks" if here == "headworks_hush" else "Return to the surface", world.anchor(exit))
		if _watch() and here == "headworks":
			return _marker("headworks_watch_crossing", "Start your first watch", world.anchor("headworks_watch_crossing"))
	else:
		return {}
	var available := targets()
	if available.is_empty(): return {}
	var target: Dictionary = available[0]
	var action: String = target.prompt
	if companion and _watch() and not _lit: action = "Raise the lamp for Fen"
	elif following: action = "Guide Fen to the lights" if _watch() else "Walk to the lights with Iven"
	return _marker(target.id, action, target.position)


func _marker(id: String, action: String, point: Vector3) -> Dictionary:
	return {"id": id, "name": "Homecoming", "action": action, "input": "interact", "position": point}


func interact(id: String) -> void:
	var app: Node = world.app
	match id:
		"tale_coda_walk":
			if _watch() and not _lit:
				app.toast("Raise the lamp so Fen can follow you.  ·  " + app.router.hint("lantern"))
				return
			following = true
			_goal.show()
			app.ambience.bell(1.42)
			if _watch():
				app._dialogue("Fen", "I came looking for my mother’s ferry. There’s a road where the water was. Keep your lamp up. I can follow it south, then west to the twin lights.")
			else:
				app._dialogue("Iven", "A funny thing, having a last day. I know every step down to the bridge. I’ve never taken one without counting. Walk me to the two lights at the far end?")
		"tale_coda_arrive":
			if companion.position.distance_to(_goal.position) > 5.5 or (_watch() and not _lit):
				app.toast("Keep the lamp raised and wait for Fen." if _watch() else "Wait for Iven to catch up.")
				return
			if not app.save_tales({"coda": "home"}): return
			app.ambience.call_home()
			if _watch():
				app._dialogue("Fen", "That’s her green sail. I’d know the crooked patch anywhere.\n\nYour first watch is over. Go knock twice at the inn at Wayfarer’s Rest.")
			else:
				var thanks := "Pip’s left us a seat on the punt." if world.session.tales.get("flood") == "wide" else "We’ll take the dry road through Mirecross."
				app._dialogue("Iven", "I lost count. " + thanks + "\n\nRace you to Wayfarer’s Rest. Two knocks at the inn. You know the rest.")
		"tale_coda_knock":
			if not _first_knock:
				_first_knock = true
				app.ambience.knock()
				app.toast("One knock. The voices upstairs go quiet.")
				return
			if not app.save_tales({"coda": "loft"}): return
			app.ambience.knock(0.94)
			app.ambience.create_tween().tween_interval(0.55).finished.connect(app.ambience.knock.bind(1.23))
			app._dialogue("Mara", "One tap from the ceiling.\n\n‘Come in! Up the stairs on your right. Mind the last step. Bring a bowl.’")
		"tale_coda_bowl":
			if _step() == "loft":
				if not app.save_tales({"coda": "supper"}): return
				app.ambience.bell(0.84)
			app._dialogue("Supper at Wayfarer’s Rest", ending(world.session))


static func ending(session: RefCounted) -> String:
	var line := "Fen sent a loaf from the ferry. Iven cuts three slices. His next shift starts on Friday." if session.quest.charter == "watch" else "Iven taps the loaf twice to see if it’s done. Mara taps back with her spoon. He nearly drops it."
	var last := "Mara turns the bucket upside down for a third stool." if session.tales.has("well") else "Mara pulls a chair up to the table."
	return line + "\n\n" + last + " ‘Sit down. It’ll get cold.’"


func _physics_process(delta: float) -> void:
	if not following or not world.app.playing(): return
	# Keep the actual turns taken by the player, including on the ramps.
	# A companion must never cut diagonally over gaps between walkways.
	var point: Vector3 = world.player.position
	if world.player.is_on_floor() and (_trail.is_empty() or _trail.back().distance_to(point) >= 0.34):
		if _trail.size() >= 768:
			_trail.clear()
			companion.position = WATCH if _watch() else RETIRE
			following = false
			_goal.hide()
			_animate(false)
			world.app.toast("Your companion returned to shelter. Meet them there again.")
			return
		_trail.append(point)
	var walk := _trail.size() > 3 and (_lit or not _watch())
	_animate(walk)
	if walk:
		var direction := _trail[0] - companion.position
		companion.rotation.y = atan2(direction.x, direction.z)
		companion.position = companion.position.move_toward(_trail[0], delta * 7.5)
		if companion.position.distance_to(_trail[0]) < 0.06: _trail.pop_front()
	if not _called and companion.position.distance_to(_goal.position) < 4.5:
		_called = true
		world.app.ambience.bell()
		world.app.toast("Answer at the twin lights.")


func _animate(walking: bool) -> void:
	if walking == _moving: return
	_moving = walking
	companion.get_node("Routine").play("Walking_A" if walking else "Idle_A", 0.16)
