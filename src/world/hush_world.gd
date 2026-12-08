extends Node3D

const Generator = preload("res://src/world/generator.gd")
const Festival = preload("res://src/game/festival_emergency.gd")
const EvidenceProps = preload("res://src/world/evidence_props.gd")
const FaneSluice = preload("res://src/world/fane_sluice.gd")
const BellWarden = preload("res://src/combat/bell_warden.gd")
const PEOPLE = ["miri", "tavin", "elin"]
const MERE_ANCHORS = {
	"mere_square": Vector2(0, 4), "mere_storehouse": Vector2(4, 0), "mere_bell": Vector2(-7, -1),
	"village_exit": Vector2(-16, 2), "hush_entry": Vector2(-38, 4), "hush_gather": Vector2(-28, 4),
}
const FANE_ANCHORS = {"surface_refuge": Vector2(15, -3), "fane_threshold": Vector2(10, -6), "route_diagram": Vector2(6, -8)}
const INN_ANCHORS = {"lysa": Vector2(-4, 6), "mending_box": Vector2(-5, -1), "miri_note": Vector2(4, 6), "handover": Vector2(12, 2)}
const MARKET_ANCHORS = {
	"festival_workbench": Vector2(-7, 9), "festival_refuge": Vector2(-14, 17),
	"festival_family": Vector2(-13, 8), "festival_workers": Vector2(-7, 17),
	"festival_volunteers": Vector2(-2, 13),
}
const FESTIVAL_CAST = {
	"family": ["carter", Color("8bba9f")],
	"workers": ["miller", Color("d79271")],
	"volunteers": ["recipient", Color("9eaee3")],
}
const MARK_STONE = Color("b3a394")
const SIGN_INK = Color("f6e4b9")
const HUSH_MARK = Color("baf2ea")
const STONE = Color("4c536d")
const WALK_SPEED = 5.4
const ESCORT_SPEED = 3.2
const ESCORT_LEASH = 6.5
const PORTAL_MARK_HEIGHT = 2.78

var world: Node3D
var people: Dictionary = {}
var crossing_gate: Area3D
var threshold_target: Area3D
var crossing_light: Node3D
var crossing_label: Label3D
var transfer_target: Area3D
var transfer_label: Label3D
var mark_light: Node3D
var mark_route: Label3D
var sluice: Node3D
var festival_arcade: Node3D
var festival_trace: Node3D
var festival_refuge: Label3D
var festival_groups: Dictionary = {}
var festival_stage := -1
var festival_escort := ""
var walk_library: AnimationLibrary
var crossing_open := false

static func anchor(host: Node3D, id: String) -> Vector3:
	var point := anchor_position(host.session.manifest, host.session.data, id)
	if point.is_finite() and host.session.data.space == "surface":
		point.y += host.terrain_height(point.x, point.z)
	return point

static func anchor_position(manifest: Dictionary, data: Dictionary, id: String) -> Vector3:
	var base = Vector3.INF
	var offset = Vector2.ZERO
	if MERE_ANCHORS.has(id):
		base = Generator.position(manifest, "recipient")
		offset = MERE_ANCHORS[id]
	elif FANE_ANCHORS.has(id):
		base = Generator.position(manifest, "fane")
		offset = FANE_ANCHORS[id]
	elif INN_ANCHORS.has(id):
		base = Generator.position(manifest, "inn")
		offset = INN_ANCHORS[id]
	elif MARKET_ANCHORS.has(id):
		base = Generator.position(manifest, "reeve")
		offset = MARKET_ANCHORS[id]
	elif id == "route_sketch":
		base = Generator.position(manifest, "miller") + Vector3(3, 0, 3)
	elif id == "fane_mark":
		return Vector3(3, 0.15, -17)
	elif id == "fane_sluice":
		return FaneSluice.WHEEL_POSITION + Vector3.UP * 0.15
	elif id == "fane_warden":
		return BellWarden.HOME
	elif id == "fane_upgrade":
		return FaneSluice.LENS_POSITION + Vector3.UP * 0.15 if FaneSluice.applies(data) else Vector3(-3, 0.15, -21)
	elif id == "return_threshold":
		return anchor_position(manifest, data, "hush_entry") + Vector3(-3, 0, 0)
	elif id == "meadow_boundary":
		return anchor_position(manifest, data, "mere_square") + Vector3(-10, 0, 0)
	elif manifest.positions.has(id):
		base = Generator.position(manifest, id)
	else:
		return Vector3.INF
	base += Vector3(offset.x, 0, offset.y)
	base.y = 0.15
	return base

func _ground(id: String) -> Vector3:
	return anchor(world, id) - Vector3.UP * 0.15

func build() -> void:
	match world.session.data.space:
		"surface": _surface()
		"dungeon": _dungeon()
		"hush": _hush()
	_build_people()
	refresh()

func _post(point: Vector3, title: String, id: String, prompt: String, colour: Color = SIGN_INK) -> Area3D:
	const FONT_SIZE := 20
	const PIXEL_SIZE := 0.012
	var board := point + Vector3(0, 1.13, 0.12)
	var text_width := ThemeDB.fallback_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	world.box(self, point + Vector3.UP * 0.58, Vector3(0.17, 1.16, 0.17), Color("6e5d4f"), false)
	world.box(self, board, Vector3(text_width * PIXEL_SIZE + 0.32, 0.54, 0.12), Color("645040"), false)
	var label: Label3D = world.sign_text(self, board + Vector3(0, 0, 0.064), title, FONT_SIZE, colour)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.pixel_size = PIXEL_SIZE
	label.outline_size = 1
	return world.target(self, point + Vector3.UP * 1.11, id, prompt)

func _plaque(point: Vector3, id: String, prompt: String) -> Area3D:
	world.box(self, point + Vector3.UP * 0.43, Vector3(0.92, 0.84, 0.55), MARK_STONE, false)
	return world.target(self, point + Vector3.UP, id, prompt)

func _surface() -> void:
	var dawn: bool = world.session.data.has("dawn_quest")
	if not dawn:
		var stone = Generator.position(world.session.manifest, "stone")
		_plaque(stone + Vector3(-2.7, 0, 1.8), "hush_waystone", "Read the old road")
		_post(_ground("route_sketch"), "MILLER’S ROUTE SKETCH", "hush_sketch", "Read the route sketch")
	if world.session.data.hush.site == "present":
		_village(false)
		if not dawn:
			var road = _ground("village_exit")
			transfer_target = world.target(self, road + Vector3.UP, "hush_transfer", "Leave Mere’s End behind")
			transfer_label = world.sign_text(self, road + Vector3.UP * 1.9, "WEST ROAD · WAYFARER’S REST", 20, SIGN_INK)
	else:
		_meadow()
		if world.session.data.has("festival"): _market_festival()
		if not dawn:
			var lysa = Node3D.new()
			lysa.name = "Lysa"
			lysa.position = _ground("lysa")
			add_child(lysa)
			world._npc_visual(lysa, "carter", Color("a6a785"))
			world.target(lysa, Vector3.UP, "hush_lysa", "Speak to Lysa", "hush")
			_plaque(_ground("mending_box"), "hush_mending_box", "Inspect the mending box")
			_plaque(_ground("miri_note"), "hush_miri_note", "Read Miri’s note")
			_plaque(_ground("handover"), "hush_handover", "Read the carter’s log")
	if not dawn:
		_plaque(_ground("route_diagram"), "hush_diagram", "Read the Fane route diagram")
	_threshold(_ground("fane_threshold"), false)
	_refuge()

func _market_festival() -> void:
	var workbench := _ground("festival_workbench")
	var dawn: bool = world.session.data.has("dawn_quest")
	if not dawn: _post(workbench, "MARKET WORKBENCH", "festival_workbench", "Find Halia")
	var halia := Node3D.new()
	halia.name = "Halia"
	halia.position = workbench if dawn else workbench + Vector3(-2.4, 0, -0.7)
	halia.position.y = world.terrain_height(halia.position.x, halia.position.z)
	add_child(halia)
	world._npc_visual(halia, "keeper", Color("acaa89"))
	if dawn:
		world.target(halia, Vector3.UP, "festival_workbench", "Talk to Halia", "object", 0.95)
		world.sign_text(halia, Vector3.UP * 2.15, "Halia", 20, HUSH_MARK)
	var refuge := _ground("festival_refuge")
	world.box(self, refuge + Vector3(0, 0.035, 0), Vector3(4, 0.07, 3.4), Color("83927a"), false)
	_post(refuge, "MARKET REFUGE", "festival_refuge", "Check the market refuge")
	festival_refuge = world.sign_text(self, refuge + Vector3(0, 2.75, 0), "", 19, HUSH_MARK)

	var arcade := workbench + Vector3(5, 0, -1)
	festival_arcade = Node3D.new()
	festival_arcade.position = arcade
	add_child(festival_arcade)
	for side in [-1.0, 1.0]:
		world.box(festival_arcade, Vector3(2.3 * side, 1.3, 0), Vector3(0.3, 2.6, 0.36), Color("876653"), false)
	world.box(festival_arcade, Vector3(0, 2.65, 0), Vector3(5, 0.28, 1.35), Color("ac8056"), false)
	world.sign_text(festival_arcade, Vector3.UP * 3.0, "EAST ARCADE", 19, SIGN_INK)
	festival_trace = Node3D.new()
	festival_trace.position = arcade
	add_child(festival_trace)
	for side in [-1.0, 1.0]:
		world.box(festival_trace, Vector3(2.3 * side, 0.04, 0), Vector3(0.3, 0.08, 1.35), HUSH_MARK, false)
	world.sign_text(festival_trace, Vector3.UP * 1.1, "◇  RIFT", 19, HUSH_MARK)
	for group: String in FESTIVAL_CAST:
		var id := "festival_" + group
		var actor := Node3D.new()
		actor.name = group.capitalize()
		var street := _ground(id)
		actor.position = street
		add_child(actor)
		var appearance: Array = FESTIVAL_CAST[group]
		world._npc_visual(actor, appearance[0], appearance[1])
		var label: Label3D = world.sign_text(actor, Vector3.UP * 2.15, Festival.GROUPS[group].name, 19, HUSH_MARK)
		var target: Area3D = world.target(actor, Vector3.UP, id, Festival.RESCUE_GOALS[group], "object", 0.95)
		var safe := refuge + Vector3(2.4 * (festival_groups.size() - 1), 0, -2.4)
		safe.y = world.terrain_height(safe.x, safe.z)
		var visual := actor.get_node("NpcVisual") as Node3D
		visual.rotation.y = PI
		var animator := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
		animator.add_animation_library("move", _walk_clip())
		var lane := Node3D.new()
		add_child(lane)
		var marks := maxi(2, roundi(street.distance_to(safe) / 1.65))
		for index in range(1, marks):
			var point := street.lerp(safe, float(index) / marks)
			point.y = world.terrain_height(point.x, point.z) + 0.045
			var mark: Node3D = world.box(lane, point, Vector3(0.28, 0.06, 0.28), HUSH_MARK, false)
			mark.rotation.y = PI / 4.0
		lane.hide()
		festival_groups[group] = {"actor": actor, "label": label, "target": target, "street": street,
			"safe": safe, "lane": lane, "animator": animator}


func _dungeon() -> void:
	var mark = _ground("fane_mark")
	_plaque(mark, "hush_mark", "Inspect the surveyor’s mark")
	mark_light = EvidenceProps.marks(self, mark + Vector3(0, 0.87, 0.34))
	mark_light.rotation.x = PI / 2.0
	if FaneSluice.applies(world.session.data):
		mark_route = world.sign_text(self, mark + Vector3(-0.3, 2.07, 0), "← DRAIN WHEEL", 18, HUSH_MARK)
		sluice = FaneSluice.new()
		sluice.name = "ArchiveSluice"
		sluice.world = world
		add_child(sluice)
	_plaque(_ground("fane_upgrade"), "hush_upgrade", "Fit the lantern’s second lens")

func _hush() -> void:
	var entry = _ground("hush_entry")
	var center = entry + Vector3(25, 0, -1)
	world.box(self, center - Vector3.UP * 0.3, Vector3(64, 0.6, 37), Color("4b4960"))
	for side in [-1, 1]:
		world.box(self, center + Vector3(side * 32, 0.8, 0), Vector3(1.0, 1.6, 37), STONE)
		world.box(self, center + Vector3(0, 0.8, side * 18.5), Vector3(64, 1.6, 1.0), STONE)
	for i in 8:
		var route = entry + Vector3(i * 6.0 + 4.5, 0.013, 0)
		world.box(self, route, Vector3(5.6, 0.025, 4.6), Color("77748a"), false)
		for side in [-1, 1]:
			world.box(self, route + Vector3(0, 0.24, side * 2.85), Vector3(0.28, 0.48, 0.28), HUSH_MARK, false)
	_village(true)
	_threshold(_ground("return_threshold"), true)
	_post(_ground("hush_gather") + Vector3(0, 0, 3), "GATHERING POINT · ← RETURN", "hush_gather", "Check the group at the gathering point", HUSH_MARK)
	_plaque(_ground("mere_storehouse") + Vector3(6, 0, 4.5), "hush_roster", "Read the storekeeper’s list")
	_plaque(_ground("mere_square") + Vector3(-3, 0, 3.5), "hush_message", "Read Miri’s notice")

func _village(in_hush: bool) -> void:
	var bell = _ground("mere_bell")
	var wood = Color("6d5148")
	for side in [-1, 1]:
		world.box(self, bell + Vector3(0.9 * side, 1.5, 0), Vector3(0.22, 3, 0.22), wood, false)
	world.box(self, bell + Vector3.UP * 3.0, Vector3(2.1, 0.24, 0.3), wood, false)
	world.cylinder(self, bell + Vector3.UP * 2.35, 0.46, 0.22, 0.72, Color("d2aa65"))
	world.sign_text(self, bell + Vector3.UP * 3.36, "MERE’S END · BELL", 20, SIGN_INK)
	var square = _ground("mere_square")
	world.box(self, square + Vector3(0, 0.012, 0), Vector3(9, 0.023, 7), Color("94866d") if not in_hush else Color("8a8186"), false)
	world.sign_text(self, square + Vector3(2.5, 1.85, 2.5), "MERE’S END · SQUARE", 21, SIGN_INK)
	if in_hush:
		world._mere_storehouse("MERE'S END · STOREHOUSE")
	elif not world.session.data.has("dawn_quest"):
		world.target(self, square + Vector3(-2.6, 1.0, 2.5), "hush_visit", "Take in Mere’s End")

func _meadow() -> void:
	var center = _ground("mere_square")
	var mark = Color("aaa98f")
	for side in [-1, 1]:
		world.box(self, center + Vector3(6.0 * side, 0.035, -3), Vector3(0.14, 0.07, 17), mark, false)
		world.box(self, center + Vector3(0, 0.035, -3 + 8.5 * side), Vector3(12, 0.07, 0.14), mark, false)
	var point = _ground("meadow_boundary")
	if world.session.data.has("dawn_quest"):
		world.sign_text(self, point + Vector3.UP * 1.3, "MERE’S END · VANISHED", 22, HUSH_MARK)
	else:
		_post(point, "THE ROAD ENDS HERE", "hush_boundary", "Inspect the empty meadow")
	var bell = _ground("mere_bell")
	world.sign_text(self, bell + Vector3.UP * 1.0, "◇  BELL ECHO", 21, SIGN_INK)

func _threshold(point: Vector3, in_hush: bool) -> void:
	var root = Node3D.new()
	root.name = "ReturnThreshold" if in_hush else "FaneThreshold"
	root.position = point
	root.rotation.y = PI / 2.0 if in_hush else 0.0
	add_child(root)
	for side in [-1, 1]:
		world.box(root, Vector3(1.45 * side, 1.4, 0), Vector3(0.6, 2.8, 0.8), STONE)
	world.box(root, Vector3.UP * 2.9, Vector3(3.5, 0.45, 0.92), STONE, false)
	crossing_light = EvidenceProps.marks(root, Vector3(0, PORTAL_MARK_HEIGHT, 0.5))
	crossing_light.rotation.x = PI / 2.0
	if in_hush:
		world.sign_text(root, Vector3.UP * 3.36, "RETURN · SUNKEN FANE", 25, HUSH_MARK)
		world.target(root, Vector3.UP * 1.25, "hush_return", "Return to the Fane refuge", "portal", 1.35)
		return
	threshold_target = world.target(root, Vector3.UP * 1.25, "hush_threshold", "Inspect the Fane threshold", "hush", 1.35)
	crossing_gate = world.target(root, Vector3.UP * 1.25, "hush_enter", "Enter the Hollow Road to Mere’s End", "portal", 1.35)
	crossing_label = world.sign_text(root, Vector3.UP * 3.36, "FANE THRESHOLD", 23, HUSH_MARK)
	crossing_light.hide()
	crossing_gate.collision_layer = 0

func _refuge() -> void:
	var point = _ground("surface_refuge")
	for side in [-1, 1]:
		world.box(self, point + Vector3(2.9 * side, 0.5, 3.3), Vector3(0.18, 1.0, 0.18), Color("a57d59"), false)
		world.box(self, point + Vector3(2.9 * side, 1.05, 3.3), Vector3(0.4, 0.45, 0.4), Color("edca91"), false)
	_post(point + Vector3(0, 0, 3.2), "FANE REFUGE", "hush_refuge", "Check who reached the refuge")

func _build_people() -> void:
	var records: Dictionary = world.session.hush_people()
	for index in PEOPLE.size():
		var id = PEOPLE[index]
		var record: Dictionary = records[id]
		if record.space != world.session.data.space or people.has(id): continue
		if record.status == "present" and world.session.data.has("dawn_quest"): continue
		var actor = CharacterBody3D.new()
		actor.name = record.name
		actor.add_to_group("hush_survivor")
		actor.set_meta("person_id", id)
		actor.collision_layer = 0
		actor.collision_mask = 1
		var station: String = record.anchor
		if record.status == "missing" and world.app.has_method("hush_person_on_watch") and world.app.hush_person_on_watch(id):
			station = "hush_gather"
		actor.position = anchor(world, station)
		if station == "surface_refuge": actor.position += Vector3((index - 1) * 1.7, 0, 1.9)
		elif station in ["hush_entry", "hush_gather"]: actor.position.z += _lane(index)
		elif station == "mere_storehouse": actor.position += Vector3(index * 1.65, 0, 1.3)
		else: actor.position += Vector3(index * 1.55, 0, -1.4)
		if world.session.data.space == "surface":
			actor.position.y = world.terrain_height(actor.position.x, actor.position.z)
		var collider = CollisionShape3D.new()
		var capsule = CapsuleShape3D.new()
		capsule.height = 1.35
		capsule.radius = 0.22
		collider.shape = capsule
		collider.position.y = 0.675
		actor.add_child(collider)
		add_child(actor)
		world._npc_visual(actor, ["miller", "carter", "recipient"][index], [Color("bc967c"), Color("7ea397"), Color("beadc4")][index])
		var visual = actor.get_node("NpcVisual")
		visual.rotation.y = PI
		var animator = visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
		animator.add_animation_library("move", _walk_clip())
		world.target(actor, Vector3.UP, "hush_person/" + id, record.name, "hush")
		people[id] = {"actor": actor, "animator": animator}

func _walk_clip() -> AnimationLibrary:
	if walk_library != null: return walk_library
	var source = load("res://assets/kaykit/Rig_Medium_MovementBasic.glb").instantiate()
	var clip: Animation = source.get_node("AnimationPlayer").get_animation("Walking_A").duplicate(true)
	for index in range(clip.get_track_count() - 1, -1, -1):
		if not str(clip.track_get_path(index)).begins_with("Rig_Medium/Skeleton3D:"): clip.remove_track(index)
	clip.loop_mode = Animation.LOOP_LINEAR
	walk_library = AnimationLibrary.new()
	walk_library.add_animation("Walking_A", clip)
	source.free()
	return walk_library

func refresh() -> void:
	var miri: Dictionary = people.get("miri", {})
	if world.session.data.space == "surface" and not miri.is_empty() and not miri.get("home_at_inn", false) \
			and world.session.data.hush.people.miri.status == "returned" \
			and world.app.has_method("hush_miri_at_inn") and world.app.hush_miri_at_inn():
		var point := Generator.position(world.session.manifest, "inn") + Vector3(6, 0, 4.2)
		point.y = world.terrain_height(point.x, point.z)
		miri.actor.position = point
		miri.home_at_inn = true
	if is_instance_valid(festival_arcade):
		var record: Dictionary = world.session.data.festival
		var stages: int = record.get("steps", []).size() + 1 if not record.is_empty() else 0
		var escort := Festival.escort_group(record)
		if stages != festival_stage or escort != festival_escort:
			festival_stage = stages
			festival_escort = escort
			festival_arcade.visible = stages == 0
			festival_trace.visible = stages != 0
			var outcomes := Festival.outcomes(record)
			for group: String in festival_groups:
				var view: Dictionary = festival_groups[group]
				var status: String = outcomes[group].status
				view.actor.visible = status != "missing"
				view.actor.position = view.safe if status == "safe" else view.street
				view.label.text = "Safe · " + Festival.GROUPS[group].name if status == "safe" else Festival.GROUPS[group].name
				view.target.collision_layer = 8 if stages > 0 and status == "present" and escort.is_empty() else 0
				view.lane.visible = group == escort
				view.animator.play(&"Idle_A", 0.14)
		var refuge_sign := ""
		if world.app.has_method("market_accounting_available") and world.app.market_accounting_available():
			refuge_sign = "MARKET REFUGE · ROLL CALL"
		elif Festival.finished(record):
			refuge_sign = "MARKET REFUGE · SAFE"
		elif stages > 0:
			refuge_sign = "MARKET REFUGE · SHELTER HERE"
		if festival_refuge.text != refuge_sign: festival_refuge.text = refuge_sign
	var state: Dictionary = world.session.data.hush
	if crossing_gate != null:
		var sealed: bool = world.app.has_method("hush_crossing_sealed") and world.app.hush_crossing_sealed()
		var open: bool = state.crossing == "revealed" and not sealed
		if crossing_open != open:
			crossing_open = open
			crossing_gate.collision_layer = 8 if open else 0
			threshold_target.collision_layer = 0 if open else 8
			crossing_light.visible = open
		var sign := "HOLLOW ROAD · MERE’S END ◇" if open else "FANE THRESHOLD"
		if sealed:
			sign = "FANE THRESHOLD · SEALED"
		elif open and world.app.has_method("hush_crossing_sign"):
			var outcome: String = world.app.hush_crossing_sign()
			if not outcome.is_empty(): sign = outcome
		crossing_label.text = sign
	if crossing_light != null and crossing_light.visible:
		var motion: float = clampf(world.app.settings.get("bob", 1.0), 0.0, 1.0)
		crossing_light.position.y = PORTAL_MARK_HEIGHT + sin(world.pulse * 2.0) * 0.05 * motion
	if transfer_target != null:
		var can_leave: bool = world.session.data.get("completed", false)
		transfer_target.collision_layer = 8 if can_leave else 0
		transfer_label.visible = can_leave and (world.player == null or world.traveller_position().distance_to(transfer_label.position) < 26.0)
	if mark_light != null: mark_light.visible = state.evidence.has("read_mark")
	if mark_route != null: mark_route.visible = state.evidence.has("read_mark")
	if sluice != null: sluice.refresh(world.session.data)

func _lane(index: int) -> float:
	return float(index - 1) * 1.18

func advance(delta: float) -> void:
	if not festival_escort.is_empty():
		_advance_festival_escort(delta)
	if world.session.data.space != "hush": return
	var return_point = anchor(world, "hush_entry")
	var square = anchor(world, "mere_square")
	var gather = anchor(world, "hush_gather")
	for id in people:
		var view: Dictionary = people[id]
		var actor: CharacterBody3D = view.actor
		var index = PEOPLE.find(id)
		var following: bool = world.session.hush_people()[id].status == "follow"
		var lane_z = return_point.z + _lane(index)
		var velocity = Vector3.ZERO
		if following:
			var player_x: float = world.player.position.x
			var goal = Vector3(clampf(player_x + 2.4, return_point.x, square.x + 2.0), actor.position.y, lane_z)
			if absf(player_x - gather.x) < 1.5: goal.x = gather.x
			if player_x < return_point.x + 2.5: goal.x = return_point.x
			# Reach the clear road from the yard before moving down the lane.
			if absf(actor.position.z - lane_z) > 0.24: goal.x = actor.position.x
			var offset: Vector3 = goal - actor.position
			if offset.length() > 0.10: velocity = offset.limit_length(WALK_SPEED * delta) / delta
		actor.velocity = velocity + Vector3.DOWN * 0.8
		actor.move_and_slide()
		var moved = Vector2(actor.get_real_velocity().x, actor.get_real_velocity().z).length() > 0.25
		var clip = &"move/Walking_A" if moved else &"Idle_A"
		if moved: actor.rotation.y = atan2(-velocity.x, -velocity.z)
		if view.animator.current_animation != clip: view.animator.play(clip, 0.14)

func festival_escort_position() -> Vector3:
	if festival_escort.is_empty(): return Vector3.INF
	return festival_groups[festival_escort].actor.position


func festival_escort_ready() -> bool:
	if festival_escort.is_empty(): return false
	var view: Dictionary = festival_groups[festival_escort]
	return view.actor.position.distance_to(view.safe) < 0.45


func _advance_festival_escort(delta: float) -> void:
	var view: Dictionary = festival_groups[festival_escort]
	var actor: Node3D = view.actor
	var player_position: Vector3 = world.traveller_position()
	var start := Vector2(view.street.x, view.street.z)
	var finish := Vector2(view.safe.x, view.safe.z)
	var feet := Vector2(actor.position.x, actor.position.z)
	var player_feet := Vector2(player_position.x, player_position.z)
	var lane := (finish - start).normalized()
	var player_ahead := (player_feet - feet).dot(lane) > 1.0 or player_feet.distance_to(finish) < 3.5
	var should_walk := feet.distance_to(player_feet) <= ESCORT_LEASH and player_ahead and not festival_escort_ready()
	if should_walk:
		var next := feet.move_toward(finish, ESCORT_SPEED * delta)
		actor.position = Vector3(next.x, world.terrain_height(next.x, next.y), next.y)
		actor.rotation.y = atan2(-lane.x, -lane.y)
	var clip := &"move/Walking_A" if should_walk else &"Idle_A"
	if view.animator.current_animation != clip: view.animator.play(clip, 0.14)
	var group_name: String = Festival.GROUPS[festival_escort].name
	if festival_escort_ready(): view.label.text = "At shelter · " + group_name
	elif should_walk: view.label.text = "Following · " + group_name
	else: view.label.text = "Waiting · " + group_name


func survivor_at_gathering_point(id: String) -> bool:
	if world.session.data.space != "hush" or not people.has(id): return false
	return people[id].actor.position.distance_to(anchor(world, "hush_gather")) < 1.95


func survivors_at_return() -> Array[String]:
	var result: Array[String] = []
	var entry = anchor(world, "hush_entry")
	for id in people:
		if world.session.hush_people()[id].status == "follow" and people[id].actor.position.distance_to(entry) < 1.95:
			result.append(id)
	return result

func reached_anchors() -> Dictionary:
	var result = {}
	if world.session.data.space != "hush": return result
	var arriving: Array[String] = survivors_at_return()
	for id in people:
		var record: Dictionary = world.session.hush_people()[id]
		if id in arriving and record.anchor != "hush_entry": result[id] = "hush_entry"
		elif record.status == "follow" and record.anchor not in ["hush_gather", "hush_entry"] and survivor_at_gathering_point(id):
			result[id] = "hush_gather"
	return result
