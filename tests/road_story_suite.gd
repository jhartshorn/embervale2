extends "res://tests/hush_rescue_suite.gd"

const TestRoadMap = preload("res://src/app/road_map.gd")
const Session = preload("res://src/game/campaign_session.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const Story = preload("res://src/game/campaign_story.gd")
const Route = preload("res://src/world/campaign_route.gd")
const Progression = preload("res://src/game/progression.gd")

var route_ticks: Dictionary = {}
var chapter_ticks: Dictionary = {}
var section_start: int
var sections: Array[int]


func observe_main_quest(stage: String, target: String = "") -> void:
	var host: Node = campaign if app.inline_surface else app
	var marker: Dictionary = host.main_quest_marker()
	var point: Vector3 = marker.get("position", Vector3.INF)
	var action: String = marker.get("action", "")
	var id: String = marker.get("id", "")
	var description := "%s · %s" % [label, stage]
	check(point.is_finite() and not action.is_empty() and not id.is_empty(),
		"%s has a positioned main objective with a next action (%s)" % [description, id])
	if not target.is_empty():
		check(id == target, "%s marks %s (found %s)" % [description, target, id])
	if host.playing():
		var guide: Control = host.quest_guide
		check(guide.is_visible_in_tree() and guide.marker_id == id and guide.action_text == action,
			"%s displays the current objective in active play (%s)" % [description, guide.marker_id])
	if app.inline_surface and host.playing():
		check(has_atlas_marker(campaign.minimap, marker, 0.35), description + " marks the objective on the surface minimap")
	elif not app.inline_surface:
		var mapped: Dictionary = app.minimap.visible_quest_marker()
		check(mapped.get("id", "") == id and mapped.get("position", Vector3.INF) == point,
			description + " marks the same next step on the dungeon or Hush map")


func has_atlas_marker(atlas: Control, marker: Dictionary, tolerance: float) -> bool:
	if marker.is_empty(): return false
	return atlas.landmarks.any(func(entry: Dictionary):
		return entry.get("kind") == "main_quest" and entry.get("id") == marker.id \
			and entry.position.distance_to(marker.position) <= tolerance)


func walk_main_marker(id: String, arrived: Callable, limit: int) -> bool:
	for step in limit:
		if arrived.call(): break
		var host: Node = campaign if app.inline_surface else app
		var marker: Dictionary = host.main_quest_marker()
		if marker.get("id") != id: break
		var delta: Vector3 = marker.position - host.world.player.global_position
		key(KEY_A, delta.x < -0.35)
		key(KEY_D, delta.x > 0.35)
		key(KEY_W, delta.z < -0.35)
		key(KEY_S, delta.z > 0.35)
		await physics_frame
	release_all()
	await frames(4)
	return arrived.call()


func cross_wagon_route(crossing_z: float, profile: int) -> bool:
	if profile != 0: return await super.cross_wagon_route(crossing_z, profile)
	var crossed := await walk_main_marker("recipient", func():
		var point := traveller_position()
		return point.x > app.session.river_edges(point.z).y + 0.5, 1600)
	check(crossed, label + " reaches the east bank by following the delivery marker")
	return crossed


func approach_receipt_lantern() -> bool:
	return await walk_main_marker("room/lantern", func():
		var point := traveller_position()
		return absf(point.x) < 1.5 and point.z <= -15.8, 800)


func mark_chapter(tick: int) -> void:
	sections.append(tick - section_start)
	section_start = tick


func play_festival(profile: int) -> bool:
	mark_chapter(int(app.session.data.tick))
	if not await super.play_festival(profile): return false
	mark_chapter(int(app.session.data.tick))
	return true


func on_road(x: float, z: float) -> bool:
	var current: Vector3 = campaign.world.player.position + campaign._map_origin()
	var run := Vector2(current.x - x, current.z - z).length() > 100.0
	for frame in 12000:
		var player: CharacterBody3D = campaign.world.player
		var terrain: Node3D = campaign.world.terrain
		var delta := Vector2(x - terrain._global_x(player.position.x), z - terrain._global_z(player.position.z))
		if delta.length() < 0.65:
			release_all()
			await frames(4)
			return true
		key(KEY_SHIFT, run)
		key(KEY_A, delta.x < -0.35)
		key(KEY_D, delta.x > 0.35)
		key(KEY_W, delta.y < -0.35)
		key(KEY_S, delta.y > 0.35)
		await physics_frame
	release_all()
	check(false, "%s road traversal reaches %s from %s" % [label, Vector2(x, z), campaign._world_coordinates(campaign.world.player.position)])
	return false


func approach_stop(id: String) -> bool:
	var point := Route.position(campaign.session.manifest.route, id)
	if not await on_road(point.x, point.z + 2.0): return false
	await face(Vector2.UP)
	var focused: Dictionary = campaign.world.focused()
	var matches: bool = focused.get("id") == id
	check(matches, "%s physically reaches and focuses %s (found %s)" % [label, id, focused])
	if matches:
		tap(KEY_E)
		await settle_menu()
	return matches


func walk_branch(toward_highway: bool) -> bool:
	var start := "wayfarers_rest" if toward_highway else "district_road"
	var finish := "district_road" if toward_highway else "wayfarers_rest"
	var branch := Route.next_link(campaign.session.manifest.route, start, finish)
	var surface: Node3D = campaign.world
	var player: Node3D = surface.player
	var current: Vector3 = player.position + campaign._map_origin()
	var previous := Vector2(current.x, current.z)
	for point: Array in branch.waypoints_cm:
		var next := Vector2(point[0], point[2]) / 100.0
		var delta := (next - previous).abs()
		# Discrete movement keys steer at 45 degrees when held together.
		# Follow close samples of an angled lane so the replay stays on the road.
		var steps := maxi(1, ceili(previous.distance_to(next) / 5.0)) if minf(delta.x, delta.y) > 0.7 else 1
		for index in range(1, steps + 1):
			var sample := previous.lerp(next, float(index) / steps)
			if not await on_road(sample.x, sample.y): return false
		previous = next
	var continuous: bool = campaign.world == surface and surface.player == player
	check(continuous, label + " follows the generated inn road with one world and player")
	return continuous


func choose_stop(id: String, action: String) -> bool:
	var objective: Dictionary = campaign.world.story_objective()
	check(objective.get("id") == id, label + " tracks " + id)
	if objective.get("id") != id: return false
	if not await approach_stop(id): return false
	return await choose_campaign_button(objective.actions[action])


func play_court(profile: int) -> bool:
	if not await on_road(1480.0, -70.0) or not await on_road(1477.15, -70.0): return false
	await face(Vector2.UP)
	var focus: Dictionary = campaign.world.focused()
	check(focus.get("kind") == "court_breach", label + " reaches Varek in the Court courtyard")
	if focus.get("kind") != "court_breach": return false
	tap(KEY_E)
	if not await choose_campaign_button(CourtBreach.METHODS.persuade if profile == 0 else CourtBreach.METHODS.interrupt):
		return false
	var record: Dictionary = campaign.session.data.court_breach
	check(CourtBreach.active(record) and CourtBreach.seconds_left(record, int(campaign.session.data.tick)) > 0,
		label + " commits the breach and exposes a visible escape timer")
	observe_main_quest("Court escape active", "court_escape")
	var escaped := await walk_main_marker("court_escape", func():
		return campaign.session.data.court_breach.outcome == "exit",
		CourtBreach.ESCAPE_TICKS + CourtBreach.VAREK_AID_TICKS + 1)
	check(escaped, label + " reaches the south gate by walking toward the escape marker")
	observe_main_quest("Court escape completed", "last_relay")
	return escaped


func play_road(profile: int) -> bool:
	var rescued := profile == 0
	section_start = Session.START_TICK
	sections = []
	var calling := "Fighter" if rescued else "Mage"
	await run_calling(calling, profile)
	release_all()
	if not is_instance_valid(app) or app.modal != "chronicle": return false
	if not await prepare_threshold(profile) or not await enter_once(): return false
	mark_chapter(int(app.session.data.tick))
	if rescued:
		if not await complete_rescue(profile): return false
	else:
		if not await show_survival(profile) or not await return_once(): return false
		check(active_survivors().is_empty(), label + " leaves all three survivors in the Hush")
	var survivors: Dictionary = app.session.hush_people().duplicate(true)
	observe_main_quest("King’s Road unlocked", "nessa_fort")
	var start_tick: int = app.session.data.tick
	mark_chapter(start_tick)
	if not await follow_route([fane_point(14, -10.5), fane_point(0, -10.5), fane_point(-16, -10), Vector2(25, 75)]): return false
	if not await cross_river(false): return false
	if not await follow_route([Vector2(-65, -33), Vector2(-93, -24)]): return false
	if not await walk_branch(true): return false

	tap(KEY_M)
	await settle_menu()
	var maps: Array = campaign.panel.find_children("*", "Control", true, false).filter(func(node): return node is TestRoadMap)
	check(maps.size() == 1 and maps[0].waypoint == "nessa_fort" and maps[0].passed.is_empty(), label + " map tracks Nessa and keeps later sites undiscovered")
	check(has_atlas_marker(campaign.current_map, campaign.main_quest_marker(), 0.01),
		label + " the full atlas marks the same King’s Road step as the gameplay guide")
	tap(KEY_ESCAPE)
	await settle_menu()

	if not await on_road(1200, 0) or not await choose_stop("nessa_fort", "nessa" if rescued else "orders"): return false
	observe_main_quest("fort evidence recorded", "thornrest")
	mark_chapter(int(campaign.session.data.tick))
	if not await on_road(1200, 0) or not await on_road(1240, 0) or not await choose_stop("thornrest", "refuge" if rescued else "anchor"): return false
	observe_main_quest("Thornrest orders given", "pale_court")
	mark_chapter(int(campaign.session.data.tick))
	if not await on_road(1480, 0) or not await choose_stop("pale_court", "register" if rescued else "tablet"): return false
	observe_main_quest("Court evidence recorded", "court_confrontation")
	if not await play_court(profile): return false
	mark_chapter(int(campaign.session.data.tick))
	if not await approach_stop("last_relay"): return false
	var expected: Dictionary = campaign.road_story_record().duplicate()
	var before_seal: Dictionary = campaign.session.data.progression.duplicate(true)
	var seal_button: String = Story.ACTIONS[3].seal
	campaign.store.fail_write = true
	if not await choose_campaign_button(seal_button): return false
	if not await choose_campaign_button("Commit to The Last Door Closed"): return false
	check(campaign.road_story_record() == expected and campaign.modal == "Checkpoint unavailable"
		and campaign.session.data.progression == before_seal,
		label + " rolls back the ending and XP on a failed seal checkpoint")
	campaign.store.fail_write = false
	if not await choose_campaign_button("Try again") or not await choose_campaign_button(seal_button): return false
	if not await choose_campaign_button("Commit to The Last Door Closed"): return false
	check(Story.sealed(campaign.road_story_record()) and campaign._road_waypoint() == "wayfarers_rest",
		label + " commits the seal and routes west on the surface")
	check(campaign.session.data.progression.xp == before_seal.xp + Progression.MILESTONES.last_road,
		label + " claims the final relay XP once after retry")
	var slot: String = campaign.slot
	campaign.load_journey(slot)
	await frames(18)
	app = campaign.district
	observe_main_quest("final relay checkpoint restored", "innkeeper")
	check(campaign.world.player.is_on_floor() and Story.sealed(campaign.road_story_record()),
		label + " resumes the completed seal on the Court approach")

	if not await on_road(1480, 0) or not await on_road(550, 0): return false
	if not await walk_branch(false): return false
	await frames(18)
	app = campaign.district
	if not check_playable("surface", "returns to the district on the same journey"): return false
	check(app.session.hush_people() == survivors and app.world.hush_world.crossing_gate.collision_layer == 0,
		label + " keeps the exact survivor outcomes and closes the physical Hush crossing")
	if not await use_target("innkeeper", Vector2(0, -2.2)): return false
	if not await press_button(Story.ACTIONS[4].report): return false
	check(campaign.road_story_record().has("wayfarers_rest") and app.modal == "road_epilogue", label + " reports back in the inn")
	var progress: Dictionary = app.session.data.progression.duplicate(true)
	var main_awards := ["grain_delivery", "receipt_case", "festival", "bell_warden", "hush_expedition",
		"nessa_fort", "thornrest", "pale_court", "last_road", "road_home"]
	check(main_awards.all(func(id): return progress.milestones.has(id))
		and progress.milestones.has("hush_rescue") == rescued
		and Progression.level(progress) >= 4,
		label + " earns main-route levels and the applicable rescue reward")
	campaign.load_journey(slot, app)
	await frames(18)
	app = campaign.district
	var saved: RefCounted = campaign.store.load_session(slot)
	check(saved.data.road_story.size() == Story.STOPS.size() and app.session.hush_people() == survivors,
		label + " retains the complete ending and survivors after reload")
	check(saved.data.progression == progress and app.session.data.progression == progress,
		label + " preserves all combat and quest progression after returning and reloading")
	check(campaign.main_quest_marker().is_empty() and not campaign.quest_guide.is_visible_in_tree(),
		label + " clears the main marker after the final report and reload")
	mark_chapter(int(app.session.data.tick))
	route_ticks["%08X" % profile] = section_start - start_tick
	chapter_ticks["%08X" % profile] = sections
	return true


func run() -> void:
	campaign = HushCampaign.new()
	root.add_child(campaign)
	Engine.max_fps = 0
	var path := OS.get_cache_dir().path_join("embervale-road-story-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
	for profile in [0, 1]:
		check(await play_road(profile), label + " plays from the title to The Last Door Closed")
		release_all()
		campaign._unload_space()
		campaign.session = null
		campaign._title()
	for id in campaign.store.slots():
		var folder := path.path_join(id)
		for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(path)
	paused = false
	campaign.queue_free()
	await settle_menu()
	print("ROAD_STORY_RESULT ", JSON.stringify({"checks": checks, "failures": failures, "route_ticks": route_ticks, "chapter_ticks": chapter_ticks}))
	quit(0 if failures.is_empty() else 1)
