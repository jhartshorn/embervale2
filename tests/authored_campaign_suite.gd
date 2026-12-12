extends SceneTree

const Dungeons = preload("res://tests/authored_dungeon_routes.gd")
const App = preload("res://src/app/campaign_app.gd")
const Quest = preload("res://src/game/authored_quest.gd")
const Store = preload("res://src/save/authored_store.gd")
const Geography = preload("res://src/world/authored_geography.gd")
const LegacyStore = preload("res://src/save/campaign_store.gd")
const Atlas = preload("res://src/app/authored_atlas.gd")
const Roads = preload("res://src/world/authored_road_network.gd")
const Layout = preload("res://src/world/authored_regions_layout.gd")
const Session = preload("res://src/game/authored_session.gd")
const InteriorMap = preload("res://src/app/authored_interior_map.gd")
const CoastStory = preload("res://src/world/authored_coast_story.gd")
const Keepsakes = preload("res://src/game/authored_keepsakes.gd")
const SideQuests = preload("res://src/game/authored_side_quests.gd")

class ReplayStore extends Store:
	var fail_write := false

	func save_session(session: RefCounted, slot: String) -> bool:
		if fail_write:
			error = "Test checkpoint write failed."
			return false
		return super.save_session(session, slot)

var route := Dungeons.new()
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> bool:
	checks += 1
	if not condition: failures.append(description)
	return condition


func _frames(count: int) -> void:
	for frame in count: await physics_frame


func _drain_audio() -> void:
	# The fixed-step clock can outrun Dummy audio's real-time Ogg teardown.
	await process_frame
	OS.delay_msec(100)
	await process_frame


func _run() -> void:
	var geography := Geography.new()
	_check_geography(geography)
	_check_expanded_geography(geography)
	var directory := OS.get_cache_dir().path_join("embervale-authored-test-" + str(OS.get_process_id()))
	await _play("Fighter", geography, directory, true)
	await _play("Mage", geography, directory, false)
	await _check_old_opening_save(directory)
	await _check_optional_journey(directory)
	await _check_waysides(directory)
	_check_older_campaign_save(directory)
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("AUTHORED CAMPAIGN · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_geography(geography: RefCounted) -> void:
	var mapped := {}
	for landmark in geography.landmarks(): mapped[landmark.id] = landmark.point
	var road: PackedVector2Array = geography.roads()[0]
	var length := 0.0
	var ascent := 0.0
	var largest_grade := 0.0
	var wet_pairs := 0
	for index in range(1, road.size()):
		var from := road[index - 1]
		var to := road[index]
		var distance := from.distance_to(to)
		length += distance
		var first: float = geography.height_at(from.x, from.y)
		var second: float = geography.height_at(to.x, to.y)
		ascent = maxf(ascent, second)
		if first < geography.water_level(from.x, from.y) or second < geography.water_level(to.x, to.y):
			wet_pairs += 1
			continue
		largest_grade = maxf(largest_grade, absf(second - first) / distance)
	_check(road[0] == mapped.wayfarers_rest and road[-1] == mapped.tidewatch,
		"main road connects the inn to the coast")
	_check(length > road[0].distance_to(road[-1]) * 1.24 and ascent > 38.0,
		"main road gains height and winds farther than the direct route")
	_check(largest_grade < 0.55 and wet_pairs > 0 and wet_pairs < 12,
		"road grades stay walkable outside the bridge span")
	var ridge: Vector2 = mapped.ridge_pass
	_check(geography.height_at(ridge.x, ridge.y + 105.0) > geography.height_at(ridge.x, ridge.y) + 35.0,
		"mountain crest rises well above the authored pass")
	var bridge: Vector2 = mapped.river_bridge
	_check(geography.water_level(bridge.x, bridge.y) > geography.height_at(bridge.x, bridge.y) + 2.0,
		"Alder Bridge crosses a carved river channel")
	var tidewatch: Vector2 = mapped.tidewatch
	var shore: float = geography.shore_z(tidewatch.x)
	_check(tidewatch.y < shore and geography.height_at(tidewatch.x, shore + 15.0) < 0.0,
		"Tidewatch faces an actual coastline")
	_check_shore_trail(geography)


func _check_expanded_geography(geography: RefCounted) -> void:
	var paths: Array[PackedVector2Array] = geography.roads()
	var roads := Roads.new(paths)
	var mapped := {}
	for site: Dictionary in geography.landmarks():
		mapped[site.id] = site.point
		_check(is_finite(roads.distance_between(Vector2.ZERO, site.point)), site.title + " joins the same road network")
		if site.get("biome") in ["mire", "forest", "hills", "plains", "desert", "lake", "upland"]:
			var point: Vector2 = site.point
			_check(geography.biome_at(point.x, point.y) == site.biome, site.title + " has its intended biome")
	var dry_pairs := 0
	var wet_pairs := 0
	var worst_grade := 0.0
	for path in paths:
		for index in range(1, path.size()):
			var from := path[index - 1]
			var to := path[index]
			var first: float = geography.height_at(from.x, from.y)
			var second: float = geography.height_at(to.x, to.y)
			var under_water: bool = first < geography.water_level(from.x, from.y) or second < geography.water_level(to.x, to.y)
			if under_water:
				if not Rect2(114, 43, 52, 10).has_point(from.lerp(to, 0.5)): wet_pairs += 1
			else:
				dry_pairs += 1
				worst_grade = maxf(worst_grade, absf(first - second) / from.distance_to(to))
	_check(paths.size() >= 20 and dry_pairs > 2800 and wet_pairs == 0 and worst_grade < 0.75,
		"expanded roads have dry, graded treads (worst grade %.3f, wet segments %d)" % [worst_grade, wet_pairs])
	var lake: Vector2 = Layout.LAKE_CENTRE
	_check(geography.water_level(lake.x, lake.y) - geography.height_at(lake.x, lake.y) > 5.0,
		"Stillmere's open water forms a real barrier")
	_check(roads.distance_between(mapped.stillmere_outlook, mapped.reedharbor) > Vector2(mapped.stillmere_outlook).distance_to(mapped.reedharbor) * 1.22,
		"the road between opposite lake shores takes a substantial detour")
	var bounds: Rect2 = geography.bounds()
	var land := 0.0
	for z in range(int(bounds.position.y) + 32, int(bounds.end.y), 64):
		for x in range(int(bounds.position.x) + 32, int(bounds.end.x), 64):
			if geography.height_at(x, z) > geography.water_level(x, z) and bounds.grow(-Layout.PERIMETER_WIDTH).has_point(Vector2(x, z)):
				land += 64.0 * 64.0 / 1000000.0
	# Include the south shore up to the waterline in the detailed map estimate.
	_check(land >= 22.0 and land <= 28.0, "expanded dry-inland sample is approximately Morrowind scale (%.1f km²)" % land)
	for axis in [-1, 1]:
		var edge := bounds.position.x + 7.0 if axis < 0 else bounds.end.x - 7.0
		_check(geography.height_at(edge, -2500) > geography.height_at(edge - axis * 214.0, -2500) + 100.0,
			"the east/west map rim rises behind the playable regions")
	var north := bounds.position.y + 7.0
	_check(geography.height_at(-1000, north) > geography.height_at(-1000, north + 214.0) + 100.0,
		"the north map rim rises behind the playable regions")


func _check_shore_trail(geography: RefCounted) -> void:
	var minimum_clearance := INF
	var steepest_grade := 0.0
	for index in range(1, CoastStory.SHORE_TRAIL.size()):
		var from: Vector2 = CoastStory.SHORE_TRAIL[index - 1]
		var to: Vector2 = CoastStory.SHORE_TRAIL[index]
		var metre_steps := ceili(from.distance_to(to))
		var previous: float = geography.height_at(from.x, from.y)
		for step in range(1, metre_steps + 1):
			var point := from.lerp(to, float(step) / metre_steps)
			var height: float = geography.height_at(point.x, point.y)
			var water: float = geography.water_level(point.x, point.y)
			minimum_clearance = minf(minimum_clearance, height - water)
			steepest_grade = maxf(steepest_grade, absf(height - previous) * metre_steps / from.distance_to(to))
			previous = height
	_check(minimum_clearance > 0.1 and steepest_grade < 0.7,
		"Brine Head return trail stays walkable (minimum water clearance %.2f m, maximum grade %.2f)"
		% [minimum_clearance, steepest_grade])


func _play(calling: String, geography: RefCounted, directory: String, replay: bool) -> void:
	var app = App.new()
	root.add_child(app)
	app.store = LegacyStore.new(directory.path_join("legacy"))
	app.authored_store = ReplayStore.new(directory.path_join(calling.to_lower()))
	await process_frame
	if _press_button(app, "Story Mode") and _press_button(app, "New journey · " + calling):
		await _frames(18)
		if _check(is_instance_valid(app.authored), calling + " enters authored world from the title"):
			var journey = app.authored
			_check(journey.session.data.calling == calling and journey.world.player.is_on_floor(),
				calling + " starts on solid ground with the selected calling")
			_check(journey.session.area == "surface" and journey.session.quest.stage == Quest.WAYFARERS_REST,
				calling + " starts at the same authored opening")
			_check(app.store.slots().is_empty(), calling + " keeps legacy campaign saves separate")
			if replay: await _walk_bridge(journey, geography)
			await _play_quest(app, journey, calling, replay)
			if replay and is_instance_valid(app.authored):
				await _check_world_edges(app.authored)
				await _check_story_layout(app.authored)
	app.queue_free()
	await process_frame


func _check_story_layout(journey: Node) -> void:
	var size := root.content_scale_size
	var scale: float = journey.settings.text_scale
	var theme: Theme = journey.menu_theme
	root.content_scale_size = Vector2i(640, 360)
	journey.settings.text_scale = 1.4
	journey.menu_theme = journey.UI.menu_theme(1.4)
	await _frames(3)
	for stage: Dictionary in Quest.STAGES.values():
		if stage.speaker.is_empty() or stage.next == Quest.COMPLETE: continue
		journey._dialogue(stage.speaker, stage.message, true)
		await _frames(6)
		_check(not journey.reading_scroll.get_v_scroll_bar().visible,
			stage.name + " fits a single reading at 140%")
	journey._choose_charter()
	await _frames(6)
	var choices: ScrollContainer = journey.overlay.find_children("*", "ScrollContainer", true, false)[0]
	_check(not choices.get_v_scroll_bar().visible, "all three charter options fit at 140%")
	for ending: String in Quest.CHARTERS.values():
		journey._dialogue(Quest.ENDING_TITLE, ending, true)
		await _frames(6)
		_check(not journey.reading_scroll.get_v_scroll_bar().visible, "the homecoming fits at 140%")
	var saved_quest: Dictionary = journey.session.quest
	for id: String in Quest.STAGES.keys() + Quest.CHARTERS.keys():
		journey.session.quest = {"stage": id, "version": Quest.VERSION}
		if Quest.CHARTERS.has(id):
			journey.session.quest = {"stage": Quest.COMPLETE, "charter": id, "version": Quest.VERSION}
		journey._journal()
		await _frames(6)
		var journal: ScrollContainer = journey.overlay.find_children("*", "ScrollContainer", true, false)[0]
		_check(journal.scroll_vertical == 0, "Journal opens with the first line visible at 140% for " + id)
	journey.session.quest = saved_quest
	journey.dismiss_dialogue()
	root.content_scale_size = size
	journey.settings.text_scale = scale
	journey.menu_theme = theme


func _press_button(app: Node, label: String) -> bool:
	for button: Button in app.buttons:
		if button.text == label:
			button.pressed.emit()
			return _check(true, "handcrafted title offers " + label)
	return _check(false, "handcrafted title offers " + label)


func _play_quest(app: Node, journey: Node, calling: String, replay: bool) -> void:
	if not replay:
		journey._journal()
		if not _press_overlay(journey, "Skip main quest text"): return
		_check(journey.session.skip_quest_text and journey.playing(), "start a marker-only run from the Journal")
	if not await _use_anchor(journey, Quest.WAYFARERS_REST): return
	_check_state(journey, "surface", Quest.RELAY_TALLY, calling)
	_check_guide(journey, Quest.RELAY_TALLY)
	journey.minimap._next_update = 0
	journey.minimap.track(journey.world, journey.world.guide_target(Quest.objective(journey.session.quest)))
	var tally: Vector2 = journey.world.surface_objective_point(Quest.objective(journey.session.quest))
	var arrow: Dictionary = journey.minimap._objective_marker(journey.minimap.OUTDOOR_RADIUS)
	_check(not journey.guide._pin.is_finite() and arrow.arrow.is_equal_approx(journey.world.global_map_point().direction_to(tally)),
		"Leaving Mara, only the minimap points straight at the distant bridge tally")
	_check(not journey.session.data.lantern, "the lamp is absent while tracing Iven’s route")
	if not await _use_anchor(journey, Quest.RELAY_TALLY): return
	_check_state(journey, "surface", Quest.SUNKEN_FANE, calling)
	if replay:
		_check_saved(journey, "surface", "river_bridge", Quest.SUNKEN_FANE, calling)
		# The road replay starts back at the Rest to cover the full opening path.
		_place_player(journey.world.player, journey.world.anchor("wayfarers_rest") + Vector3(0, 0.2, 4), 0.0)
		await _frames(18)
	_check_guide(journey, "fane_entry")
	if replay:
		if not await _walk_opening_road(journey): return
		if not await _interact_focused(journey, "fane_entry"): return
	elif not await _use_anchor(journey, "fane_entry"):
		return
	_check_state(journey, "fane", Quest.SUNKEN_FANE, calling)
	if replay:
		_check_guide(journey, Quest.SUNKEN_FANE)
		await _check_local_map(journey, Quest.SUNKEN_FANE)
		await _walk_route(journey.world.player, [Vector2(0, 8.5), Vector2(-12, 8.5), Vector2(-12, -2),
			Vector2(-15.8, -5.8), Vector2(-15.8, -11.1), Vector2(-13, -18.4), Vector2(1, -18.4)],
			"Fane survey gallery")
	if not await _use_anchor(journey, Quest.SUNKEN_FANE): return
	_check_state(journey, "fane", Quest.FANE_FLOODMARK, calling)
	_check(journey.session.data.lantern, calling + " receives the survey lamp")
	if not await _clear_rooms(journey, "fane", [Quest.FANE_FLOODMARK, Quest.FANE_ARCHIVE_RECORD, Quest.FANE_ARCH_PRESSURE], calling): return
	_check_state(journey, "fane", Quest.FANE_THRESHOLD, calling)
	if replay:
		var original: Node3D = journey.world
		journey.store.fail_write = true
		var attempted := await _use_anchor(journey, Quest.FANE_THRESHOLD)
		journey.store.fail_write = false
		if not attempted: return
		_check(journey.world == original and journey.session.area == "fane"
			and journey.session.quest.stage == Quest.FANE_THRESHOLD, "failed crossing save keeps the Fane available for retry")
		_check_saved(journey, "fane", Quest.FANE_ARCH_PRESSURE, Quest.FANE_THRESHOLD, calling)
	if not await _use_anchor(journey, Quest.FANE_THRESHOLD): return
	_check_state(journey, "hush", Quest.HUSH_LAMP_FOCUS, calling)
	_check_guide(journey, Quest.HUSH_LAMP_FOCUS)
	if replay: await _check_local_map(journey, Quest.HUSH_LAMP_FOCUS)
	_check_saved(journey, "hush", "entry", Quest.HUSH_LAMP_FOCUS, calling)
	if replay:
		journey = await _resume(app, journey)
		if journey == null: return
		_check_state(journey, "hush", Quest.HUSH_LAMP_FOCUS, calling)
		if not await _use_anchor(journey, "hush_exit"): return
		_check_state(journey, "fane", Quest.HUSH_LAMP_FOCUS, calling)
		_check_guide(journey, Quest.FANE_THRESHOLD)
		if not await _use_anchor(journey, Quest.FANE_THRESHOLD): return
		_check_state(journey, "hush", Quest.HUSH_LAMP_FOCUS, calling)
	if not await _clear_rooms(journey, "hush", [Quest.HUSH_LAMP_FOCUS, Quest.HUSH_ECHO_TRIAL, Quest.HUSH_WATCH_BEACON], calling): return
	if not await _play_ward(journey, Quest.HUSH_SHADOW_GUARD): return
	_check_state(journey, "hush", Quest.HUSH_KEEPER, calling)
	if replay:
		_place_player(journey.world.player, journey.world.anchor("entry") + Vector3(0, 0.2, 0.8), 0.0)
		await _frames(12)
		await _walk_route(journey.world.player, [Vector2(0, 9.5), Vector2(-7.5, 9.5), Vector2(-15.5, 1.0),
			Vector2(-16.5, -6.0), Vector2(-11.4, -8.5), Vector2(-2, -19.5), Vector2(3, -23.0),
			Vector2(15, -22.5), Vector2(23, -20.0)], "Hush keeper’s path")
	if not await _use_anchor(journey, Quest.HUSH_KEEPER): return
	_check_state(journey, "hush", Quest.HUSH_RETURN, calling)
	_check_saved(journey, "hush", "hush_keeper", Quest.HUSH_RETURN, calling)
	if not await _use_anchor(journey, Quest.HUSH_RETURN): return
	_check_state(journey, "fane", Quest.TIDEWATCH, calling)
	_check_saved(journey, "fane", "entry", Quest.TIDEWATCH, calling)
	_check_guide(journey, "fane_exit")
	if not await _use_anchor(journey, "fane_exit"): return
	_check_state(journey, "surface", Quest.TIDEWATCH, calling)
	if not await _use_anchor(journey, Quest.TIDEWATCH): return
	_check_state(journey, "surface", Quest.SEA_GATE_PRIME, calling)
	_check_guide(journey, "sea_gate_entry")
	_check_saved(journey, "surface", "tidewatch", Quest.SEA_GATE_PRIME, calling)
	journey = await _resume(app, journey)
	if journey == null: return
	_check_state(journey, "surface", Quest.SEA_GATE_PRIME, calling)
	_check(journey.session.skip_quest_text == (not replay), "Continue remembers this journey’s quest text preference")
	if replay: await _check_valley_sites(journey)
	await _play_coast_story(app, journey, calling, replay)
	if is_instance_valid(app.authored):
		await _play_floodgate_acts(app, app.authored, calling, replay)


func _play_floodgate_acts(app: Node, journey: Node, calling: String, watch: bool) -> void:
	if not await _use_anchor(journey, "sea_gate_entry"): return
	_check_state(journey, "sea_gate", Quest.SEA_GATE_PRIME, calling)
	if watch: await _check_local_map(journey, Quest.SEA_GATE_PRIME)
	if not await _clear_rooms(journey, "sea_gate", [Quest.SEA_GATE_PRIME, Quest.SEA_GATE_SHUTTER, Quest.SEA_GATE_TEST, Quest.SEA_GATE_DISPATCH], calling): return
	_check_state(journey, "sea_gate", Quest.SEA_GATE_SPILLWAY, calling)
	if not await _use_anchor(journey, Quest.SEA_GATE_SPILLWAY): return
	_check_saved(journey, "sea_gate", "sea_gate_spillway", Quest.CAUSEWAY_STAFF, calling)
	if not await _leave_and_revisit(journey, "sea_gate", "sea_gate_stairs_exit"): return
	_check_state(journey, "surface", Quest.CAUSEWAY_STAFF, calling)
	for station in [Quest.CAUSEWAY_STAFF, Quest.CAUSEWAY_OUTFALL, Quest.MIRECROSS_PILOT,
		Quest.LARCHGLASS_JAM, Quest.LARCHGLASS_FEEDER, Quest.STILLMERE_BYPASS, Quest.STILLMERE_BRAKE]:
		_check_state(journey, "surface", station, calling)
		_check(Quest.objective(journey.session.quest).id == station and not Quest.reaches_headworks(journey.session.quest),
			"the current station is the only main objective before the next gate")
		_check_guide(journey, station)
		if not await _use_anchor(journey, station): return
	if not await _play_pressure_gallery(journey, calling): return
	if not await _use_anchor(journey, Quest.REEDHARBOR_SOUNDING): return
	_check_state(journey, "surface", Quest.HEADWORKS_THRESHOLD, calling)
	_check(not journey.world.quest_sites._fourth_lamp.is_visible_in_tree(),
		"the fourth lamp goes out at the sounding pier")
	_check_guide(journey, "headworks_entry")
	if watch:
		if not await _use_anchor(journey, "rest_windmere"): return
		_check_saved(journey, "surface", "windmere", Quest.HEADWORKS_THRESHOLD, calling)
		journey = await _resume(app, journey)
		if journey == null: return
		_check(journey.world.global_map_point().distance_to(Vector2(-1300, -2520)) < 6.0,
			"Windmere rest restores grounded travel on the same road network")
		_check_guide(journey, "headworks_entry")
	if not await _use_anchor(journey, "headworks_entry"): return
	_check_state(journey, "headworks", Quest.HEADWORKS_THRESHOLD, calling)
	if watch: await _check_local_map(journey, Quest.HEADWORKS_THRESHOLD)
	if not await _use_anchor(journey, Quest.HEADWORKS_THRESHOLD): return
	_check_state(journey, "headworks_hush", Quest.HEADWORKS_HUSH_REFLECTOR, calling)
	if watch:
		if not await _use_anchor(journey, "headworks_hush_exit"): return
		_check_state(journey, "headworks", Quest.HEADWORKS_HUSH_REFLECTOR, calling)
		if not await _use_anchor(journey, Quest.HEADWORKS_THRESHOLD): return
	_check_state(journey, "headworks_hush", Quest.HEADWORKS_HUSH_REFLECTOR, calling)
	if not await _clear_rooms(journey, "headworks_hush", [
		Quest.HEADWORKS_HUSH_REFLECTOR, Quest.HEADWORKS_HUSH_SIGNAL,
	], calling): return
	if not await _play_ward(journey, Quest.HEADWORKS_HUSH_WARD): return
	_check_state(journey, "headworks_hush", Quest.HEADWORKS_IVEN, calling)
	if not await _use_anchor(journey, Quest.HEADWORKS_IVEN): return
	if not await _clear_rooms(journey, "headworks_hush", [Quest.HEADWORKS_HUSH_EXTRACT], calling): return
	_check_saved(journey, "headworks_hush", "headworks_iven", Quest.HEADWORKS_RETURN, calling)
	journey.settings.bob = 1.0 if watch else 0.0
	if not await _use_anchor(journey, Quest.HEADWORKS_RETURN): return
	_check_state(journey, "headworks", Quest.HEADWORKS_RELIEF, calling)
	if not await _clear_rooms(journey, "headworks", [Quest.HEADWORKS_RELIEF, Quest.HEADWORKS_SLUICE_TEST], calling): return
	_check_state(journey, "headworks", Quest.HEADWORKS_SLUICE, calling)
	var gate: Node3D = journey.world.interior
	if watch:
		journey.store.fail_write = true
		if not await _use_anchor(journey, Quest.HEADWORKS_SLUICE): return
		journey.store.fail_write = false
		_check(gate._sluice.bars.visible and gate._sluice.water.visible and journey.ambience._rush == 0.0,
			"an unsaved turn of the wheel leaves the water and the sound intact")
	if not await _use_anchor(journey, Quest.HEADWORKS_SLUICE): return
	_check_state(journey, "headworks", Quest.HEADWORKS_CHARTER, calling)
	_check(gate._sluice.lights.visible == watch and journey.ambience._rush > 0.0,
		"the release plays once and respects reduced motion")
	if watch: await _frames(240)
	_check(not gate._sluice.bars.visible and not gate._sluice.water.visible and not gate._sluice.lights.visible
		and is_equal_approx(gate._basin.position.y, -2.8), "the chamber drains in both motion settings")

	var marker: Vector3 = journey.world.anchor(Quest.HEADWORKS_CHARTER)
	_place_player(journey.world.player, marker + Vector3(0, 0.2, 0.9), 0.0)
	await _frames(8)
	if not _check(journey.world.focused().get("id") == Quest.HEADWORKS_CHARTER, "charter is reachable"): return
	journey.interact()
	await _frames(2)
	if not _check(journey.modal == "charter", "Iven offers the two charter outcomes"): return
	if not _press_overlay(journey, "Decide later"): return
	_check(journey.playing() and journey.session.quest.stage == Quest.HEADWORKS_CHARTER,
		"leaving the choice open keeps Iven marked")
	journey.interact()
	if not _press_overlay(journey, "Keep the crossing under watch" if watch else "Retire the crossing"): return
	if watch:
		_check(journey.modal == "dialogue" and journey.page_title.text == Quest.ENDING_TITLE,
			"the epilogue marks the end of the main quest")
	else:
		_check(journey.playing() and journey.get("notification").text == Quest.ENDING_TITLE,
			"marker-only players get a completion notice without a reading screen")
	journey.dismiss_dialogue()
	await _frames(18)
	_check_state(journey, "headworks", Quest.COMPLETE, calling)
	_check(gate._watch_lamps.visible == watch and gate._arch_crossbar.visible != watch and gate._keeper.visible == watch,
		"the charter either hangs two lamps or bars the gate")
	var first_step := "headworks_watch_crossing" if watch else "tale_coda_walk"
	_check_guide(journey, first_step)
	journey._atlas()
	var start: Vector3 = journey.world.anchor(first_step)
	if watch:
		_check(gate.guidance_path(first_step, journey.world.player.position).is_finite(), "the watch uses the same arch route as the rescue")
	_check(journey.map_view.objective == Vector2(start.x, start.z), "the floor plan shows the first step after the charter")
	journey.dismiss_dialogue()
	_check(Quest.objective(journey.session.quest).is_empty() and journey.session.quest.charter == ("watch" if watch else "seal"),
		"%s completes the campaign with the chosen charter" % calling)
	if watch:
		if not await _use_anchor(journey, "iven_on_watch", "Iven"): return
		if not await _use_anchor(journey, "headworks_watch_crossing"): return
		_check_state(journey, "headworks_hush", Quest.COMPLETE, calling)
		_check(is_equal_approx(journey.world.interior._basin.position.y, -2.8), "the Hush stays drained on return")
		if not await _use_anchor(journey, "headworks_hush_exit"): return
	else:
		if not await _use_anchor(journey, "headworks_arch_retired"): return
		_check_state(journey, "headworks", Quest.COMPLETE, calling)
	if not await _use_anchor(journey, "headworks_exit"): return
	journey = await _resume(app, journey)
	if journey != null:
		_check_state(journey, "surface", Quest.COMPLETE, calling)
		_check(not journey.guide.visible and not journey.minimap._target.is_finite(), "the exit marker clears outside")
		_check(journey.world.global_map_point().distance_to(Vector2(460, -3260)) < 6.0,
			"Highwater checkpoint resumes near the gate after initializing the floating origin")
		journey._journal()
		_check(journey.page_title.text == Quest.ENDING_TITLE, "the completed journal survives Continue")
		if not _press_overlay(journey, "Read the ending"): return
		_check(journey.modal == "dialogue" and journey.session.quest.charter == ("watch" if watch else "seal"),
			"the ending can be read without repeating the decision")
		journey.advance.pressed.emit()
		_check(journey.modal == "journal" and journey.session.skip_quest_text == (not watch),
			"reading the ending returns to the Journal with the same reading preference")
		journey.dismiss_dialogue()
		journey.session.enter_area("surface", "wayfarers_rest")
		journey._mount_world()
		await _frames(18)
		_check(journey.world.anchor("local_iven").is_finite() != watch, "only the retired keeper returns to Wayfarer’s Rest")
		if not watch and not await _use_anchor(journey, "local_iven", "Iven"): return
		var mara: Vector3 = journey.world.anchor("local_wayfarers_rest")
		_place_player(journey.world.player, mara + Vector3(0, 0.2, 1), 0.0)
		await _frames(4)
		journey.interact()
		var line := Quest.homecoming("local_wayfarers_rest", journey.session.quest.charter)
		_check(journey.modal == "dialogue" and not line.is_empty()
			and journey.overlay.find_children("*", "Label", true, false).any(func(label): return label.text == line),
			"returning to Mara recalls the homecoming for the saved charter")
		journey.dismiss_dialogue()


func _play_pressure_gallery(journey: Node, calling: String) -> bool:
	if not await _use_anchor(journey, "pressure_gallery_entry"): return false
	_check_state(journey, "pressure_gallery", Quest.PRESSURE_GALLERY_INTAKE, calling)
	if not await _clear_rooms(journey, "pressure_gallery", [
		Quest.PRESSURE_GALLERY_INTAKE, Quest.PRESSURE_GALLERY_BRIDGE,
		Quest.PRESSURE_GALLERY_BALANCE, Quest.PRESSURE_GALLERY_DELIVERY,
	], calling): return false
	_check_saved(journey, "pressure_gallery", "delivery_checkpoint", Quest.REEDHARBOR_SOUNDING, calling)
	return await _leave_and_revisit(journey, "pressure_gallery", "gallery_stairs_exit")


func _leave_and_revisit(journey: Node, area: String, stairs_id: String) -> bool:
	var ladder_id := area + "_exit"
	var objective := Quest.objective(journey.session.quest)
	_check(journey.world.guide_target(objective).id == ladder_id, area + " points to the newly opened ladder")
	if not await _use_anchor(journey, ladder_id): return false
	if not await _use_anchor(journey, area + "_entry"): return false
	_check_guide(journey, stairs_id)
	var stairs: Vector3 = journey.world.anchor(stairs_id)
	var ladder: Vector3 = journey.world.anchor(ladder_id)
	journey._atlas()
	await _frames(2)
	var doors: PackedVector2Array = journey.map_view.exits
	_check(doors.size() == 2 and doors.has(Vector2(stairs.x, stairs.z)) and doors.has(Vector2(ladder.x, ladder.z))
		and journey.map_view.objective == Vector2(stairs.x, stairs.z),
		area + " marks both open exits and highlights the nearest on return")
	journey.dismiss_dialogue()
	return await _interact_focused(journey, stairs_id)


func _clear_rooms(journey: Node, area: String, sequence: Array[String], calling: String) -> bool:
	for stage: String in sequence:
		_check_state(journey, area, stage, calling)
		var original: Node3D = journey.world
		var automatic := Quest.automatic(stage)
		var fail_once := stage == Quest.FANE_ARCHIVE_RECORD and calling == "Fighter"
		if fail_once: journey.store.fail_write = true
		if automatic:
			_check(not original.active_targets().any(func(t): return t.id == stage),
				stage + " has no control or confirmation target")
		# Approach the lit arch directly and take the opposite descent
		# on the second run. Neither route goes via a puzzle station.
		if stage == Quest.FANE_FLOODMARK and calling == "Mage":
			await _walk_route(original.player, [Vector2(7, -19), Vector2(12, -19)], "east doorway")
			_check(is_instance_valid(original.dungeon_guard), "east doorway wakes the archive guard")
		if stage == Quest.SEA_GATE_TEST and calling == "Mage":
			await _walk_route(original.player, [Vector2(23, -6), Vector2(-8, -6), Vector2(-8, -30),
				Vector2(4, -30), Vector2(-8, -30), Vector2(-8, -6), Vector2(-8, -30),
				Vector2(8, -30)], "western spillway route in both directions")
			_check(is_instance_valid(original.dungeon_guard), "west walk reaches the spillway guard")
		if stage == Quest.HEADWORKS_RELIEF and calling == "Mage":
			await _walk_route(original.player, [Vector2(21, -21), Vector2(21, -36)], "far ramp")
			_check(is_instance_valid(original.dungeon_guard), "far ramp wakes the sluice guard")
		for frame in 2100:
			if journey.session.quest.stage != stage or journey.world != original: break
			if original.retry_checkpoint: break
			var marker: Dictionary = original.guide_target(Quest.objective(journey.session.quest))
			if is_instance_valid(original.dungeon_guard):
				Dungeons.approach_guard(original, route.waypoint(original, marker))
			elif not automatic and original.focused().get("id") == stage:
				journey.interact()
			else:
				Dungeons.walk(original.player, route.waypoint(original, marker))
			await physics_frame
		Dungeons.stop()
		if fail_once:
			journey.store.fail_write = false
			if not _check(original.retry_checkpoint and original.focused().get("id") == stage
					and journey.session.quest.stage == stage and original.dungeon_guard.hp == 0,
					"failed room save keeps the guard defeated and offers a retry"): return false
			journey.interact()
		if not _check(journey.world == original and journey.session.quest.stage == Quest.STAGES[stage].next,
				calling + " clears " + stage):
			print("ROOM BLOCKED ", stage, " at ", journey.world.player.position, " goal ",
				journey.world.guide_target(Quest.objective(journey.session.quest)), " guard ",
				journey.world.dungeon_guard.position if is_instance_valid(journey.world.dungeon_guard) else null)
			return false
		_check_saved(journey, area, Quest.STAGES[stage].get("checkpoint", stage), Quest.STAGES[stage].next, calling)
		await _frames(3)
	return true


func _play_ward(journey: Node, stage: String) -> bool:
	var original: Node3D = journey.world
	if not _check(is_instance_valid(original.hush_ward) and original.ward_blocks(stage),
			"the live ward shields the primary goal"): return false
	var marker: Dictionary = original.guide_target(Quest.objective(journey.session.quest))
	_check(marker.position.is_equal_approx(original.hush_ward.global_position), "quest marker tracks the ward")
	if stage == Quest.HEADWORKS_HUSH_WARD:
		# Exercise defeat from a fixture. The actual fight starts from the
		# same nearby checkpoint a player gets after a failed attempt.
		journey.session.data.hp = 1
		original.player.receive_damage(3, original.hush_ward.global_position)
		await _frames(18)
		if not _check(journey.world != original and journey.session.data.hp == Session.MAX_HP
				and journey.session.checkpoint == Quest.HEADWORKS_HUSH_SIGNAL
				and journey.session.quest.stage == stage,
				"defeat restores the watch deck and resets the encounter"): return false
		original = journey.world
	var ward: Node3D = original.hush_ward
	var warnings: Array[String] = []
	var previous_phase := ""
	var missed_opening := false
	for frame in range(7200):
		if not is_instance_valid(ward) or journey.world != original: break
		if ward.hp == 0: break
		if ward.phase != previous_phase and ward.phase == "windup":
			warnings.append(ward.attack)
			if ward.upper and ward.tier > 0:
				_check(ward.phase_length >= 1.2 and ward.status().begins_with("2/2" if ward.echo else "1/2"),
					"both halves of the surge show a full, numbered warning")
		if ward.phase != previous_phase and ward.phase == "open":
			if ward.upper and ward.tier > 0:
				_check(warnings.size() == 2 and ward.echo, "the Warden only opens after the second warning")
				if ward.attack_index == 2:
					_check("marks" in warnings, "each new pair pattern introduces the targeted marks")
				elif ward.tier == 2:
					missed_opening = true
			else:
				_check(warnings.size() == 1 and not ward.echo, "the introductory attacks stay single")
			warnings.clear()
		previous_phase = ward.phase
		# Let one opening pass. The Warden must offer another fully warned pair.
		if ward.tier == 2 and ward.vulnerable() and journey.session.data.calling == "Mage" and not missed_opening:
			Dungeons.stop()
			await physics_frame
			continue
		var goal: Dictionary = original.guide_target(Quest.objective(journey.session.quest))
		Dungeons.fight(original, route.waypoint(original, goal))
		await physics_frame
	Dungeons.stop()
	await _frames(3)
	if stage == Quest.HEADWORKS_HUSH_WARD and journey.session.data.calling == "Mage":
		_check(missed_opening, "the Mage can miss a late opening and try again")
	return _check(journey.world == original and journey.session.quest.stage == Quest.STAGES[stage].next,
		"normal movement and attacks clear " + stage + " without a seal prompt")


func _check_world_edges(journey: Node) -> void:
	var world: Node3D = journey.world
	if not _check(journey.session.area == "surface", "perimeter check uses the live surface"): return
	var bounds: Rect2 = journey.geography.bounds()
	var middle := bounds.get_center()
	var edges := [
		[Vector2(bounds.position.x, middle.y), Vector2.LEFT],
		[Vector2(bounds.end.x, middle.y), Vector2.RIGHT],
		[Vector2(middle.x, bounds.position.y), Vector2.UP],
		[Vector2(middle.x, bounds.end.y), Vector2.DOWN],
	]
	for edge: Array in edges:
		var point: Vector2 = edge[0]
		var direction: Vector2 = edge[1]
		var from := point - direction * 5.0
		var to := point + direction * 5.0
		var query := PhysicsRayQueryParameters3D.create(world.surface.to_global(Vector3(from.x, 550.0, from.y)),
			world.surface.to_global(Vector3(to.x, 550.0, to.y)), 1)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
		_check(not hit.is_empty() and hit.collider.name == "WorldPerimeter",
			"perimeter collision blocks escape after the origin moves: " + str(direction))
		var outside: Vector3 = world.surface.to_global(Vector3(to.x, 550.0, to.y))
		_check(not world.coastal_hazard(outside).is_empty(), "edge recovery also rejects an out-of-bounds pose")
	var coast_z: float = journey.geography.shore_z(1800.0)
	var sea: Vector3 = world.surface.to_global(Vector3(1800.0, -1.0, coast_z + 20.0))
	_check(not world.coastal_hazard(sea).is_empty(), "deep water prevents walking out to the south boundary")


func _check_old_opening_save(directory: String) -> void:
	var app = App.new()
	root.add_child(app)
	var store := Store.new(directory.path_join("opening-v1"))
	app.authored_store = store
	var old := Session.new("Mage")
	old.quest = {"version": 1, "stage": "complete"}
	old.enter_area("surface", "brine_head")
	old.coast_story = "lit"
	var slot := store.new_slot()
	if _check(store.save_session(old, slot), "opening-only save fixture still validates"):
		_press_button(app, "Story Mode")
		_press_button(app, "Continue")
		await _frames(18)
		_check(is_instance_valid(app.authored) and app.authored.slot == slot and app.authored.session.data.calling == "Mage"
			and app.authored.session.quest.stage == Quest.SEA_GATE_SHUTTER
			and app.authored.session.coast_story == "lit" and app.authored.session.checkpoint == "brine_head",
			"an opening-era journey keeps its slot, calling, checkpoint and side story, and gains the sea gate objective")
	app.queue_free()
	await process_frame


func _check_older_campaign_save(directory: String) -> void:
	var store := Store.new(directory.path_join("campaign-v2"))
	var old := Session.new("Mage")
	var slot := store.new_slot()
	old.quest = {"version": 2, "stage": Quest.COMPLETE, "charter": "seal"}
	old.enter_area("headworks", Quest.HEADWORKS_CHARTER)
	var payload := old.snapshot()
	payload.revision = "1"
	payload.erase("side_quests")
	_check(store.validate(payload).is_empty(), "finished version-two record without side quest data still validates")
	var loaded: RefCounted = store.restore_snapshot(payload)
	_check(loaded.quest.charter == "seal" and loaded.quest.version == Quest.VERSION
		and Quest.finished(loaded.quest) and loaded.side_quests.is_empty(),
		"migration preserves the retired crossing and starts regional stories unaccepted")
	old.quest = {"version": 2, "stage": Quest.HEADWORKS_IVEN}
	old.enter_area("headworks_hush", "entry")
	if _check(store.save_session(old, slot), "in-progress version-two Hush checkpoint saves"):
		loaded = store.load_session(slot)
		_check(loaded != null and loaded.area == "headworks_hush" and loaded.quest.stage == Quest.HEADWORKS_IVEN,
			"older Hush checkpoint retains its objective without replaying prior stations")

	old.quest = {"version": 3, "stage": Quest.HEADWORKS_IVEN}
	old.enter_area("headworks_hush", "entry")
	if _check(store.save_session(old, slot), "version-three checkpoint writes a verified copy"):
		loaded = store.load_session(slot)
		_check(loaded != null and loaded.quest.version == Quest.VERSION and loaded.quest.stage == Quest.HEADWORKS_IVEN
			and Quest.passed(loaded.quest.stage, Quest.HEADWORKS_HUSH_WARD),
			"existing refuge saves retain their objective without forcing the earlier new encounter")


func _check_waysides(directory: String) -> void:
	var app := App.new()
	root.add_child(app)
	app.settings.bob = 0.0
	var store := ReplayStore.new(directory.path_join("waysides"))
	app.authored_store = store
	_press_button(app, "Story Mode")
	_press_button(app, "New journey · Fighter")
	await _frames(18)
	var journey: Node = app.authored
	var w: Node = journey.world
	# An instance uniform per MultiMesh can exhaust the Compatibility
	# renderer's buffer while the old and new surfaces overlap for a frame.
	var materials := {}
	for visual in w.biome_dressing.find_children("*", "MultiMeshInstance3D", true, false):
		materials[visual.material_override] = true
	_check(materials.size() == 2 and not materials.has(null), "foliage shares one pair of materials across the window")
	for paint in materials:
		_check(paint is ShaderMaterial and paint.get_shader_parameter("breeze") == 0.0,
			"each vegetation material respects disabled motion")
	_check(not w.daylight._flock.visible and w.terrain.water_material.get_shader_parameter("motion") == 0.0,
		"motion off stops flights and waves")
	for point in [Vector2(13, 13), Vector2(12, -30)]:
		var foot: Vector3 = w.waysides._ground(point) + Vector3.UP
		var ray := PhysicsRayQueryParameters3D.create(foot + Vector3.BACK, foot + Vector3.FORWARD)
		_check(not w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),
			"planted tree at %s has a solid trunk" % point)
	journey._journal()
	_press_overlay(journey, "Hide outdoor guide")
	await _frames(3)
	_check(not journey.guide.visible and journey.session.quest.stage == Quest.WAYFARERS_REST,
		"wandering hides the outdoor quest card without changing the objective")
	var snapshot: Dictionary = journey.session.snapshot()
	snapshot.revision = "1"
	snapshot.erase("keepsakes")
	_check(store.validate(snapshot).is_empty() and store.restore_snapshot(snapshot).keepsakes.is_empty(),
		"journeys from before wayside notes have an empty notebook")
	for invalid in [null, ["pinwheel"], {"unknown": true}, {"pinwheel": 1}, {"wheel": false}]:
		snapshot.keepsakes = invalid
		_check(not store.validate(snapshot).is_empty(), "reject malformed wayside record %s" % str(invalid))
	for id: String in Keepsakes.SITES:
		var site: Dictionary = Keepsakes.SITES[id]
		var post: Vector2 = site.verge
		var foot: Vector3 = w.surface.to_global(w.waysides._ground(post))
		_place_player(w.player, foot + Vector3.UP * 0.2, 0)
		w.terrain.update_chunks(w.player.position)
		await _frames(24)
		var shift: Vector2 = Vector2(w.terrain.origin_chunk_x, w.terrain.origin_chunk_z) * w.terrain.CHUNK_SIZE
		_check(w.terrain.ground_material.get_shader_parameter("map_origin") == shift
			and w.terrain.water_material.get_shader_parameter("map_origin") == shift,
			id + " keeps the ground and water texture coordinates stable across rebases")
		_check(w.waysides.get_child_count() <= 2 and w.biome_dressing._tiles.size() <= 25,
			id + " streams a bounded set of waysides and vegetation")
		if id == "loft":
			w.biome_dressing.update_nearby(post, true)
			await _frames(2)
			_check(_solid_forest(w.biome_dressing), "forest trunks have solid feet after rebasing")
		var approach: Vector2 = site.point.move_toward(post, 2.1)
		_check(await _walk_to(w.player, approach - shift) and w.player.is_on_floor(),
			id + " can be approached on foot from its roadside ribbon")
		if not _check(w.focused().get("id") == "wayside_" + id, id + " reveals one local action"): continue
		if id == "pinwheel":
			store.fail_write = true
			journey.interact()
			store.fail_write = false
			_check(journey.session.keepsakes.is_empty() and not w.waysides._active[id].done
				and w.focused().prompt == site.prompt, "a failed wayside save allows another try")
		journey.interact()
		await _frames(3)
		_check(journey.session.keepsakes.has(id) and w.waysides._active[id].done
			and w.focused().prompt == "Read the wayside note", id + " changes visibly and can be read again")
		_check(journey.session.quest.stage == Quest.WAYFARERS_REST and journey.session.checkpoint == "wayfarers_rest"
			and journey.session.side_quests.is_empty(), id + " leaves the main guide and checkpoint alone")
	journey._journal()
	_press_overlay(journey, "Show outdoor guide")
	await _frames(3)
	_check(journey.guide.visible and journey.guide.marker_id == Quest.WAYFARERS_REST, "the outdoor guide can be restored")
	journey = await _resume(app, journey)
	if journey != null:
		_check(journey.session.keepsakes.size() == Keepsakes.SITES.size()
			and journey.world.waysides._active.pinwheel.done, "all notes and the restored mill survive Continue")
		journey._journal()
		if _press_overlay(journey, "Wayside notes") and _press_overlay(journey, Keepsakes.SITES.harp.title):
			_check(_press_overlay(journey, "Back to wayside notes"), "journal returns to discovered notes")
			await _frames(6)
			var button := root.gui_get_focus_owner() as Button
			if _check(button != null and button.text == Keepsakes.SITES.harp.title, "last note regains focus"):
				var scroll := button.get_parent().get_parent() as ScrollContainer
				_check(scroll.get_global_rect().grow(1.0).encloses(button.get_global_rect()), "selected note stays onscreen")
		journey.dismiss_dialogue()
	app.queue_free()
	await process_frame


func _solid_forest(dressing: Node3D) -> bool:
	var space := dressing.get_world_3d().direct_space_state
	for tile in dressing.get_children():
		var trunks := tile.get_node_or_null("Trunks") as StaticBody3D
		if trunks == null or trunks.get_shape_owners().is_empty(): continue
		var owner: int = trunks.get_shape_owners()[0]
		var centre := trunks.to_global(trunks.shape_owner_get_transform(owner).origin)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(centre + Vector3.RIGHT, centre))
		return not hit.is_empty() and hit.collider == trunks
	return false


func _check_optional_journey(directory: String) -> void:
	var app := App.new()
	root.add_child(app)
	var store := ReplayStore.new(directory.path_join("side-stories"))
	app.authored_store = store
	var side_session := Session.new()
	var slot := store.new_slot()
	side_session.enter_area("surface", "briarstead")
	if not _check(store.save_session(side_session, slot), "optional story fixture starts at Briarstead"): return
	_press_button(app, "Story Mode")
	_press_button(app, "Continue")
	await _frames(18)
	var journey: Node = app.authored
	if not _check(is_instance_valid(journey), "optional story opens from the title"): return
	if not await _use_anchor(journey, "region_briarstead", "Sella Ashhand"): return
	_check(SideQuests.step(journey.session.side_quests, "living_boundary") == 1
		and journey.session.quest.stage == Quest.WAYFARERS_REST,
		"accepting a regional story leaves the main objective unchanged")
	journey._journal()
	await _frames(2)
	if (_press_overlay(journey, "Regional stories") and _press_overlay(journey, "A Living Boundary")
			and _press_overlay(journey, "Show on atlas")):
		_check(journey.map_view is Atlas and journey.map_view.side_id == "larchglass_grove"
			and journey.map_view.objective_id == "wayfarers_rest",
			"the selected optional site is marked apart from the main atlas objective")
	journey.dismiss_dialogue()
	var world: Node3D = journey.world
	world.side_sites.update_nearby(Vector2(-2110, -1200), true)
	store.fail_write = true
	await _use_anchor(journey, "side_larch_scar")
	store.fail_write = false
	_check(SideQuests.step(journey.session.side_quests, "living_boundary") == 1,
		"a failed regional checkpoint leaves the clue available for retry")
	for target in ["side_larch_scar", "side_larch_witness", "side_larch_quiet"]:
		if not await _use_anchor(journey, target): return
	journey = await _resume(app, journey)
	if journey != null:
		_check(SideQuests.result(journey.session.side_quests, "living_boundary") == "quiet"
			and journey.session.quest.stage == Quest.WAYFARERS_REST and journey.session.checkpoint == "larchglass_grove",
			"the quieter boundary outcome and its landmark ground checkpoint survive Continue")
	app.queue_free()
	await process_frame


func _resume(app: Node, previous: Node) -> Node:
	var slot: String = previous.slot
	previous.return_to_title.emit()
	await process_frame
	if not _press_button(app, "Story Mode") or not _press_button(app, "Continue"):
		return null
	await _frames(18)
	if not _check(is_instance_valid(app.authored) and app.authored.slot == slot,
		"title continues the same handcrafted slot"): return null
	return app.authored


func _check_state(journey: Node, area: String, stage: String, calling: String) -> void:
	_check(journey.world.find_children("*", "Label3D", true, false).is_empty(),
		"%s uses physical landmarks and HUD prompts in %s" % [stage, area])
	_check(journey.session.area == area and journey.session.quest.stage == stage and journey.world.player.is_on_floor(),
		"%s reaches %s in %s grounded" % [calling, stage, area])


func _check_guide(journey: Node, target: String) -> void:
	var world: Node3D = journey.world
	var objective := Quest.objective(journey.session.quest)
	var marker: Dictionary = world.guide_target(objective)
	var guide: Vector3 = marker.get("position", Vector3.INF)
	var anchor: Vector3 = world.anchor(target)
	if is_instance_valid(world.dungeon_guard): anchor = world.dungeon_guard.global_position
	_check(marker.get("id") == target and guide.is_finite() and guide.is_equal_approx(anchor)
			and not marker.has("via") and not marker.has("distance_label"),
		"quest marker points directly at " + target)
	if world.active_area == "surface":
		var location: Vector3 = world.surface.to_local(anchor)
		_check(world.surface_objective_point(objective).is_equal_approx(Vector2(location.x, location.z)),
			"World marks the same interaction point in survey coordinates for " + target)


func _check_local_map(journey: Node, objective_id: String) -> void:
	var world: Node3D = journey.world
	var area: String = journey.session.area
	var floors: Dictionary = world.interior.map_floors()
	var point: Vector3 = world.player.position
	var entry: Vector3 = world.anchor("entry")
	var target: Vector3 = world.anchor(objective_id)
	if is_instance_valid(world.dungeon_guard): target = world.dungeon_guard.global_position
	journey._atlas()
	await _frames(2)
	_check(journey.modal == "atlas" and paused and journey.map_view is InteriorMap,
		"%s opens its own local map from the normal atlas action" % area)
	if journey.map_view is InteriorMap:
		_check(journey.map_view.floors == floors and journey.map_view.player_point.is_equal_approx(Vector2(point.x, point.z)),
			"%s map shows the authored floor sections and current player" % area)
		_check(journey.map_view.exits == PackedVector2Array([Vector2(entry.x, entry.z)]) and journey.map_view.objective == Vector2(target.x, target.z),
			"%s map marks the exit and final objective rather than the next corner" % area)
		if _press_overlay(journey, "World"):
			await _frames(2)
			_check(journey.map_view is Atlas and journey.map_view.overview, "interior atlas opens World")
			if _press_overlay(journey, "Local map"):
				await _frames(2)
				_check(journey.map_view is InteriorMap and journey.map_view.floors == floors,
					"World returns to the same interior layout")
	journey.dismiss_dialogue()


func _press_overlay(journey: Node, label: String) -> bool:
	for button: Button in journey.overlay.find_children("*", "Button", true, false):
		if button.text == label:
			button.pressed.emit()
			return _check(true, "atlas offers " + label)
	return _check(false, "atlas offers " + label)


func _check_valley_sites(journey: Node) -> void:
	var checkpoint: Dictionary = journey.session.snapshot()
	checkpoint.erase("saved_at_ms")
	checkpoint.erase("exploration")
	checkpoint.erase("visited")
	var started := int(journey.session.data.tick)
	var clock := int(checkpoint.valley_ticks)
	var copies: Array[Dictionary] = journey.store.candidates(journey.slot)
	var readings := {
		"alder_hollow": "Alder Hollow shelter ledger",
		"cinder_overlook": "Iven’s field note",
	}
	for id: String in readings:
		if not await _use_anchor(journey, id, readings[id]): return
		var current: Dictionary = journey.session.snapshot()
		current.erase("saved_at_ms")
		current.erase("exploration")
		_check(current.visited.has(id), "visiting %s unlocks a return trip" % id)
		current.erase("visited")
		checkpoint.valley_ticks = str(clock + int(journey.session.data.tick) - started)
		_check(current == checkpoint and not copies.is_empty() and journey.store.candidates(journey.slot) == copies,
			"reading at %s keeps the checkpoint and quest intact" % id)


func _play_coast_story(app: Node, journey: Node, calling: String, crew_first: bool) -> void:
	var start := "unstarted"
	_check_coast(journey, start, "tidewatch", calling)
	if crew_first:
		if not await _use_anchor(journey, "brine_crew"): return
		start = "briefed"
		_check_coast(journey, start, "tidewatch", calling)

	if not await _use_anchor(journey, "brine_signal"): return
	_check_coast(journey, start, "tidewatch", calling)
	if not await _use_anchor(journey, "brine_log"): return
	_check_coast(journey, "inspected", "brine_head", calling)
	if crew_first:
		journey.store.fail_write = true
		var attempted := await _use_anchor(journey, "brine_signal")
		journey.store.fail_write = false
		if not attempted: return
		_check_coast(journey, "inspected", "brine_head", calling)
	else:
		if not await _use_anchor(journey, "brine_crew"): return
		_check_coast(journey, "inspected", "brine_head", calling)

	if not await _use_anchor(journey, "brine_signal"): return
	_check_coast(journey, "lit", "brine_head", calling)
	journey = await _resume(app, journey)
	if journey == null: return
	_check_coast(journey, "lit", "brine_head", calling)
	journey._atlas()
	await _frames(2)
	_check(journey.map_view is Atlas and journey.map_view.shore_trail == PackedVector2Array(journey.world.coast.SHORE_TRAIL),
		calling + " sees the unlocked Brine Head trail on the valley atlas")
	journey.dismiss_dialogue()
	if not await _use_anchor(journey, "brine_crew"): return
	_check_coast(journey, "complete", "tidewatch", calling)
	journey = await _resume(app, journey)
	if journey != null: _check_coast(journey, "complete", "tidewatch", calling)


func _check_coast(journey: Node, state: String, checkpoint: String, calling: String) -> void:
	var saved: RefCounted = journey.store.load_session(journey.slot)
	_check(journey.session.coast_story == state and journey.session.checkpoint == checkpoint
		and journey.session.quest.stage == Quest.SEA_GATE_PRIME and saved != null and saved.coast_story == state
		and saved.area == "surface" and saved.checkpoint == checkpoint and saved.quest.stage == Quest.SEA_GATE_PRIME
		and saved.data.calling == calling,
		"%s preserves coastal state %s at %s without changing the main quest" % [calling, state, checkpoint])
	var coast: Node3D = journey.world.coast
	var signal_lamp := coast.get_node("BrineHeadSignal") as Node3D
	var crew_lamp := coast.get_node("TidewatchTrailLamp") as Node3D
	_check(signal_lamp.visible == (state in ["lit", "complete"]) and crew_lamp.visible == (state == "complete"),
		"%s coastal state %s matches the two visible lamps" % [calling, state])


func _check_saved(journey: Node, area: String, anchor: String, stage: String, calling: String) -> void:
	var restored: RefCounted = journey.store.load_session(journey.slot)
	_check(restored != null and restored.area == area and restored.checkpoint == anchor
		and restored.quest.stage == stage and restored.data.calling == calling,
		"%s checkpoint restores %s at %s in %s" % [calling, stage, anchor, area])


func _use_anchor(journey: Node, id: String, expect_dialogue: String = "") -> bool:
	var world: Node3D = journey.world
	var point: Vector3 = world.anchor(id)
	if not _check(point.is_finite(), "current area exposes interaction anchor " + id): return false
	if world.active_area != "surface":
		var objective := Quest.objective(journey.session.quest)
		if world.guide_target(objective).get("id") == id:
			for frame in 1800:
				if world.focused().get("id") == id: break
				Dungeons.walk(world.player, route.waypoint(world, world.guide_target(objective)))
				await physics_frame
			Dungeons.stop()
			return await _interact_focused(journey, id, expect_dialogue)
	# Fast travel to the town before choosing a conversation partner. A
	# schedule can put them several metres from the unloaded town anchor.
	if id in [Quest.WAYFARERS_REST, Quest.TIDEWATCH, "brine_crew"]:
		_place_player(world.player, point + Vector3.UP * 0.2, 0.0)
		world.terrain.update_chunks(world.player.position)
		await _frames(14)
		point = world.anchor(id)
	var step := 0.65 if world.active_area in ["sea_gate", "headworks", "headworks_hush"] else 1.15
	if id == Quest.RELAY_TALLY: step = -1.0
	_place_player(world.player, point + Vector3(0, 0.2, step), 0.0)
	if is_instance_valid(world.terrain): world.terrain.update_chunks(world.player.position)
	await _frames(10)
	return await _interact_focused(journey, id, expect_dialogue)


func _interact_focused(journey: Node, id: String, expect_dialogue: String = "") -> bool:
	if not _check(journey.world.focused().get("id") == id, "normal interaction focuses " + id): return false
	var main: bool = id == journey.session.quest.stage
	if main and id in [Quest.WAYFARERS_REST, Quest.TIDEWATCH, Quest.SUNKEN_FANE,
			Quest.HUSH_KEEPER, Quest.HEADWORKS_IVEN, Quest.HEADWORKS_CHARTER]:
		var world: Node3D = journey.world
		var subject: Node3D
		if world.surface: subject = world.surface.residents[id]
		elif id == Quest.SUNKEN_FANE: subject = world.interior._lantern
		else: subject = world.interior._keeper
		var point: Vector2 = world.player.camera.unproject_position(subject.global_position)
		var pin: Vector2 = journey.guide._pin
		_check(journey.guide.shows_pin() and pin.y < point.y and absf(pin.x - point.x) < 20.0,
			"Field marker appears above the actual character or prop at " + id)
	if main and journey.session.area == "surface" and id != Quest.RELAY_TALLY and journey.world.quest_sites.STATIONS.has(id):
		# Assisted overland placement can skip the approach on which the world
		# normally streams one nearby station every twelve physics ticks.
		for frame in 40:
			if journey.world.quest_sites._active.has(id): break
			await physics_frame
		var lamp: Node3D = journey.world.quest_sites._fourth_lamp
		_check(is_instance_valid(lamp) and lamp.is_visible_in_tree() and lamp.global_basis.y.y < 0.0
			and lamp.global_position.distance_to(journey.world.anchor(id)) < 3.5,
			"one reflected lamp hangs over the active control at " + id)
	journey.interact()
	await _frames(2)
	if id == Quest.MIRECROSS_PILOT:
		if not _check(journey.modal == "choice", "Nole offers a choice even with story text off"): return false
		if not _press_overlay(journey, journey.world.Sluice.RELEASE): return false
		await _frames(2)
		_check(journey.session.tales.get("flood") == "wide", "the crossing changes with the rescue")
	if main and journey.session.quest.stage != id:
		var dialogue: bool = not Quest.STAGES[id].speaker.is_empty() and not journey.session.skip_quest_text
		_check(journey.modal == ("dialogue" if dialogue else ""), "respects reading preference at " + id)
		if journey.session.skip_quest_text:
			var notice: String = journey.get("notification").text
			_check(journey.notice_seconds == 0.0 or notice.begins_with("Fast travel unlocked"),
				"marker-only play only shows unlocks at %s, saw %s" % [id, notice])
	if not expect_dialogue.is_empty():
		var opened := false
		if journey.modal == "dialogue":
			for label: Label in journey.overlay.find_children("*", "Label", true, false):
				opened = opened or label.text == expect_dialogue
		_check(opened, "normal interaction opens " + expect_dialogue)
	journey.dismiss_dialogue()
	await _frames(18)
	return true


func _place_player(player: CharacterBody3D, position: Vector3, yaw: float) -> void:
	player.global_position = position
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _walk_opening_road(journey: Node) -> bool:
	var road: PackedVector2Array = journey.geography.roads()[0]
	var body: CharacterBody3D = journey.world.player
	var stops := {}
	for landmark: Dictionary in journey.geography.landmarks():
		stops[landmark.id] = road.find(landmark.point)
	var bridge: int = stops.river_bridge
	var pass_index: int = stops.ridge_pass
	var fane: int = stops.sunken_fane
	if not _check(bridge >= 0 and bridge < pass_index and pass_index < fane,
		"opening road reaches the bridge, pass and Fane in order"): return false
	for index in fane:
		if not _check(await _walk_to(body, road[index]) and body.is_on_floor(),
			"walks grounded on the opening road at %s" % road[index]): return false
		if index == bridge:
			_check(body.position.y >= 4.7 and body.position.y <= 5.2, "opening walk crosses the bridge deck over water")
		elif index == pass_index:
			_check(body.position.y > 38.0, "opening walk climbs through Ashspine Pass")
	for attempt in 8:
		if journey.world.focused().get("id") == "fane_entry": break
		var marker: Dictionary = journey.world.guide_target(Quest.objective(journey.session.quest))
		var next := route.waypoint(journey.world, marker)
		if not _check(await _walk_to(body, Vector2(next.x, next.z)) and body.is_on_floor(),
			"walks around the entrance geometry"): return false
	return _check(journey.world.focused().get("id") == "fane_entry", "walk reaches the interactable Fane entrance")


func _walk_bridge(journey: Node, geography: RefCounted) -> void:
	var body: CharacterBody3D = journey.world.player
	_place_player(body, Vector3(114, geography.height_at(114, 48) + 0.3, 48), 0.0)
	journey.world.terrain.update_chunks(body.position)
	await _frames(18)
	_check(body.is_on_floor(), "west bridge approach is grounded")
	var far := await _walk_to(body, Vector2(166, 48))
	_check(far and body.is_on_floor() and body.global_position.x > 165.0,
		"normal movement crosses the river and terrain seam to the east bank")
	var near := await _walk_to(body, Vector2(114, 48))
	_check(near and body.is_on_floor() and body.global_position.x < 115.0,
		"the same terrain seam and bridge can be crossed westbound")


func _walk_route(body: CharacterBody3D, points: Array[Vector2], label: String) -> void:
	for point in points:
		if not _check(await _walk_to(body, point) and body.is_on_floor(),
			"walks grounded through %s at %s" % [label, point]): return


func _walk_to(body: CharacterBody3D, destination: Vector2) -> bool:
	var arrived := false
	for tick in 750:
		if not is_instance_valid(body): break
		var delta := destination - Vector2(body.global_position.x, body.global_position.z)
		if delta.length() < 0.7:
			arrived = true
			break
		var direction := Vector3(delta.x, 0, delta.y).normalized()
		var right: Vector3 = body.camera.global_basis.x
		var back := right.cross(Vector3.UP)
		var x := direction.dot(right)
		var y := direction.dot(back)
		_set_strength("move_left", -x)
		_set_strength("move_right", x)
		_set_strength("move_forward", -y)
		_set_strength("move_back", y)
		await physics_frame
	for action in ["move_left", "move_right", "move_forward", "move_back"]: Input.action_release(action)
	await _frames(6)
	return arrived


func _set_strength(action: String, value: float) -> void:
	if value > 0.01:
		Input.action_press(action, value)
	else:
		Input.action_release(action)
