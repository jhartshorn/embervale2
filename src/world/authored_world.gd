extends Node3D

signal construction_finished

const Depths := preload("res://src/world/keeper_depths.gd")
const Sluice := preload("res://src/world/mire_sluice.gd")
const RoadScenes := preload("res://src/world/keeper_roads.gd")
const Homeward := preload("res://src/world/keeper_homeward.gd")

const Doorways := preload("res://src/world/authored_doorways.gd")
const Home := preload("res://src/world/authored_home.gd")
const Wildlife := preload("res://src/world/authored_wildlife.gd")
const Routines := preload("res://src/world/authored_routines.gd")
const Almanac := preload("res://src/game/authored_almanac.gd")
const Terrain = preload("res://src/world/campaign_terrain.gd")
const Waysides = preload("res://src/world/authored_waysides.gd")
const Daylight = preload("res://src/world/authored_daylight.gd")
const Surface = preload("res://src/world/authored_surface.gd")
const CoastStory = preload("res://src/world/authored_coast_story.gd")
const ValleySites = preload("res://src/world/authored_valley_sites.gd")
const Interior = preload("res://src/world/authored_interior.gd")
const GateInterior = preload("res://src/world/authored_gate_interior.gd")
const SeaGate = preload("res://src/world/authored_sea_gate_trials.gd")
const Patrols = preload("res://src/world/authored_patrols.gd")
const Enemy = preload("res://src/combat/enemy.gd")
const HushWard = preload("res://src/combat/authored_hush_ward.gd")
const PressureGallery = preload("res://src/world/authored_pressure_gallery.gd")
const GateEntrances = preload("res://src/world/authored_overland_gates.gd")
const RegionalSites = preload("res://src/world/authored_regional_sites.gd")
const QuestSites = preload("res://src/world/authored_quest_sites.gd")
const SideSites = preload("res://src/world/authored_side_sites.gd")
const SideQuests = preload("res://src/game/authored_side_quests.gd")
const BiomeDressing = preload("res://src/world/authored_biome_dressing.gd")
const JunctionSigns = preload("res://src/world/authored_junction_signs.gd")
const Session = preload("res://src/game/authored_session.gd")
const Player = preload("res://src/player/player.gd")
const Combat = preload("res://src/combat/player_combat.gd")
const Quest = preload("res://src/game/authored_quest.gd")
const INTERACT_DISTANCE := 3.0
const MAX_WARMUP_FRAMES := 48
static var _first_draw_prepared := false
const OUTSIDE_PROMPT := "The ridges and sea mark the edge of Embervale."
const SURFACE_SITES := Session.SURFACE_SITES
const PORTAL_IDS := {
	"sunken_fane": "fane_entry", "sea_gate": "sea_gate_entry", "headworks": "headworks_entry",
	"stillmere_outlook": "pressure_gallery_entry",
}
const PORTAL_APPROACH := Vector2(0, 2.45)
const HUSH_WARDS := {
	Quest.HUSH_SHADOW_GUARD: ["hush", "hush_shadow_spawn"],
	Quest.HEADWORKS_HUSH_WARD: ["headworks_hush", "headworks_hush_ward_spawn"],
}

# Dungeon checkpoints store the last room cleared. An unfinished fight
# restarts on return and never consumes a countryside patrol record.
class RoomGuard extends Enemy:
	func _starting_health() -> int:
		return max_hp

	func _record_damage(amount: int, _credit_player: bool) -> bool:
		if hp <= 0 or amount <= 0: return false
		hp = maxi(0, hp - amount)
		return true

	func _aware_of_player(distance: float, target: Vector3) -> bool:
		return _can_notice_player(distance, target) and home.distance_to(target) < 15.0

	func _pursuit_destination(_distance: float, target: Vector3, aware: bool) -> Vector3:
		return target if aware else Vector3.INF

	func _move_towards(target: Vector3, delta: float, speed: float) -> void:
		# A clear line of sight can span water between two walkways.
		var ahead := global_position.move_toward(target, 0.65)
		var ray := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.45, ahead - Vector3.UP * 0.55, 1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			velocity = Vector3.ZERO
			return
		super._move_towards(target, delta, speed)


var app: Node
var session: RefCounted
var router: RefCounted
var geography: RefCounted
var roads: RefCounted
var player: CharacterBody3D
var patrols: Node
var hush_ward: Node3D
var dungeon_guard: CharacterBody3D
var navigation_ready := false
var retry_checkpoint := false
var bolt_target_marker: MeshInstance3D
var terrain: Node3D
var doorways: Node3D
var home: Node3D
var _doorstep: Vector3
var _return_yaw: float
var wildlife: Node3D
var routines: Node3D
var waysides: Node3D
var daylight: Node3D
var surface: Node3D
var interior: Node3D
var coast: Node3D
var valley_sites: Node3D
var regional_sites: Node3D
var quest_sites: Node3D
var side_sites: Node3D
var biome_dressing: Node3D
var junction_signs: Node3D
var depths: Node3D
var sluice: Node3D
var roads_scene: Node3D
var homeward: Node3D
var lamp_raised := false
var staged_start := false
var construction_complete := false
var spawn_checked := false
var enemies: Array[Node3D] = []
var projectiles: Array[Dictionary] = []
var active_area := ""
var _landmarks := {}


func _ready() -> void:
	active_area = session.area
	for site: Dictionary in geography.landmarks():
		_landmarks[site.id] = site
	if active_area == "surface":
		if not await _build_surface(): return
	else:
		match active_area:
			"fane", "hush":
				interior = Interior.new()
			"sea_gate":
				interior = SeaGate.new()
			"pressure_gallery":
				interior = PressureGallery.new()
			_:
				interior = GateInterior.new()
		interior.motion = app.settings.get("bob", 1.0) > 0.0
		interior.space_id = active_area
		add_child(interior)
		update_quest()
	var start := anchor(session.checkpoint)
	if not start.is_finite():
		push_error("Missing authored checkpoint: " + session.checkpoint)
		return
	if active_area == "surface":
		var offset := Vector2(-1.6, 3.8) if session.checkpoint == "wayfarers_rest" else PORTAL_APPROACH
		var map_start: Vector3 = surface.to_local(start)
		if session.checkpoint in ["wayfarers_rest", "tidewatch"]:
			map_start = surface.road_position(_landmarks[session.checkpoint].point)
		var arrival := Vector2(map_start.x, map_start.z) + offset
		start = surface.to_global(surface.road_position(arrival) + Vector3.UP * 0.15)
	else:
		var spawn_offset := Vector3(0, 0.13, 0)
		if session.checkpoint == "entry" or session.checkpoint == "fane_threshold":
			spawn_offset.z = 0.8
		start += spawn_offset
	session.data.position = [start.x, start.y, start.z]
	player = Player.new()
	player.app = app
	player.world = self
	player.session = session
	player.router = router
	player.use_overland_lamp = false
	add_child(player)
	# A pre-exploration dungeon save starts with its surface entrance on the map.
	record_visit(global_map_point())
	if is_instance_valid(terrain):
		terrain.focus = player
		patrols = Patrols.new()
		patrols.world = self
		add_child(patrols)
		roads_scene = RoadScenes.new()
		roads_scene.world = self
		surface.add_child(roads_scene)
		sluice = Sluice.new()
		sluice.world = self
		surface.add_child(sluice)
	if (staged_start and not _first_draw_prepared and DisplayServer.window_can_draw()
			and RenderingServer.get_current_rendering_method() == "gl_compatibility"):
		if not await _prepare_first_draw(): return
		_first_draw_prepared = true
	homeward = Homeward.new()
	homeward.world = self
	add_child(homeward)
	if active_area != "surface":
		depths = Depths.new()
		depths.world = self
		add_child(depths)
	construction_complete = true
	construction_finished.emit()
	_finish_spawn.call_deferred()


func _finish_spawn() -> void:
	if not is_inside_tree(): return
	var scene := get_tree()
	await scene.physics_frame
	await scene.physics_frame
	if not is_inside_tree(): return
	# The starting position includes a little clearance. Ground the player
	# before removing the modal, while normal movement is still suspended.
	if staged_start: player.apply_floor_snap()
	spawn_checked = true


func _next_build_frame() -> bool:
	# Frame signals still arrive while gameplay is paused. The journey may
	# have been closed while the loading screen was drawing.
	await get_tree().process_frame
	return is_inside_tree() and not is_queued_for_deletion()


func _prepare_first_draw() -> bool:
	# Compatibility compiles materials on first use. Drawing the whole village
	# in one pass can stall the loading animation for several seconds. Reveal
	# it in batches behind the opaque menu, before physics or controls start.
	var visuals: Array[GeometryInstance3D] = []
	for item: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if item.is_visible_in_tree(): visuals.append(item)
	for item in visuals: item.hide()
	var next := 0
	# The terrain comes first and the animated actors come last. Give those
	# distinct materials smaller batches than the repeated village scenery.
	for frame in MAX_WARMUP_FRAMES:
		var progress := float(frame + 1) / MAX_WARMUP_FRAMES
		var end := ceili(visuals.size() * ease(progress, -2.5))
		if end <= next: continue
		for index in range(next, end):
			if is_instance_valid(visuals[index]): visuals[index].show()
		next = end
		if next == visuals.size(): break
		if not await _next_build_frame(): return false
	return true


func _build_surface() -> bool:
	var start: Vector2 = _landmarks[session.checkpoint].point
	if session.checkpoint == "sunken_fane": start += PORTAL_APPROACH
	var origin := Vector2i.ZERO
	if maxf(absf(start.x), absf(start.y)) >= 1024.0:
		origin = Vector2i(floori(start.x / Terrain.CHUNK_SIZE), floori(start.y / Terrain.CHUNK_SIZE))
	var shift := Vector3(origin.x, 0, origin.y) * Terrain.CHUNK_SIZE
	terrain = Terrain.new()
	terrain.authored_geography = geography
	terrain.origin_chunk_x = origin.x
	terrain.origin_chunk_z = origin.y
	terrain.initial_position = Vector3(start.x, geography.height_at(start.x, start.y), start.y) - shift
	terrain.defer_initial_chunks = staged_start
	add_child(terrain)
	if staged_start:
		while not terrain.build_initial_chunk_batch(2):
			if not await _next_build_frame(): return false
	surface = Surface.new()
	surface.terrain = terrain
	surface.position = -shift
	surface.geography = geography
	add_child(surface)
	if staged_start and not await _next_build_frame(): return false
	coast = CoastStory.new()
	coast.geography = geography
	surface.add_child(coast)
	daylight = Daylight.new()
	surface.add_child(daylight)
	refresh_sky(start)
	valley_sites = ValleySites.new()
	valley_sites.geography = geography
	surface.add_child(valley_sites)
	var entrances := GateEntrances.new()
	entrances.geography = geography
	surface.add_child(entrances)
	surface.entrance_pins.merge(entrances.entrance_pins)
	regional_sites = RegionalSites.new()
	regional_sites.geography = geography
	regional_sites.motion = app.settings.get("bob", 1.0)
	regional_sites.set_stories(session.side_quests)
	surface.add_child(regional_sites)
	regional_sites.update_nearby(start, true)
	quest_sites = QuestSites.new()
	quest_sites.geography = geography
	quest_sites.set_quest_stage(session.quest.stage)
	surface.add_child(quest_sites)
	quest_sites.update_nearby(start, true)
	side_sites = SideSites.new()
	side_sites.geography = geography
	side_sites.set_state(session.side_quests)
	surface.add_child(side_sites)
	side_sites.update_nearby(start, true)
	if staged_start and not await _next_build_frame(): return false
	biome_dressing = BiomeDressing.new()
	biome_dressing.geography = geography
	biome_dressing.motion = app.settings.get("bob", 1.0)
	surface.add_child(biome_dressing)
	biome_dressing.update_nearby(start, true)
	if staged_start and not await _next_build_frame(): return false
	junction_signs = JunctionSigns.new()
	junction_signs.geography = geography
	surface.add_child(junction_signs)
	junction_signs.update_nearby(start, true)
	waysides = Waysides.new()
	waysides.geography = geography
	waysides.motion = app.settings.get("bob", 1.0)
	surface.add_child(waysides)
	waysides.update_nearby(start, session.keepsakes)
	doorways = Doorways.new()
	surface.add_child(doorways)
	wildlife = Wildlife.new()
	wildlife.geography = geography
	wildlife.motion = app.settings.get("bob", 1.0)
	surface.add_child(wildlife)
	routines = Routines.new()
	routines.geography = geography
	routines.surface = surface
	routines.regional_sites = regional_sites
	routines.coast = coast
	routines.retired_keeper = session.quest.get("charter") == "seal"
	routines.motion = app.settings.get("bob", 1.0)
	surface.add_child(routines)
	refresh_life(start)
	_build_perimeter()
	update_quest()
	return true


func update_quest() -> void:
	if active_area == "fane":
		interior.set_lantern_claimed(session.data.lantern)
		interior.set_arch_open(session.quest.stage == Quest.FANE_THRESHOLD or Quest.can_reenter_fane_hush(session.quest))
	if active_area == "surface":
		surface.set_tidewatch_warning(Quest.warned(session.quest))
		routines.harbour_warning = session.quest.stage in [Quest.SEA_GATE_PRIME, Quest.SEA_GATE_SHUTTER]
		coast.set_state(session.coast_story)
		surface.harbour.fleet.set_signal(session.coast_story in [CoastStory.LIT, CoastStory.COMPLETE])
		quest_sites.set_quest_stage(session.quest.stage)
		side_sites.set_state(session.side_quests)
		regional_sites.set_stories(session.side_quests)
	else:
		interior.set_quest_stage(session.quest.stage)
		if active_area == "headworks":
			interior.set_charter_outcome(session.quest.get("charter", ""))
		_sync_hush_ward()
		_sync_guard()
		if depths: depths.refresh()
	if homeward: homeward.refresh()
	if sluice: sluice.refresh()


func toggle_lamp() -> void:
	if not session.data.lantern:
		app.toast("Find Iven’s lamp inside the Sunken Fane.")
		return
	lamp_raised = not lamp_raised
	if roads_scene: roads_scene.refresh()
	if depths: depths.refresh()
	homeward.refresh()
	app.ambience.bell(1.65 if lamp_raised else 0.82)
	if not homeward.epilogue or not homeward.epilogue.guiding():
		app.toast("Lamp raised · Look for traces of the Hush." if lamp_raised else "Lamp lowered.")


func _sync_guard() -> void:
	var stage: String = session.quest.stage
	if is_instance_valid(dungeon_guard):
		if dungeon_guard.id == stage: return
		enemies.erase(dungeon_guard)
		if dungeon_guard.hp > 0: dungeon_guard.queue_free()
		dungeon_guard = null
	if not Quest.GUARDS.has(stage) or Quest.STAGES[stage].space != active_area: return
	dungeon_guard = RoomGuard.new()
	dungeon_guard.world = self
	dungeon_guard.id = stage
	dungeon_guard.kind = Quest.GUARDS[stage]
	dungeon_guard.position = interior.anchor(stage) + Vector3.UP * 0.1
	add_child(dungeon_guard)
	enemies.append(dungeon_guard)


func completed_room() -> bool:
	var stage: String = session.quest.stage
	if retry_checkpoint or not spawn_checked or session.data.hp <= 0: return false
	if is_instance_valid(dungeon_guard): return dungeon_guard.hp == 0
	if is_instance_valid(hush_ward): return hush_ward.hp == 0
	if stage not in Quest.CROSSINGS or Quest.STAGES[stage].space != active_area: return false
	var point := player.global_position
	return player.is_on_floor() and interior.crossed(stage, Vector2(point.x, point.z))


func _sync_hush_ward() -> void:
	var stage: String = session.quest.stage
	if is_instance_valid(hush_ward):
		if hush_ward.id == stage: return
		enemies.erase(hush_ward)
		hush_ward.queue_free()
		hush_ward = null
	var station: Array = HUSH_WARDS.get(stage, [])
	if station.is_empty() or station[0] != active_area: return
	var at: Vector3 = interior.anchor(station[1])
	if not at.is_finite():
		push_error("Missing Hush encounter anchor: " + station[1])
		return
	hush_ward = HushWard.new()
	hush_ward.world = self
	hush_ward.id = stage
	hush_ward.upper = active_area == "headworks_hush"
	hush_ward.position = at
	add_child(hush_ward)


func ward_blocks(id: String) -> bool:
	return HUSH_WARDS.has(id) and (not is_instance_valid(hush_ward) or hush_ward.hp > 0)


func anchor(id: String) -> Vector3:
	if id.begins_with("tale_coda") and homeward and homeward.epilogue:
		for target in homeward.epilogue.targets():
			if target.id == id: return target.position
	if active_area == "surface":
		if id.begins_with("brine_") and id != "brine_head":
			for target in coast.targets(session.coast_story):
				if target.id == id: return target.position
		if id in ["alder_hollow", "cinder_overlook"]:
			for target in valley_sites.targets():
				if target.id == id: return target.position
		if id == "fane_entry":
			var map_point: Vector2 = _landmarks.sunken_fane.point + Surface.FANE_ARCH_OFFSET + PORTAL_APPROACH
			return surface.to_global(surface.ground(map_point, 0.10))
		if id in ["sea_gate_entry", "sea_gate_locked"]: return surface.anchor("sea_gate")
		if id in ["headworks_entry", "headworks_locked"]: return surface.anchor("headworks")
		if id.begins_with("local_"): return routines.anchor(id)
		if id.begins_with("region_"):
			return regional_sites.target(id).get("position", Vector3.INF)
		if id.begins_with("rest_"): return surface.anchor(id.trim_prefix("rest_"))
		if id.begins_with("side_"): return side_sites.target(id).get("position", Vector3.INF)
		var quest_anchor: Vector3 = quest_sites.anchor(id)
		return quest_anchor if quest_anchor.is_finite() else surface.anchor(id)
	if id.ends_with("_exit") and active_area not in ["pressure_gallery", "sea_gate"]: return interior.anchor("entry")
	if id == "fane_arch_closed": return interior.anchor("fane_threshold")
	if id == "iven_on_watch": return interior.anchor(Quest.HEADWORKS_CHARTER)
	return interior.anchor(id)


func global_map_point() -> Vector2:
	if active_area != "surface" or not is_instance_valid(player):
		return _landmarks.get(SURFACE_SITES.get(active_area, "wayfarers_rest"), {}).get("point", Vector2.ZERO)
	var point: Vector3 = surface.to_local(_doorstep if home else player.global_position)
	return Vector2(point.x, point.z)


func record_visit(point: Vector2, announce := false) -> void:
	session.exploration.reveal(point)
	var id: String = session.visit(point)
	if announce and not id.is_empty() and app.notice_seconds <= 0.0:
		app.toast("Fast travel unlocked  ·  " + _landmarks[id].title)


func enter_home(id: String) -> void:
	if home or not Home.ROOMS.has(id): return
	reset_patrols()
	_doorstep = player.position
	_return_yaw = player.rotation.y
	terrain.focus = null
	terrain.hide()
	surface.hide()
	surface.process_mode = Node.PROCESS_MODE_DISABLED
	home = Home.new()
	home.building_id = id
	home.motion = app.settings.get("bob", 1.0)
	home.minutes = session.minutes()
	# The floor is above the terrain, outside the outdoor camera range.
	# No scene reload or checkpoint change is needed to cross a threshold.
	home.position = Vector3(0, 2048, 0)
	add_child(home)
	_cross_threshold(home.position + Home.SPAWN, 0.0)
	home.show_room()
	homeward.refresh()


func exit_home() -> void:
	if not home: return
	player.camera.make_current()
	remove_child(home)
	home.queue_free()
	home = null
	terrain.focus = player
	terrain.show()
	surface.show()
	surface.process_mode = Node.PROCESS_MODE_INHERIT
	_cross_threshold(_doorstep, _return_yaw)
	refresh_sky(global_map_point())
	refresh_life(global_map_point())
	roads_scene.refresh()
	homeward.refresh()


func _cross_threshold(at: Vector3, facing: float) -> void:
	for bolt in projectiles: bolt.node.queue_free()
	projectiles.clear()
	session.data.position = [at.x, at.y, at.z]
	session.data.yaw = facing
	player.restore_pose()


func active_targets() -> Array[Dictionary]:
	if home:
		var readings: Array[Dictionary] = home.targets()
		var leave := "Go downstairs" if home.building_id == Doorways.LOFT else "Return outside"
		readings.append({"id": "home_exit", "prompt": leave, "position": home.to_global(Home.EXIT)})
		readings.append_array(homeward.targets())
		return readings
	var aim := Quest.objective(session.quest)
	var stage: String = session.quest.stage
	var result: Array[Dictionary] = []
	if active_area == "surface":
		if aim.get("space") == "surface":
			var prompt := Quest.prompt(stage)
			if stage == Quest.MIRECROSS_PILOT and sluice.wave > 0:
				prompt = "Secure the wheel" if sluice.wave == 3 else "Hold the pilot gate"
			result.append(_target(stage, prompt))
		if stage != Quest.WAYFARERS_REST: result.append(_target("fane_entry", "Enter the Sunken Fane"))
		if Quest.warned(session.quest): result.append(_target("sea_gate_entry", "Descend to the Tidewatch Sea Gate"))
		else: result.append(_target("sea_gate_locked", "Inspect the sea gate stair"))
		if Quest.passed(stage, Quest.STILLMERE_BRAKE):
			result.append(_target("pressure_gallery_entry", "Enter the Stillmere pressure gallery"))
		if Quest.reaches_headworks(session.quest): result.append(_target("headworks_entry", "Enter Highwater Headworks"))
		else: result.append(_target("headworks_locked", "Inspect the headworks door"))
		result.append_array(coast.targets(session.coast_story))
		surface.harbour.add_targets(result)
		result.append_array(valley_sites.targets())
		result.append_array(waysides.targets())
		result.append_array(routines.targets(stage))
		for resident: Dictionary in regional_sites.targets():
			var offer := SideQuests.target(session.side_quests, resident.id)
			if not offer.is_empty():
				resident = resident.duplicate()
				resident.prompt = offer.prompt
			result.append(resident)
		result.append_array(side_sites.targets())
		var map_point := global_map_point()
		result.append_array(doorways.targets(map_point))
		for id: String in Session.TOWNS:
			var town: Vector2 = _landmarks[id].point
			if town.distance_squared_to(map_point) < 20.0 * 20.0:
				result.append(_target("rest_" + id, "Rest at " + Session.TOWNS[id]))
		result.append_array(homeward.targets())
		result.append_array(roads_scene.targets())
		result.append_array(sluice.targets())
		return result
	if retry_checkpoint:
		return [{"id": stage, "prompt": "Retry checkpoint", "position": player.global_position}]
	if aim.get("space") == active_area and not Quest.automatic(stage):
		if stage != Quest.HEADWORKS_RETURN or interior.keeper_at_arch():
			result.append(_target(stage, Quest.prompt(stage)))
	result.append_array(_exit_targets())
	match active_area:
		"fane":
			if Quest.can_reenter_fane_hush(session.quest): result.append(_target("fane_threshold", "Cross into the Hush"))
			elif stage == Quest.TIDEWATCH or Quest.warned(session.quest):
				result.append(_target("fane_arch_closed", "Check the quiet arch"))
		"headworks":
			if Quest.can_reenter_headworks_hush(session.quest): result.append(_target(Quest.HEADWORKS_THRESHOLD, "Cross back into the Hush"))
			elif Quest.finished(session.quest):
				if session.quest.charter == "watch":
					result.append(_target("iven_on_watch", "Talk to Iven"))
					result.append(_target("headworks_watch_crossing", "Cross into the Highwater Hush"))
				else:
					result.append(_target("headworks_arch_retired", "Inspect the retired arch"))
	if depths: result.append_array(depths.targets())
	result.append_array(homeward.targets())
	return result


# Keep interaction, guidance and both maps on the same set of open ways out.
func _exit_targets() -> Array[Dictionary]:
	var exits: Array[Dictionary] = []
	if retry_checkpoint or active_area == "surface": return exits
	var stage: String = session.quest.stage
	if stage in [Quest.HUSH_RETURN, Quest.HEADWORKS_RETURN] and Quest.STAGES[stage].space == active_area:
		return exits
	var prompt := "Return to the surface"
	if active_area == "hush": prompt = "Retreat to the Sunken Fane"
	elif active_area == "headworks_hush": prompt = "Retreat to the headworks"
	exits.append(_target(active_area + "_exit", prompt))
	if interior.has_method("extra_exits"): exits.append_array(interior.extra_exits())
	return exits


func exit_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	for door in _exit_targets():
		points.append(Vector2(door.position.x, door.position.z))
	return points


func _target(id: String, prompt: String) -> Dictionary:
	return {"id": id, "prompt": prompt, "position": anchor(id)}


func focused() -> Dictionary:
	var closest := INTERACT_DISTANCE * INTERACT_DISTANCE
	var result := {}
	for target in active_targets():
		var point: Vector3 = target.position
		var distance := player.global_position.distance_squared_to(point)
		if distance <= closest and visible_between(player.action_origin(), point + Vector3.UP * 0.99):
			closest = distance
			result = target
	return result


func surface_site(objective: Dictionary) -> String:
	if objective.is_empty(): return ""
	return objective.get("site", objective.id if objective.space == "surface" else SURFACE_SITES[objective.space])


func _surface_target_id(objective: Dictionary) -> String:
	return objective.id if objective.space == "surface" else PORTAL_IDS[surface_site(objective)]


func surface_objective_point(objective: Dictionary) -> Vector2:
	if objective.is_empty(): return Vector2.INF
	var id := _surface_target_id(objective)
	if active_area == "surface":
		# The live anchor includes moving residents and the current origin shift.
		var local: Vector3 = surface.to_local(anchor(id))
		return Vector2(local.x, local.z)
	# Interiors have no surface scene. Use the surveyed site and entrance offsets.
	var point: Vector2 = _landmarks[surface_site(objective)].point
	if id == "fane_entry": return point + Surface.FANE_ARCH_OFFSET + PORTAL_APPROACH
	if QuestSites.STATIONS.has(id): return point + QuestSites.STATIONS[id][1]
	return point


func guide_target(objective: Dictionary) -> Dictionary:
	if objective.is_empty():
		if homeward and homeward.epilogue: return homeward.epilogue.guide()
		return {}
	if home: return {}
	var marker := objective.duplicate()
	if retry_checkpoint:
		marker.position = player.global_position
		marker.pin_anchor = Vector3.INF
		marker.action = "Retry checkpoint"
		marker.name = "Progress unsaved"
		marker.input = "interact"
		return marker
	if active_area == "surface":
		marker.id = _surface_target_id(objective)
		if objective.space != "surface":
			var site := surface_site(objective)
			marker.name = _landmarks[site].title
			marker.action = {
				"sunken_fane": "Enter the Sunken Fane",
				"sea_gate": "Descend to the Tidewatch Sea Gate",
				"headworks": "Travel to Highwater Headworks",
				"stillmere_outlook": "Enter the Stillmere pressure gallery",
			}[site]
		marker.position = anchor(marker.id)
		if QuestSites.STATIONS.has(marker.id):
			marker.pin_anchor = quest_sites.pin_anchor(marker.id)
		else:
			marker.pin_anchor = surface.pin_anchor(marker.id, player.camera)
		return marker
	if active_area != objective.space:
		marker.name = "Exit"
		marker.input = "interact"
		var nearest := INF
		for door in _exit_targets():
			var distance := player.global_position.distance_squared_to(door.position)
			if distance >= nearest: continue
			nearest = distance
			marker.id = door.id
			marker.action = door.prompt
		if active_area == "fane" and objective.space == "hush":
			marker.id = Quest.FANE_THRESHOLD
			marker.name = "Fane arch"
			marker.action = "Cross back into the Hush"
		elif active_area == "headworks" and objective.space == "headworks_hush":
			marker.id = Quest.HEADWORKS_THRESHOLD
			marker.name = "Highwater arch"
			marker.action = "Cross back into the Hush"
	# A moving quest enemy is the destination, even across a bend in the room.
	if is_instance_valid(dungeon_guard) and dungeon_guard.id == marker.id:
		marker.position = dungeon_guard.global_position
	elif is_instance_valid(hush_ward) and hush_ward.id == marker.id:
		marker.position = hush_ward.global_position
	else:
		marker.position = anchor(marker.id)
		if marker.id == Quest.HEADWORKS_RETURN and not interior.keeper_at_arch() and player.position.distance_to(marker.position) < 6:
			marker.action = "Wait for Iven at the arch"
			marker.input = ""
		# Interaction points are on walkable ground, often in front of the
		# person or prop. Keep those destinations unchanged for both maps.
		if interior.has_method("pin_anchor"):
			marker.pin_anchor = interior.pin_anchor(marker.id, marker.position)
	return marker


func surface_region(point: Vector2) -> String:
	if home: return Home.title(home.building_id)
	if point.distance_squared_to(Vector2(663, 189)) <= 6.0 ** 2: return "Tidewatch Light"
	if Surface.QUAY.has_point(point): return "Tidewatch Quay"
	if Rect2(650, 149, 52, 45).has_point(point): return "Tidewatch Harbour"
	if point.distance_squared_to(_landmarks.tidewatch.point) < 38.0 ** 2: return "Tidewatch"
	for id: String in Session.TOWNS:
		var town: Vector2 = _landmarks[id].point
		if point.distance_squared_to(town) < 38.0 * 38.0: return Session.TOWNS[id]
	for id: String in RegionalSites.Works.SITES:
		var site: Dictionary = _landmarks[id]
		if point.distance_squared_to(site.point) < 24.0 * 24.0: return site.title
	return geography.region_at(point.x, point.y)


func refresh_life(point: Vector2) -> void:
	if home: return
	surface.update_tidewatch(point, session.minutes(), app.settings.get("bob", 1.0))
	if surface.harbour.visible:
		surface.harbour.tint_horizon(daylight.sky.background_color, session.minutes(), Daylight.CONDITIONS[session.sky][1])
	doorways.update_nearby(point, session.minutes())
	wildlife.update_nearby(point, session.minutes(), session.sky)
	routines.update_nearby(point, session.minutes(), session.sky)


func refresh_sky(point: Vector2) -> void:
	session.sky = Almanac.weather(session.minutes(), point, geography.biome_at(point.x, point.y))
	if home:
		home.set_minutes(session.minutes())
		return
	var ground: float = player.position.y if is_instance_valid(player) else geography.height_at(point.x, point.y)
	daylight.follow(point, geography, app.settings.get("bob", 1.0), session.minutes(), session.sky, ground, is_indoors())


func _physics_process(delta: float) -> void:
	if not spawn_checked or not app.playing(): return
	session.data.tick += 1
	session.valley_ticks += 1
	if int(session.data.tick) - int(session.data.last_resource_spend) > 85:
		session.data.stamina = minf(100, session.data.stamina + 18.0 * delta)
		session.data.magicka = minf(100, session.data.magicka + 18.0 * delta)
	Combat.update_projectiles(self, delta)
	if not enemies.is_empty() or is_instance_valid(bolt_target_marker): Combat.update_bolt_marker(self)
	if active_area != "surface":
		var moving: bool = app.settings.get("bob", 1.0) > 0.0
		if moving != interior.motion: interior.set_motion(moving)
		return
	if int(session.data.tick) % 12 == 0:
		var point := global_map_point()
		refresh_sky(point)
		if home: return
		record_visit(point, true)
		regional_sites.update_nearby(point)
		quest_sites.update_nearby(point)
		side_sites.update_nearby(point)
		biome_dressing.update_nearby(point)
		junction_signs.update_nearby(point)
		waysides.update_nearby(point, session.keepsakes)
		refresh_life(point)
	if maxf(absf(player.position.x), absf(player.position.z)) < 1024.0: return
	var shift: Vector3 = terrain.rebase(player.position)
	surface.position -= shift
	if patrols: patrols.shift_origin(shift)
	if sluice: sluice.shift_origin(shift)
	for body in surface.find_children("*", "CollisionObject3D", true, false):
		body.force_update_transform()
	for bolt in projectiles:
		if is_instance_valid(bolt.node): bolt.node.position -= shift
	player.position -= shift
	player.last_ground -= shift
	player.camera.global_position -= shift
	player.reset_physics_interpolation()
	terrain.follow_position(player.position)


func _build_perimeter() -> void:
	# The invisible collision is behind the visible mountain rim and offshore.
	# Each wall covers the whole ground height and overlaps its neighbours.
	var bounds: Rect2 = geography.bounds()
	var centre := bounds.get_center()
	var barrier := StaticBody3D.new()
	barrier.name = "WorldPerimeter"
	barrier.collision_mask = 0
	surface.add_child(barrier)
	for side in [bounds.position.y, bounds.end.y]:
		_edge(barrier, Vector3(centre.x, 100, side), Vector3(bounds.size.x + 8.0, 1000, 3.0))
	for side in [bounds.position.x, bounds.end.x]:
		_edge(barrier, Vector3(side, 100, centre.y), Vector3(3.0, 1000, bounds.size.y + 8.0))


func _edge(barrier: StaticBody3D, centre: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = centre
	barrier.add_child(collider)


func coastal_hazard(point: Vector3) -> String:
	if home or active_area != "surface": return ""
	var original: Vector3 = surface.to_local(point)
	if sluice and sluice.flooded(Vector2(original.x, original.z)):
		return "The causeway is flooded. Board the punt at a red flag or skirt the pool."
	if not geography.bounds().has_point(Vector2(original.x, original.z)): return OUTSIDE_PROMPT
	var level: float = geography.water_level(original.x, original.z)
	if level > -19.0 and original.y < level - 0.06:
		return "The current pushes you back to dry ground. Look for a crossing."
	return ""


func is_campaign() -> bool:
	return true


func is_indoors() -> bool:
	return home != null or active_area != "surface" or surface.inside_inn(player.global_position if is_instance_valid(player) else Vector3.ZERO)


func reset_patrols() -> void:
	if patrols: patrols.clear_active()


func patrol_danger() -> bool:
	return patrols != null and not home and (patrols.danger() or (sluice and sluice.wave in [1, 2]))


func hostiles_near(point: Vector3, radius: float) -> bool:
	if patrols and patrols.in_shelter(point): return false
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.hp > 0 and point.distance_squared_to(enemy.global_position) < radius * radius:
			return true
	return false


func visible_between(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func melee(attacker: Node3D, heavy: bool, hit_ids: Dictionary) -> void:
	Combat.melee(self, attacker, heavy, hit_ids)


func shove(from: Vector3, direction: Vector3) -> void:
	Combat.shove(self, from, direction)


func fire_bolt(from: Vector3, direction: Vector3, charged: bool) -> void:
	Combat.fire_bolt(self, from, direction, charged)
