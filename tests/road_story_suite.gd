extends "res://tests/hush_rescue_suite.gd"

const TestRoadMap = preload("res://src/app/road_map.gd")
const Session = preload("res://src/game/campaign_session.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const Story = preload("res://src/game/campaign_story.gd")
const Route = preload("res://src/world/campaign_route.gd")
const Landscape = preload("res://src/world/district_landscape.gd")
const Progression = preload("res://src/game/progression.gd")

var route_ticks: Dictionary = {}
var chapter_ticks: Dictionary = {}
var section_start: int
var sections: Array[int]


func mark_chapter(tick: int) -> void:
	sections.append(tick - section_start)
	section_start = tick


func play_festival(profile: int) -> bool:
	mark_chapter(int(app.session.data.tick))
	if not await super.play_festival(profile): return false
	mark_chapter(int(app.session.data.tick))
	return true


func on_road(x: float, z: float) -> bool:
	var run := absf(campaign.world.terrain._global_x(campaign.world.player.position.x) - x) > 100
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
	var matches: bool = focused.get("id") == id or (id == "district_road" and focused.get("kind") == "district")
	check(matches, "%s physically reaches and focuses %s (found %s)" % [label, id, focused])
	if matches:
		tap(KEY_E)
		await settle_menu()
	return matches


func walk_home() -> bool:
	var outside := Landscape.to_global(Vector3(Landscape.SOUTH_GATE.x, 0.0, Landscape.EXIT.y + 4.0))
	if not await on_road(outside.x, outside.z): return false
	key(KEY_W, true)
	for frame in 600:
		if is_instance_valid(campaign.district): break
		await physics_frame
	release_all()
	await frames(18)
	check(is_instance_valid(campaign.district), label + " walks into the district along the northbound road")
	if not is_instance_valid(campaign.district): return false
	app = campaign.district
	return await follow_route([Vector2(Landscape.SOUTH_GATE.x, 152), Vector2(Landscape.SOUTH_GATE.x, 52),
		Vector2(Landscape.SOUTH_GATE.x, -20)])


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
	if not await on_road(1480.0, -70.0) or not await on_road(1480.0, -55.0): return false
	record = campaign.session.data.court_breach
	check(record.outcome == "exit", label + " escapes on foot through the marked south gate")
	return record.outcome == "exit"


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
	var start_tick: int = app.session.data.tick
	mark_chapter(start_tick)
	if not await follow_route([FANE_ROAD, Vector2(39, 81), Vector2(25, 75)]): return false
	if not await cross_river(false): return false
	if not await use_target(app.ONWARD_TARGET): return false
	await frames(18)
	if not is_instance_valid(campaign.world): return false

	tap(KEY_M)
	await settle_menu()
	var maps: Array = campaign.panel.find_children("*", "Control", true, false).filter(func(node): return node is TestRoadMap)
	check(maps.size() == 1 and maps[0].waypoint == "nessa_fort" and maps[0].passed.is_empty(), label + " map tracks Nessa and keeps later sites undiscovered")
	tap(KEY_ESCAPE)
	await settle_menu()

	if not await on_road(1200, 0) or not await choose_stop("nessa_fort", "nessa" if rescued else "orders"): return false
	mark_chapter(int(campaign.session.data.tick))
	if not await on_road(1200, 0) or not await on_road(1240, 0) or not await choose_stop("thornrest", "refuge" if rescued else "anchor"): return false
	mark_chapter(int(campaign.session.data.tick))
	if not await on_road(1480, 0) or not await choose_stop("pale_court", "register" if rescued else "tablet"): return false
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
	check(Story.sealed(campaign.road_story_record()) and campaign._road_waypoint() == "district_road",
		label + " commits the seal and routes west on the surface")
	check(campaign.session.data.progression.xp == before_seal.xp + Progression.MILESTONES.last_road,
		label + " claims the final relay XP once after retry")
	var slot: String = campaign.slot
	campaign.load_journey(slot)
	await frames(18)
	check(campaign.world.player.is_on_floor() and Story.sealed(campaign.road_story_record()),
		label + " resumes the completed seal on the Court approach")

	if not await on_road(1480, 0) or not await on_road(550, 0): return false
	if rescued:
		if not await approach_stop("district_road"): return false
	elif not await walk_home():
		return false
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
