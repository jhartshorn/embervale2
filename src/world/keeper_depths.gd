extends Node3D
## A visit owns only transient props, fight modifiers and the local tide.
## Lasting discoveries are checkpoint facts, so retreat and retry always work.
const Q := preload("res://src/game/authored_quest.gd")
const Side := preload("res://src/game/authored_side_quests.gd")
const Art := preload("res://src/world/keeper_depths_art.gd")
const Flood := preload("res://src/world/keeper_depths_water.gd")
const Props := preload("res://src/world/evidence_props.gd")
const REAL := Vector3(-19, 0.05, -11.6)
const ECHO := Vector3(-11.9, 0.05, -9.3)
const GLASSES := [Vector3(-22, 0, -13.3), Vector3(-11, 0, -22)]
const ROPE := Vector3(-10.5, -0.94, -35.95)
const TRIO := ["Tavi", "Orsa", "Renn"]

var world: Node3D
var water: Flood
var _stage := ""
var _art := Art.new()
var _motion := true
var _signals: Node3D
var _signs: Node3D
var _mirrors: Node3D
var _watch: Node3D
var _craft: Node3D
var _stop: Node3D
var _lights: Array[Node3D] = []
var _guarded := false
var _braced := false
var _shown := {}
var _targets: Array[Dictionary] = []


func _ready() -> void:
	_motion = world.app.settings.get("bob", 1.0) > 0.0
	match world.active_area:
		"sea_gate", "pressure_gallery":
			water = Flood.new()
			water.world = world
			add_child(water)
			set_physics_process(false)
		"hush":
			_build_signals()
		"headworks_hush":
			_build_glasses()
		"headworks":
			_build_crew()
	refresh()


func _helped(id: String) -> bool:
	return Side.result(world.session.side_quests, id) == "done"


func refresh() -> void:
	var current: String = world.session.quest.stage
	var changed := _stage != current
	_stage = current
	_targets.clear()
	var notes: Dictionary = world.session.tales
	match world.active_area:
		"fane":
			if notes.has("scriptorium") or world.lamp_raised:
				world.interior.reveal_scriptorium()
			if world.interior._scriptorium.visible:
				_add("ledger", "Read the Warden’s first order", world.interior.OLD_LEDGER)
		"sea_gate", "pressure_gallery":
			if changed: water.set_stage(_stage)
		"hush":
			_signals.visible = _stage in [Q.HUSH_ECHO_TRIAL, Q.HUSH_WATCH_BEACON, Q.HUSH_SHADOW_GUARD] and not notes.has("candle")
			_signs.visible = world.lamp_raised
			if _signals.visible:
				_add("echo", "Answer the voice", ECHO)
				_add("candle", "Answer the taps", REAL)
			if _stage == Q.HUSH_SHADOW_GUARD and is_instance_valid(world.hush_ward):
				world.hush_ward.held_open = notes.has("candle")
		"headworks_hush":
			var walking: bool = _stage in [Q.HEADWORKS_HUSH_SIGNAL, Q.HEADWORKS_HUSH_WARD]
			_mirrors.visible = walking and world.lamp_raised
			if _mirrors.visible:
				_add("glass_0", "Cross to the high catwalk", GLASSES[0])
				_add("glass_1", "Cross to the west arcade", GLASSES[1])
			_watch.visible = _helped("high_road_voices") and _stage in [
				Q.HEADWORKS_HUSH_WARD, Q.HEADWORKS_IVEN, Q.HEADWORKS_HUSH_EXTRACT, Q.HEADWORKS_RETURN]
			if _watch.visible:
				_add("names", "Listen to the three watchkeepers", Vector3(8.8, 0.05, -27.7))
			if changed and _stage == Q.HEADWORKS_HUSH_WARD and is_instance_valid(world.hush_ward):
				world.hush_ward.warning_bell = _helped("wind_holds")
				world.hush_ward.held_open = _watch.visible
				world.hush_ward.reflection = _guarded
		"headworks":
			_craft.visible = _stage == Q.HEADWORKS_THRESHOLD
			_stop.visible = _stage in [Q.HEADWORKS_RELIEF, Q.HEADWORKS_SLUICE_TEST, Q.HEADWORKS_SLUICE]
			if _stage == Q.HEADWORKS_SLUICE_TEST and not _braced:
				_add("brace", "Signal Iven to haul the chain", ROPE)
			for i in _lights.size():
				_lights[i].visible = _stage == Q.HEADWORKS_SLUICE or _braced
			if _stage == Q.HEADWORKS_SLUICE_TEST and _helped("missing_rung"):
				_brace(true)


func _add(id: String, title: String, point: Vector3) -> void:
	_targets.append({"id": "depth_" + id, "prompt": title, "position": point})


func targets() -> Array[Dictionary]:
	return _targets


func interact(id: String) -> void:
	if not _targets.any(func(entry): return entry.id == id): return
	match id:
		"depth_ledger":
			if not world.session.tales.has("scriptorium") and not world.app.save_tales({"scriptorium": true}): return
			world.app.ambience.bell(0.73)
			world.app._dialogue("The Warden’s first order",
				"‘Bring home anyone whose lamp you see.’\n\nEvery winter, a new hand has added a name to the roll of the missing. The oldest ink is brown. Beside every name a little wick still burns.")
		"depth_echo":
			world.app.ambience.knock(0.69)
			world.app.toast("The voice says ‘Come in’ before you knock. Try the reeds to the west.")
		"depth_candle":
			if not world.app.save_tales({"candle": true}): return
			refresh()
			world.app.ambience.knock(1.2)
			world.app._dialogue("One knock back",
				"‘There you are.’ Iven laughs, so close you turn to look. ‘I can hold the Watcher’s ribs apart from here. Take your time.’\n\nThe Watcher’s core stays open longer.")
		"depth_glass_0", "depth_glass_1":
			_cross_glass(1 if id.ends_with("0") else 0)
		"depth_names":
			world.app._dialogue("Tavi, Orsa and Renn", "‘Ina still draws us with arms as long as oars. Handy, up here. We’ll hold the bridge for you both.’\n\nThree hands keep the Warden’s shutters open longer.")
		"depth_brace":
			_brace(false)


func _physics_process(_delta: float) -> void:
	if not world.app.playing() or world.retry_checkpoint: return
	var foot: Vector3 = world.player.global_position
	match world.active_area:
		"fane":
			if _stage == Q.FANE_FLOODMARK and not world.interior._scriptorium.visible:
				_tip("seal", "Raise the lamp by the marks south of the table.", Vector3(0.5, 0, -13), foot, 5)
		"hush":
			if _stage == Q.HUSH_LAMP_FOCUS and not _shown.has("rescue") and foot.z > 4:
				_shown.rescue = true
				_rescue(false)
			if _signals.visible:
				_tip("voices", "Two calls. Raise the lamp and look for a double knock.", Vector3(-16, 0, -8), foot, 7)
			# Both approaches reach the bell. The western reeds are too far
			# from the procession to see it, even at the same latitude.
			if _stage in [Q.HUSH_ECHO_TRIAL, Q.HUSH_WATCH_BEACON] and not _shown.has("drowned") \
					and foot.distance_to(Vector3(-1, 0, -24)) < 7.0:
				_shown.drowned = true
				_rescue(true)
		"headworks_hush":
			if _stage == Q.HEADWORKS_HUSH_REFLECTOR and world.session.coast_story == "complete":
				if not _shown.has("shelter") and foot.distance_to(Vector3(-15, 0, -2)) < 5.0:
					_shown.shelter = true
					world.player.ward_ticks = maxi(world.player.ward_ticks, 360)
					world.app.ambience.bell(0.94)
					world.app.toast("Iona’s green sail casts a ward over you for six seconds.")
			elif _stage == Q.HEADWORKS_HUSH_SIGNAL:
				_tip("glass", "Raise the lamp. Cross a mirror to turn aside one surge.", Vector3(-17, 0, -15), foot, 9)
			elif _stage == Q.HEADWORKS_HUSH_WARD:
				if _watch.visible:
					_tip("watch", "Tavi, Orsa and Renn hold the shutters open longer.", Vector3(6.5, 0, -28), foot, 4.5)
				if _helped("wind_holds"):
					_tip("wind", "Bellwether buys you a longer warning before every surge.", Vector3(-4, 0, -28), foot, 5)
		"headworks":
			if _stage == Q.HEADWORKS_THRESHOLD:
				if _helped("missing_rung"):
					_tip("punt", "Nole’s punt takes the last families uphill. He’s sent a rope for the sluice.", Vector3(0, 2.4, 11), foot, 3.8, true)
				if world.session.coast_story == "complete":
					_tip("fleet", "Iona’s brother leads the fleet out. His green sail marks a safe channel.", Vector3(0, 2.4, 2), foot, 3.6, true)
			if _stage == Q.HEADWORKS_SLUICE_TEST:
				if not _braced:
					_tip("line", "Signal Iven by the left wheel to stagger the guard.", ROPE, foot, 10)
				elif _helped("missing_rung"):
					_tip("line", "Nole’s line holds. Iven has caught the guard.", ROPE, foot, 12)
			if _stage == Q.HEADWORKS_SLUICE:
				_tip("answer", "Two lamps on Iven’s side. Answer once at the wheel.", ROPE, foot, 11)


func _tip(id: String, line: String, mark: Vector3, foot: Vector3, distance: float, narrative := false) -> void:
	if _shown.has(id) or mark.distance_squared_to(foot) > distance * distance: return
	_shown[id] = true
	if narrative and world.session.skip_quest_text: return
	world.app.toast(line)


func _build_signals() -> void:
	_signals = Node3D.new()
	add_child(_signals)
	_signs = Node3D.new()
	_signals.add_child(_signs)
	for point: Vector3 in [ECHO, REAL]:
		Props.lantern(_signals, point)
		Art.light(_signals, point + Vector3.UP)
		Props._torus(_signs, point + Vector3.UP * 0.04, 0.67, 0.78, Art.AQUA)
	Props._torus(_signs, REAL + Vector3.UP * 0.04, 1.02, 1.14, Art.AQUA)


func _rescue(drowned: bool) -> void:
	var scene := Node3D.new()
	scene.name = "DrownedProcession" if drowned else "LastChild"
	add_child(scene)
	var start := Vector3(-6.3, 0, -26.5) if drowned else Vector3(-5.5, 0, 10)
	var end := Vector3(4.5, 0, -21) if drowned else Vector3(0.15, 0, 15.4)
	if drowned and not _motion: end = start.lerp(end, 0.5)
	var direction := start.direction_to(end)
	var lead := Vector3.UP * 1.36 + direction * 1.5
	var guide := Art.guide(scene, start + lead)
	var count := 5 if drowned else 1
	for i in count:
		var role: String = ["ranger", "hood", "keeper", "mage", "traveller"][i] if drowned else "traveller"
		var offset := Vector3(-1.5 * (i % 2), 0, -1.34 * (i / 2)) if drowned else Vector3.ZERO
		var actor := _art.person(scene, role, start + offset, 0.75 if drowned else 0.5, drowned)
		actor.rotation.y = atan2(direction.x, direction.z)
		if _motion:
			actor.get_node("March").play("Walking_A")
			var walk := actor.create_tween()
			walk.tween_property(actor, "position", end + offset, 5.2)
			walk.tween_callback(actor.get_node("March").play.bind("Idle_A", 0.18))
		else:
			actor.position = end + offset
	if not drowned:
		var adult := _art.person(scene, "ranger", Vector3(1.4, 0, 15.7), 0.78)
		adult.rotation.y = -1.85
	if _motion:
		guide.create_tween().tween_property(guide, "position", end + lead, 5.2)
	else:
		guide.position = end + lead
	world.app.ambience.bell(1.42)
	if not world.session.skip_quest_text:
		world.app.toast("The same six fins. The same light. The drowned follow it home." if drowned
			else "A lamp with six brass fins guides a lost child to her mother.")
	var fade := scene.create_tween()
	fade.tween_interval(6.4)
	if _motion and drowned: fade.tween_property(scene, "position:y", -3.5, 1.5)
	fade.tween_callback(scene.queue_free)


func _build_glasses() -> void:
	_mirrors = Node3D.new()
	add_child(_mirrors)
	for point: Vector3 in GLASSES:
		var glass := Art.mirror(_mirrors, point)
		_art.person(glass, "mage" if world.session.data.calling == "Mage" else "keeper",
			Vector3(0, 0.16, -0.18), 0.7, true)
	_watch = Node3D.new()
	add_child(_watch)
	if _helped("high_road_voices"):
		for i in 3:
			var foot := Vector3(5.8 + i * 3.0, 0, -26.55)
			var guard := _art.person(_watch, ["ranger", "keeper", "hood"][i], foot, 0.8, true)
			guard.name = TRIO[i]
			guard.rotation.y = PI
			Props.marks(_watch, foot + Vector3.UP * 0.03)
			Props._box(_watch, foot + Vector3(0, 0.01, -2.0), Vector3(0.17, 0.06, 4.6), Art.AQUA, true)


func _cross_glass(dest: int) -> void:
	# The two fixed platforms lie on the same side of the refuge lock. Never
	# change story progress, skip an uncleared room or carry a falling velocity.
	var point: Vector3 = GLASSES[dest] + Vector3(0, 0.1, -1.55)
	world.player.global_position = point
	world.player.last_ground = point
	world.player.velocity = Vector3.ZERO
	world.player.reset_physics_interpolation()
	_guarded = true
	if is_instance_valid(world.hush_ward): world.hush_ward.reflection = true
	world.app.ambience.bell(1.75)
	world.app.toast("Your reflection will take the Warden’s next hit.")


func _build_crew() -> void:
	_craft = Node3D.new()
	add_child(_craft)
	if _helped("missing_rung"):
		_art.boat(_craft, false, Vector3(-6.15, -1.42, 9.6), _motion)
	if world.session.coast_story == "complete":
		_art.boat(_craft, true, Vector3(6.35, -1.42, 5.5), _motion)
	_stop = Node3D.new()
	add_child(_stop)
	Props.build(_stop, ROPE + Vector3(0, 0.03, -2.85), "mechanism")
	for x in [-11.5, -9.5]:
		_lights.append(Props.lantern(_stop, Vector3(x, -0.6, -38.8)))
		Props._box(_stop, Vector3(x, -0.8, -38.8), Vector3(0.44, 0.4, 0.44), Art.BRASS)
	for i in 18:
		var link := Props._torus(_stop, Vector3(-10.25 + i * 0.213, -0.9, -38.78), 0.092, 0.139, Art.BRASS)
		if i % 2: link.rotation.x = PI / 2.0


func _brace(automatic: bool) -> void:
	if _braced or not is_instance_valid(world.dungeon_guard) or world.dungeon_guard.hp <= 0: return
	_braced = true
	_targets.clear()
	for lamp in _lights: lamp.show()
	world.dungeon_guard.hit(38, Vector3.LEFT)
	world.dungeon_guard.stagger = 110
	world.app.ambience.call_home()
	if not automatic: world.app.toast("Iven takes the strain. Strike while the guard is caught.")
