extends Node3D
## The two halves occupy the same walkable floor. Changing the light never
## moves the player, alters the exit, or records an indoor respawn.
const Quest := preload("res://src/game/authored_quest.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const Evidence := preload("res://src/world/evidence_props.gd")
const TITLE := "The House With Two Front Doors"
const MENDING := "reedharbor_1"
const SOUNDING := "reedharbor_0"
const VISIT := "Let them meet at the door"
const LETTER := "Carry a letter uphill"
const LEAVE := "Leave the key in the lake"
const HEARTH := Vector3(0, 0.12, -3.15)
const LISE := Vector3(1.18, 0.05, -2.21)
const OREN := Vector3(-1.18, 0.05, -2.21)
const BRASS := Color("ffc26b")
const AQUA := Color("9cfff2")

var world: Node3D
var _stage := ""
var _scene: Node3D
var _uphill: Node3D
var _below: Node3D
var _day: Environment
var _lake: Environment


static func valid(value: Variant, quest: Dictionary) -> bool:
	return value is String and value in ["chart", "lise", "paired", "opening", "letter", "visit", "delivered", "leave"] \
		and Quest.passed(quest.stage, Quest.LARCHGLASS_JAM)


static func notes(session: RefCounted) -> String:
	if not Quest.passed(session.quest.stage, Quest.LARCHGLASS_JAM): return ""
	var clue: String
	match session.tales.get("doors", ""):
		"chart": clue = "One house at two addresses. Show the key to Lise in the Mending Room, southwest Reedharbor."
		"lise": clue = "Lise lost her father when the lake rose. Trace the old shore in the Sounding Room, northwest Reedharbor."
		"paired": clue = "Raise Iven’s lamp at the Mending Room hearth in southwest Reedharbor. Try the key."
		"opening": clue = "Raise the lamp to speak to Oren at the Mending Room hearth in southwest Reedharbor."
		"letter": clue = "Lower the lamp and take Oren’s letter to Lise in the Mending Room, southwest Reedharbor."
		"visit": clue = "Lise can see her father at the Mending Room hearth. There’s a fresh line on the door."
		"delivered": clue = "Oren’s letter reached Lise. She’s measuring the village children on the mantel now."
		"leave": clue = "I let the key sink. The house below the lake still has a light in its window."
		_: clue = "The key from Larchglass belongs to the Mending Room in southwest Reedharbor. Look for a chart in the Sounding Room to the northwest."
	return TITLE + "   ·   " + clue


func refresh() -> void:
	var room: Node3D = world.home
	if not room:
		_day = null
		_lake = null
		_scene = null
		return
	if not Quest.passed(world.session.quest.stage, Quest.LARCHGLASS_JAM): return
	var stage: String = world.session.tales.get("doors", "")
	if room.building_id == SOUNDING:
		if stage in ["", "lise"] and not _scene:
			_scene = Evidence.marks(room, room.to_local(_chart().position) + Vector3(0, 0, 0.27))
		elif stage not in ["", "lise"] and _scene:
			_scene.queue_free()
			_scene = null
		return
	if room.building_id != MENDING: return
	if not _scene or stage != _stage:
		if _scene:
			room.remove_child(_scene)
			_scene.queue_free()
		_stage = stage
		_build(room)
	# In the reunion ending the two halves meet even without the lamp.
	_uphill.visible = not _submerged() or _stage == "visit"
	_below.visible = _submerged() or _stage == "visit"
	# The cutaway gets its own camera on entry, so this tint never reaches
	# the overworld and lowering the lamp restores the exact indoor light.
	var camera := room.get_viewport().get_camera_3d()
	if not camera or camera.get_parent() != room: return
	if not _day:
		_day = camera.environment
		_lake = _day.duplicate()
		_lake.background_color = Color("061c28")
		_lake.ambient_light_color = Color("4ba6be")
		_lake.fog_light_color = Color("084762")
		_lake.fog_depth_begin = 6.0
		_lake.fog_depth_end = 30.0
	camera.environment = _lake if _submerged() else _day


func _submerged() -> bool:
	return world.lamp_raised and _stage in ["paired", "opening", "letter", "delivered", "leave"]


func _chart() -> Dictionary:
	for reading: Dictionary in world.home.targets():
		if reading.id == "home_note_reedharbor_0_2": return reading
	return {}


func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not world.home or not _scene: return result
	if world.home.building_id == SOUNDING:
		# Temporarily augment the existing reading at the very same bookmark.
		var chart := _chart()
		chart.id = "tale_door_chart"
		chart.prompt = "Match the key to the chart"
		result.append(chart)
	elif world.home.building_id == MENDING:
		if _uphill.visible:
			var prompt := "Talk to Lise"
			if _stage in ["", "chart"]: prompt = "Show Lise the key"
			elif _stage == "letter": prompt = "Give Lise the letter"
			result.append({"id": "tale_door_lise", "prompt": prompt, "position": world.home.to_global(LISE)})
		if _stage == "paired":
			result.append({"id": "tale_door_lock", "prompt": "Turn the brass key" if _submerged() else "Inspect the cold hearth",
				"position": world.home.to_global(HEARTH)})
		elif _below.visible:
			result.append({"id": "tale_door_oren", "prompt": "Talk to Oren", "position": world.home.to_global(OREN)})
	return result


func interact(id: String) -> void:
	var app: Node = world.app
	match id:
		"tale_door_chart":
			var words: String = _chart().message
			var next := "paired" if world.session.tales.has("doors") else "chart"
			if not app.save_tales({"doors": next}): return
			app.ambience.bell(1.28)
			words += "\n\nThe key fits two squares. One is the Mending Room. The other is six fathoms down. In the margin, a pencil sketch of a door. ‘Lise, five years. Tall as the latch.’"
			words += "\n\n" + (_hint() if next == "paired" else "Take the key to the Mending Room in southwest Reedharbor.")
			app._dialogue(TITLE, words)
		"tale_door_lise": _speak_to_lise()
		"tale_door_lock":
			if not _submerged():
				app._dialogue("The cold hearth", _hint())
			elif app.save_tales({"doors": "opening"}):
				app.ambience.knock(0.68)
				app._dialogue("Behind the door", "The key turns. A man is cutting a line in the frame. ‘Stand up straight, little fish. Heels on the floor.’")
		"tale_door_oren":
			match _stage:
				"opening":
					app.story_choice("Oren", "‘She’s five today!’ Upstairs, Lise is older than her father. The key has one turn left.", {
						VISIT: _finish.bind("visit"), LETTER: _finish.bind("letter"), LEAVE: _finish.bind("leave")})
				"visit": app._dialogue("Oren", "I let her wear her boots for the last mark. An inch here or there. Who’s counting?")
				"leave": app._dialogue("Oren", "Hear that? Little feet on the stairs. I’ll just keep the light on.")
				_: app._dialogue("Oren", "Did I spell ‘fathom’ right? Never had to write it before.")


func _hint() -> String:
	return "%s   ·   Raise the lamp by the Mending Room hearth. Try the brass key there." % world.app.router.hint("lantern")


func _speak_to_lise() -> void:
	var app: Node = world.app
	var words := ""
	match _stage:
		"", "chart":
			var next := "paired" if _stage == "chart" else "lise"
			if not app.save_tales({"doors": next}): return
			app.ambience.knock(1.22)
			words = "Dad’s key! They hauled this house uphill on rollers. He went back for the front door, the one he measured me on. Then the dam gates shut.\n\nI’d like him to know I grew."
			words += "\n\n" + (_hint() if next == "paired" else "Meva drew every house on her chart. Trace the old shore in the Sounding Room, northwest of here.")
		"lise": words = "Look at the chart in the Sounding Room, in the northwest corner of the village."
		"paired", "opening": words = _hint() if _stage == "paired" else "Raise your lamp again. If you see him, tell him I’m here."
		"letter":
			if not app.save_tales({"doors": "delivered"}): return
			app.ambience.bell(1.45)
			words = "‘Six fathoms of water over my head, little fish, and I bet you’re taller.’\n\nI’d forgotten he called me that. Pass me that pencil. I’ll start a new set of marks."
		"delivered": words = "Kest’s youngest grew a thumb’s width this month. I know because she comes in every morning to check."
		"visit": words = "I was worried he wouldn’t know me. He took one look and said, ‘Heels on the floor, little fish.’"
		"leave": words = "The key’s home, then. Sometimes I hear the little girl I was laughing in the next room."
	app._dialogue("Lise", words)


func _finish(outcome: String) -> void:
	var app: Node = world.app
	if _stage != "opening" or not app.save_tales({"doors": outcome}): return
	match outcome:
		"visit":
			app.ambience.call_home()
			app._dialogue("A new mark", "Lise steps backwards into the frame. Oren’s hand goes up, a little higher, higher still. They’re both laughing by the time he finds the pencil.")
		"letter":
			app.ambience.knock(1.31)
			app._dialogue("A dry envelope", "He folds the page into a fish and writes his daughter’s name on the tail.\n\n%s   ·   Lower the lamp and take the letter to Lise." % app.router.hint("lantern"))
		"leave":
			app.ambience.knock(0.58)
			app._dialogue("Six fathoms", "The brass key sinks past the window. For a moment you hear two versions of the same laugh, one upstairs and one below.")


func _build(room: Node3D) -> void:
	_scene = Node3D.new()
	_scene.name = "TwoDoors"
	room.add_child(_scene)
	_uphill = Node3D.new()
	_uphill.name = "Uphill"
	_scene.add_child(_uphill)
	_below = Node3D.new()
	_below.name = "UnderStillmere"
	_scene.add_child(_below)
	_person(_uphill, LISE, "Lise", "Ranger", -0.97 if _stage == "visit" else -0.37)
	if _stage in ["paired", "opening"]:
		Evidence.marks(_uphill, HEARTH)
		_brass_key(_uphill, Vector3(0, 2.0, -4.04))
	elif _stage == "delivered":
		Evidence.build(_uphill, Vector3(0, 1.97, -4.26), "order")
		var marks := Art.new(_uphill)
		_height_marks(marks, Vector3(-1.17, 0.0, -4.01), false)
		marks.finish()
	if _stage not in ["paired", "opening", "letter", "visit", "delivered", "leave"]: return
	var visit := _stage == "visit"
	_old_door(visit)
	if not visit: _lake_windows()
	if _stage == "paired": return
	var father := _person(_below, OREN, "Oren", "Barbarian", 0.97 if visit else 0.37)
	if not visit:
		# Retain the colours and facial detail on the underlying KayKit skin.
		var shimmer := Evidence.unlit(Color(0.29, 0.95, 0.96, 0.36))
		for mesh: MeshInstance3D in father.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = shimmer
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Evidence.marks(_below, OREN + Vector3.UP * 0.05)


func _person(parent: Node3D, at: Vector3, title: String, model: String, turn: float) -> Node3D:
	var person := Art.resident(parent, at, title, model, turn)
	person.get_node("Routine").active = world.app.settings.bob > 0
	return person


func _brass_key(parent: Node3D, at: Vector3) -> void:
	var art := Art.new(parent)
	for i in 8:
		var turn := Basis(Vector3.BACK, i * TAU / 8)
		art.box(at + Vector3(-0.37, 0.23, 0) + turn.y * 0.19, Vector3(0.19, 0.07, 0.07), BRASS, turn, 3)
	art.box(at + Vector3(0.25, 0.23, 0), Vector3(0.89, 0.077, 0.077), BRASS, Basis.IDENTITY, 3)
	for x in [0.44, 0.62]:
		art.box(at + Vector3(x, 0.13, 0), Vector3(0.08, 0.23, 0.08), BRASS, Basis.IDENTITY, 3)
	art.finish()


func _old_door(visit: bool) -> void:
	var art := Art.new(_below)
	var at := Vector3(0, 0, -3.65)
	var trim := BRASS if visit else AQUA
	var wood := Color("8f4327") if visit else Color("205259")
	for side in [-1, 1]:
		art.box(at + Vector3(1.06 * side, 1.5, 0), Vector3(0.31, 3.0, 0.28), wood)
		for y in [0.16, 2.64]:
			art.box(at + Vector3(1.06 * side, y, 0), Vector3(0.38, 0.14, 0.35), trim)
	art.box(at + Vector3(0, 2.94, 0), Vector3(2.7, 0.29, 0.39), wood)
	art.box(at + Vector3(0, 2.95, 0.21), Vector3(0.48, 0.48, 0.07), trim, Basis(Vector3.BACK, PI / 4), 3)
	art.box(at + Vector3(0, 1.39, -0.04), Vector3(1.87, 2.79, 0.18), trim.darkened(0.5), Basis.IDENTITY, 3)
	_height_marks(art, at + Vector3(-1.06 if visit else 1.06, 0, 0.17), visit)
	# Swing the planks to one side after the key has turned.
	var hinge := at + Vector3(-0.9, 0, 0.09)
	var angle := Basis(Vector3.UP, 0.0 if _stage == "paired" else -1.05)
	for i in 6:
		art.box(hinge + angle * Vector3(0.15 + i * 0.3, 1.39, 0), Vector3(0.28, 2.76, 0.10), wood.lightened((i % 2) * 0.08), angle)
	for y in [0.33, 2.42]:
		art.box(hinge + angle * Vector3(0.89, y, 0.06), Vector3(1.71, 0.16, 0.09), Color("503832"), angle)
	art.oval(hinge + angle * Vector3(1.58, 1.04, 0.14), Vector3(0.32, 0.32, 0.32), BRASS)
	art.finish()
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.54, -1.9)
	light.light_color = trim
	light.light_energy = 1.8
	light.omni_range = 6.2
	_below.add_child(light)


func _height_marks(art: RefCounted, post: Vector3, full: bool) -> void:
	for i in range(5 if full else 4):
		var height := 1.76 if i == 4 else 0.61 + i * 0.14
		art.box(post + Vector3(0, height, 0), Vector3(0.27 - (i % 2) * 0.08, 0.045, 0.04), BRASS, Basis.IDENTITY, 3)


func _lake_windows() -> void:
	# Fish beyond the mullions show which version of the room we’re in
	# even for players who cannot distinguish the two lighting colours.
	var art := Art.new(_below)
	for side in [-1, 1]:
		var centre := Vector3(3.64 * side, 2.33, -5.19)
		art.box(centre, Vector3(2.33, 1.94, 0.04), Color("094658"), Basis.IDENTITY, 3)
		for i in 3:
			var at := centre + Vector3((i - 1) * 0.54, i * 0.39 - 0.34, 0.04)
			art.oval(at, Vector3(0.5, 0.21, 0.045), Color("9cfff2"))
			art.box(at + Vector3(0.26 * side, 0, 0), Vector3(0.17, 0.17, 0.04), BRASS, Basis(Vector3.BACK, PI / 4), 3)
	art.finish()
	var bubble := SphereMesh.new()
	bubble.radial_segments = 6
	bubble.rings = 3
	bubble.material = Evidence.unlit(Color(0.7, 1.0, 0.96, 0.65))
	for i in 12:
		var bead := MeshInstance3D.new()
		bead.mesh = bubble
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bead.scale = Vector3.ONE * (0.05 + (i % 3) * 0.035)
		var side := -1 if i % 2 else 1
		bead.position = Vector3(side * (1.54 + 0.42 * sin(i)), 0.4 + (i % 6) * 0.44, -3.18 + 0.32 * sin(i * 5))
		_below.add_child(bead)
		if world.app.settings.bob > 0:
			var drift := bead.create_tween().set_loops()
			drift.tween_property(bead, "position:y", 3.4, 3.2 + sin(i)).from(0.2)
			drift.custom_step(bead.position.y)
