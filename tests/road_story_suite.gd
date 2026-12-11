extends "res://tests/hush_rescue_suite.gd"

const TestRoadMap = preload("res://src/app/road_map.gd")
const TestSettlementLayout = preload("res://src/world/settlement_layout.gd")
const Session = preload("res://src/game/campaign_session.gd")
const CourtBreach = preload("res://src/game/court_breach.gd")
const CourtSite = preload("res://src/world/court_breach_site.gd")
const Story = preload("res://src/game/campaign_story.gd")
const Route = preload("res://src/world/campaign_route.gd")
const Progression = preload("res://src/game/progression.gd")
const Relief = preload("res://src/game/fort_relief.gd")
const ThornrestReliefSite = preload("res://src/world/thornrest_relief_site.gd")
const CampaignRelay = preload("res://src/world/campaign_relay.gd")
const Finale = preload("res://src/game/campaign_finale.gd")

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


func walk_main_marker(id: String, arrived: Callable, limit: int, marker_provider: Callable = Callable()) -> bool:
	for step in limit:
		if arrived.call(): break
		var host: Node = campaign if app.inline_surface else app
		var marker: Dictionary = marker_provider.call() if marker_provider.is_valid() else host.main_quest_marker()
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


func approach_receipt_lantern() -> bool:
	return await walk_main_marker("room/lantern", func():
		var point := traveller_position()
		return absf(point.x) < 1.5 and point.z <= -15.8, 800)


func mark_chapter(tick: int) -> void:
	sections.append(tick - section_start)
	section_start = tick


func play_dawn_festival(profile: int, escort_count: int) -> bool:
	mark_chapter(int(app.session.data.tick))
	if not await use_target("festival_workbench"): return false
	if app.modal == "festival" and not await press_button(Festival.BRIEFINGS.halia): return false
	check(not app.world.hush_world.festival_arcade.visible and app.world.hush_world.festival_trace.visible,
		label + " sees the market arcade disappear")
	var groups := ["family", "workers"] if profile == 0 else ["family", "volunteers"]
	for group in groups.slice(0, escort_count):
		observe_main_quest("find people in the market")
		if not await use_target("festival_" + group): return false
		var action := "family_foot" if group == "family" else str(group)
		if app.modal == "festival" and not await press_button(Festival.TASKS[action].label): return false
		if not await escort_market_group(group, profile == 0 and group == "family"): return false
		check(Festival.outcomes(app.session.data.festival)[group].status == "safe",
			"%s physically reaches and rescues the market %s" % [label, group])
	if escort_count < 2:
		if not await use_target("festival_refuge"): return false
		if not await press_button("Get yourself to safety"): return false
	if not Festival.finished(app.session.data.festival): return false
	mark_chapter(int(app.session.data.tick))
	return true


func escort_market_group(group: String, reject_first_write: bool) -> bool:
	var market: Node3D = app.world.hush_world
	var view: Dictionary = market.festival_groups[group]
	check(Festival.escort_group(app.session.data.festival) == group and view.lane.visible
		and Festival.outcomes(app.session.data.festival)[group].status == "present",
		label + " reserves the requested group without marking it safe")
	observe_main_quest("lead the market group", "festival_refuge")
	var start: Vector3 = view.street
	var finish: Vector3 = view.safe
	for fraction in [0.35, 0.70, 1.0]:
		var point := start.lerp(finish, fraction)
		if not await go_to(point.x, point.z): return false
		await frames(36)
	if not await focus_target("festival_refuge"): return false
	await frames(50)
	check(market.festival_escort_ready() and view.actor.position.distance_to(start) > 3.0,
		label + " leads the group along the marked lane without teleporting it")
	if not market.festival_escort_ready(): return false
	tap(KEY_E)
	if reject_first_write:
		campaign.store.fail_write = true
		var did_press := await press_button("Bring the group into shelter")
		campaign.store.fail_write = false
		if not did_press: return false
		check(Festival.escort_group(app.session.data.festival) == group and market.festival_escort_ready(),
			label + " failed rescue checkpoint keeps the arrived group ready to retry")
		tap(KEY_E)
	return await press_button("Bring the group into shelter")


func cross_footbridge(east: bool) -> bool:
	var objective := "fane" if east else "nessa_fort"
	var guide: Dictionary = campaign.main_quest_marker()
	check(guide.get("id") == objective and guide.get("via") == "South footbridge",
		label + " the gold guide selects the South footbridge")
	var bridge_z: float = Session.Generator.position(app.session.manifest, "footbridge").z
	var crossing_marker := func() -> Dictionary:
		var marker: Dictionary = campaign.main_quest_marker()
		# Let the live guide steer around the market and along the river bank.
		# Only straighten the return from the Fane, which starts beside the deck.
		if east or marker.get("via") != "South footbridge": return marker
		var player: Vector3 = campaign.world.player.global_position
		var next: Vector3 = marker.position
		if absf(next.z - player.z) > 0.8:
			next.x = player.x
		else:
			next.z = player.z
		marker.position = next
		return marker
	var arrived := await walk_main_marker(objective, func():
		var point := traveller_position()
		var banks: Vector2 = app.session.river_edges(point.z)
		return point.x > banks.y + 2.0 if east else point.x < banks.x - 2.0, 3800, crossing_marker)
	var point := traveller_position()
	var crossed := arrived and absf(point.z - bridge_z) < 1.3
	check(crossed, "%s follows the gold guide across the footbridge (at %s)" % [label, point])
	return crossed


func play_thornrest(plan: String, withdraw: bool = false) -> bool:
	if not await choose_stop("thornrest", plan): return false
	if withdraw:
		if not await approach_stop("thornrest"): return false
		if not await choose_campaign_button("Withdraw and read the Court orders"): return false
		var work: Dictionary = campaign.session.data.thornrest_work
		check(work.plan == plan and work.outcome == "withdrawn" and campaign.road_story_record().thornrest == "anchor",
			label + " withdrawal preserves the chosen plan without granting a Thornrest watch")
		return work.outcome == "withdrawn"
	var origin := Route.position(campaign.session.manifest.route, "thornrest")
	var finish := origin + ThornrestReliefSite.finish_offset(plan)
	observe_main_quest("help the Thornrest crew", "thornrest_finish")
	if plan == "refuge":
		for x in [6.0, 10.0, 14.0]:
			if not await on_road(origin.x + x, origin.z + 1.0): return false
			await frames(70)
	else:
		if not await on_road(origin.x + 8.0, origin.z + 6.0): return false
		check(campaign.main_quest_marker().get("input") == "lantern", label + " recognises the common source")
		tap(KEY_V)
		await frames(8)
		check(campaign.session.data.thornrest_work.get("mended") == 3, label + " closes both cracks with one flash")
	if not await on_road(finish.x, finish.z + 2.25): return false
	for _frame in 320:
		if campaign.world.thornrest_relief_site.ready_to_finish(): break
		await physics_frame
	var ready: bool = campaign.world.thornrest_relief_site.ready_to_finish()
	check(ready and not campaign.road_story_record().has("thornrest"),
		label + " physically completes Thornrest work before committing its outcome")
	if not ready: return false
	await face(Vector2.UP)
	tap(KEY_E)
	var button := "Bring the families inside" if plan == "refuge" else "Confirm the crew made it across"
	if plan == "refuge":
		campaign.store.fail_write = true
		var did_press := await choose_campaign_button(button)
		campaign.store.fail_write = false
		if not did_press: return false
		check(not campaign.road_story_record().has("thornrest"), label + " failed Thornrest checkpoint leaves the reward unclaimed")
		if not await choose_campaign_button("Try again"): return false
	if not await choose_campaign_button(button): return false
	var work: Dictionary = campaign.session.data.thornrest_work
	check(work.plan == plan and work.outcome == "completed" and campaign.road_story_record().thornrest == plan,
		label + " records the selected work and its effective outcome together")
	return true


func fight_quest_enemy(id: String, target: Node3D) -> bool:
	var strikes := 0
	for frame in 600:
		if not is_instance_valid(target) or target.hp <= 0: break
		var player: CharacterBody3D = app.world.player
		var delta: Vector3 = target.global_position - player.global_position
		var offset := Vector2(delta.x, delta.z)
		var move := offset.length() > 1.65
		key(KEY_W, move and offset.y < -0.4)
		key(KEY_S, move and offset.y > 0.4)
		key(KEY_A, move and offset.x < -0.4)
		key(KEY_D, move and offset.x > 0.4)
		if frame % 16 == 0:
			await face(offset)
			if offset.length() < 2.55:
				tap(KEY_Q)
				strikes += 1
		await physics_frame
	release_all()
	await frames(8)
	var won: bool = app.session.data.kills.has(id) or campaign.session.data.kills.has(id)
	check(won and strikes > 0, label + " defeats " + id + " with the normal strike input")
	return won


func check_alarm_lesson() -> void:
	var notification: Label = campaign.get("notification")
	var notice: Control = notification.get_parent()
	var lesson: Control = campaign.opening_tip.get_parent()
	check(notice.is_visible_in_tree() and campaign.notice_time > 0.0 and notification.text.contains("Dawnfire"),
		label + " displays the story notice after ringing the alarm")
	check(lesson.is_visible_in_tree() and campaign.opening_tip.text.contains("Quick attack")
		and lesson.get_global_rect().end.y < notice.get_global_rect().position.y,
		label + " displays the attack lesson above the story notice before the first strike")


func play_dawn_opening(profile: int, escort_count: int = 2) -> bool:
	observe_main_quest("answer the alarm", "dawn_alarm")
	if not await use_target("dawn_alarm"): return false
	observe_main_quest("fight at the inn", "dawn/raider")
	check_alarm_lesson()
	if not await fight_quest_enemy("dawn/raider", app.world.dawn_raider): return false
	observe_main_quest("protect the inn", "dawn_ward")
	if not await use_target("dawn_ward"): return false
	await frames(8)
	check(app.session.data.dawn_quest and app.session.data.hush.site == "taken"
		and not app.session.data.accepted and not app.session.data.delivered,
		label + " defends the inn and advances without opening the grain quest")
	if not await play_dawn_festival(profile, escort_count): return false
	observe_main_quest("follow the trail to the Fane", "fane")
	if not await cross_footbridge(true): return false
	if not await follow_route([fane_point(-16, -10), fane_point(0, -8)]): return false
	if not await interact_at("descend", fane_point(0, -6), Vector2.DOWN): return false
	await frames(12)
	if not check_playable("dungeon", "enters the Fane"): return false
	var fane_ground: Dictionary = app.surface_return_ground
	observe_main_quest("find the lantern", "room/lantern")
	if not await approach_receipt_lantern(): return false
	if not await use_target("lantern"): return false
	observe_main_quest("lantern acquired", HushRescue.GALLERY_GUARD)
	var side := signf(app.session.manifest.rooms[-1].x)
	var flank_first := profile == 1
	if flank_first:
		if not await follow_route([Vector2(2.0 * side, -15.7), Vector2(2.0 * side, -18),
				Vector2(18 * side, -18), Vector2(18 * side, -24)]): return false
		observe_main_quest("outer passage", HushRescue.GALLERY_WRAITH)
		if not await fight_quest_enemy(HushRescue.GALLERY_WRAITH, app.world.fane_wraith): return false
		if not await go_to(18 * side, -36): return false
	else:
		if not await follow_route([Vector2(2, -15.5), Vector2(2, -20), Vector2(0, -21)]): return false
		if not await fight_quest_enemy(HushRescue.GALLERY_GUARD, app.world.fane_skirmisher): return false
		if not await go_to(0, -36): return false
	check(not app.world.crossings.archive.get_meta("open"), label + " one gallery guard still holds the gate")
	var last_guard: Node3D = app.world.fane_skirmisher if flank_first else app.world.fane_wraith
	observe_main_quest("second gallery", last_guard.id)
	if not await fight_quest_enemy(last_guard.id, last_guard): return false
	check(app.world.crossings.archive.get_meta("open") and not app.session.data.hush.evidence.has("read_mark"),
		label + " both galleries clear the gate without a wall mark, wheel or switch")
	if not await go_to(0, -36) or not await fight_bell_warden(): return false
	if not await walk_main_marker("archive_stair", func(): return traveller_position().z < -71.3, 650):
		check(false, label + " follows the gold guide through the north door to the arch stair")
		return false
	if not await use_target("archive_stair"): return false
	await frames(12)
	if not check_playable("surface", "brings the upgraded lantern outside"): return false
	check_return_ground(fane_ground, "Fane stair")
	observe_main_quest("reopen the crossing", "fane_threshold")
	if not await focus_target("hush_threshold", Vector2(0, -2.25)): return false
	tap(KEY_V if profile == 0 else KEY_E)
	await settle_menu()
	return app.session.data.hush.crossing == "revealed"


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


func use_court_service_walk() -> bool:
	if not await on_road(1480.0, -62.0): return false
	var latch := CourtSite.WORLD_POSITION + CourtSite.SERVICE_LATCH_OFFSET
	if not await on_road(latch.x, latch.z + 1.8): return false
	await face(Vector2.UP)
	var focus: Dictionary = campaign.world.focused()
	check(focus.get("id") == CourtBreach.SERVICE_LATCH, label + " reaches the alternate service latch")
	if focus.get("id") != CourtBreach.SERVICE_LATCH: return false
	var pin: String = campaign.session.data.get("road_pin", "")
	var relay_pin: String = campaign.finale_waypoint
	campaign.store.fail_write = true
	tap(KEY_E)
	await frames(8)
	campaign.store.fail_write = false
	check(campaign.session.data.get("road_pin", "") == pin and campaign.finale_waypoint == relay_pin,
		label + " a failed latch write keeps the previous trail")
	check(not campaign.session.data.court_breach.has("service"), label + " a failed write leaves the service bar closed")
	tap(KEY_E)
	await frames(8)
	check(campaign.session.data.court_breach.get("service") == "open", label + " opens the service walk with normal input")
	if campaign.session.data.court_breach.get("service") != "open": return false
	observe_main_quest("opening the service walk replaces earlier trail and relay pins", CourtBreach.SERVICE_PANEL)
	campaign.load_journey(campaign.slot)
	await frames(18)
	app = campaign.district
	observe_main_quest("service walk restored", CourtBreach.SERVICE_PANEL)
	check(campaign.world.court_breach_site.service_collision.disabled,
		label + " reloads the unlocked physical service bar")
	var panel := CourtSite.WORLD_POSITION + CourtSite.SERVICE_PANEL_OFFSET
	if not await on_road(panel.x, -63.1) or not await on_road(panel.x, panel.z + 1.8): return false
	await face(Vector2.UP)
	focus = campaign.world.focused()
	check(focus.get("id") == CourtBreach.SERVICE_PANEL, label + " walks through the service gate to the backup tablet")
	if focus.get("id") != CourtBreach.SERVICE_PANEL: return false
	tap(KEY_E)
	await settle_menu()
	check(campaign.panel.find_children("*", "Label", true, false).any(func(node: Node):
		return node.text == CourtBreach.BACKUP_ACCOUNT), label + " can read the complete service instructions before starting the breach")
	if not await choose_campaign_button("Record the backup instructions"): return false
	observe_main_quest("service evidence read", "court_confrontation")
	return campaign.session.data.court_breach.get("service") == "read"


func play_court(profile: int, method: String = "", read_evidence: bool = true) -> bool:
	if read_evidence and profile == 0 and not await use_court_service_walk(): return false
	if not await on_road(1480.0, -70.0) or not await on_road(1477.15, -70.0): return false
	await face(Vector2.UP)
	var focus: Dictionary = campaign.world.focused()
	check(focus.get("kind") == "court_breach", label + " reaches Varek in the Court courtyard")
	if focus.get("kind") != "court_breach": return false
	tap(KEY_E)
	if read_evidence and profile != 0:
		if not await choose_campaign_button("Read the Crown diagram"): return false
		check(campaign.panel.find_children("*", "Label", true, false).any(func(node: Node):
			return node.text == CourtBreach.MAIN_ACCOUNT), label + " can read the Crown diagram without starting the breach")
		campaign.store.fail_write = true
		var attempted := await choose_campaign_button("Record the diagram")
		campaign.store.fail_write = false
		if not attempted: return false
		check(not campaign.session.data.court_breach.has("main_read"),
			label + " a failed diagram checkpoint leaves the story facts unchanged")
		if not await choose_campaign_button("Record the diagram"): return false
		var saved: RefCounted = campaign.store.load_session(campaign.slot)
		check(saved != null and saved.data.court_breach.get("main_read", false)
			and not saved.data.road_story.has("pale_court"), label + " records the diagram before the confrontation")
	var chosen_method := method if not method.is_empty() else ("persuade" if profile == 0 else "interrupt")
	if not await choose_campaign_button(CourtBreach.RESCUED_MIRI if chosen_method == "persuade" else CourtBreach.METHODS.interrupt):
		return false
	var record: Dictionary = campaign.session.data.court_breach
	var source := ("tablet" if profile == 0 else "register") if read_evidence else Story.COURT_SHUTOFF
	check(record.method == chosen_method and campaign.road_story_record().pale_court == source,
		label + " saves the procedure actually taken and the intervention chosen")
	check(CourtBreach.active(record) and CourtBreach.seconds_left(record, int(campaign.session.data.tick)) > 0,
		label + " commits the breach and exposes a visible escape timer")
	observe_main_quest("Court escape active", "court_escape")
	var escaped := await walk_main_marker("court_escape", func():
		return campaign.session.data.court_breach.outcome == "exit",
		CourtBreach.ESCAPE_TICKS + CourtBreach.VAREK_AID_TICKS + 1)
	check(escaped, label + " reaches the south gate by walking toward the escape marker")
	observe_main_quest("Court escape completed", "last_relay")
	return escaped


func prepare_relay_release(reload_primed: bool) -> bool:
	if not await approach_stop("last_relay"): return false
	check(not campaign.buttons.any(func(button): return button.text == Story.ACTIONS[3].seal),
		label + " asks the player to release the wheel before choosing an ending")
	if not await choose_campaign_button("Stand against the Listener"): return false
	if reload_primed:
		campaign.load_journey(campaign.slot)
		await frames(18)
		app = campaign.district
	observe_main_quest("reach the release wheel", Finale.RELEASE_HANDLE)
	var relay := Route.position(campaign.session.manifest.route, "last_relay")
	if not await on_road(relay.x + 3.0, relay.z): return false
	for frame in 240:
		if campaign.main_quest_marker().get("input") == "lantern": break
		await physics_frame
	check(campaign.main_quest_marker().get("input") == "lantern", label + " sees the lantern cue by the stolen flame")
	tap(KEY_V)
	await frames(8)
	if not await on_road(relay.x + 3.0, relay.z + 4.0) or not await on_road(relay.x - 2.0, relay.z + 4.0): return false
	var point := relay + CampaignRelay.RELEASE_HANDLE_OFFSET
	if not await on_road(point.x, point.z + 2.2): return false
	await face(Vector2.UP)
	var focused: String = campaign.world.focused().get("id", "")
	check(focused == Finale.RELEASE_HANDLE, label + " physically reaches the relay release wheel")
	if focused != Finale.RELEASE_HANDLE: return false
	if reload_primed:
		campaign.store.fail_write = true
		tap(KEY_E)
		await frames(8)
		campaign.store.fail_write = false
		check(campaign.session.data.relay_release == "primed", label + " rejected release checkpoint leaves the wheel retryable")
	tap(KEY_E)
	await frames(8)
	check(campaign.session.data.relay_release == "ready" and not Story.finished(campaign.road_story_record()),
		label + " releases the wheel without committing an ending")
	observe_main_quest("wheel set", "last_relay")
	return await approach_stop("last_relay")


func stage_fort_defence() -> bool:
	if not await choose_campaign_button(Relief.PLANS.defend.choice): return false
	var site: Node3D = campaign.world.fort_relief_site
	for raider in site.raiders.duplicate():
		raider.hit(raider.hp)
		await frames(8)
	var signal_ready: bool = site.task_ready(campaign.session.data.fort_relief)
	check(signal_ready, label + " defeats both raiders before lighting Nessa’s signal")
	if not signal_ready or not await approach_stop("nessa_fort"): return false
	return await choose_campaign_button(Relief.PLANS.defend.task)


func play_fort_escort(withdraw: bool) -> bool:
	if not await choose_campaign_button(Relief.PLANS.escort.choice): return false
	if withdraw:
		if not await approach_stop("nessa_fort") or not await choose_campaign_button("Pull back to the watchtower"): return false
	else:
		for z in [-58.5, -63.0, -68.0, -73.0, -74.0]:
			if not await on_road(1200.0, z): return false
			await frames(56)
	if not await approach_stop(Relief.WATCHTOWER): return false
	var choice := Story.ACTIONS[0].orders if withdraw else Relief.PLANS.escort.task
	if not await choose_campaign_button(choice): return false
	var support: String = Relief.effects(campaign.session.data.fort_relief).support
	check(support == ("" if withdraw else "relief_crews"), label + " reaches the Court lead after the chosen fort outcome")
	return true


func take_trail(title: String) -> bool:
	tap(KEY_J)
	await settle_menu()
	if not await choose_campaign_button("Travel to " + title + " via Miri’s trail"): return false
	await settle_checkpoint_load()
	await frames(12)
	app = campaign.district
	return campaign.playing() and campaign.world.spawn_checked


func prepare_ending(ending: String) -> bool:
	if ending == "restore": return true
	if not await choose_campaign_button("Allies, other paths and bargains"): return false
	if ending == "open":
		if not await choose_campaign_button("Call both watches through the lantern"): return false
		var facts: Dictionary = campaign.finale_record().preparation
		check(facts.hush_watch and facts.surface_watch == "thornrest", label + " the lantern reaches both willing groups")
	if ending == "bargain" and not await choose_campaign_button("Read the Listener’s terms for Tavin"): return false
	return await choose_campaign_button("Back to the choice")


func play_road(profile: int, ending: String = "seal", use_live_fort: bool = false) -> bool:
	var rescued := profile == 0 and not use_live_fort
	var no_support := use_live_fort and ending == "seal"
	var escort_count := 0 if no_support else (1 if use_live_fort and ending == "bargain" else 2)
	section_start = Session.START_TICK
	sections = []
	var calling := "Fighter" if profile == 0 else "Mage"
	label = "%s / seed %08X" % [calling, profile]
	if use_live_fort: label += " / " + ending
	if not await start_calling(calling, profile): return false
	await frames(16)
	if not await play_dawn_opening(profile, escort_count) or not await enter_once(): return false
	mark_chapter(int(app.session.data.tick))
	if rescued:
		if not await complete_rescue(profile): return false
	else:
		if not await go_to(83, -31): return false
		if not await tell_person("miri", "Follow me"): return false
		observe_main_quest("Miri on her way home", "return_threshold")
		if not await return_once(1): return false
		check(active_survivors() == ["miri"], label + " safely returns with Miri before heading east")
	var survivors: Dictionary = app.session.hush_people().duplicate(true)
	observe_main_quest("King’s Road unlocked", "nessa_fort")
	var start_tick: int = app.session.data.tick
	mark_chapter(start_tick)
	if use_live_fort:
		if not await take_trail("the eastern crossroads") or not await on_road(1100, 0): return false
	else:
		if not await follow_route([fane_point(14, -10.5), fane_point(0, -10.5), fane_point(-16, -10), Vector2(25, 75)]): return false
		if not await cross_footbridge(false): return false
		var continuous_player: CharacterBody3D = campaign.world.player
		var junction := Route.position(campaign.session.manifest.route, "district_road")
		var reached := await walk_main_marker("nessa_fort", func():
			var current: Vector3 = campaign.world.player.position + campaign._map_origin()
			return current.x >= junction.x and absf(current.z - junction.z) < 9.0, 5000)
		check(reached and campaign.world.player == continuous_player,
			"%s follows the guide to the King’s Road with one player at %s" % [label, campaign._world_coordinates(campaign.world.player.position)])
		if not reached: return false

	tap(KEY_M)
	await settle_menu()
	var maps: Array = campaign.panel.find_children("*", "Control", true, false).filter(func(node): return node is TestRoadMap)
	check(maps.size() == 1 and maps[0].waypoint == "nessa_fort" and not maps[0].passed.has("pale_court"), label + " map tracks Nessa and keeps later sites undiscovered")
	check(has_atlas_marker(campaign.current_map, campaign.main_quest_marker(), 0.01),
		label + " the full atlas marks the same King’s Road step as the gameplay guide")
	tap(KEY_ESCAPE)
	await settle_menu()

	check((campaign.finale_record().get("preparation", {}).get("western_relay") == "ready") == (escort_count == 2),
		label + " Halia lights the Western stone only after two groups reach safety")
	if not await on_road(1200, 0) or not await approach_stop("nessa_fort"): return false
	if use_live_fort:
		if not await play_fort_escort(ending == "seal"): return false
	elif not await stage_fort_defence():
		return false
	observe_main_quest("fort resolved", "thornrest")
	mark_chapter(int(campaign.session.data.tick))
	var thornrest_plan := "refuge" if rescued or ending == "open" or no_support else "anchor"
	if not await on_road(1200, 0) or not await on_road(1240, 0) or not await play_thornrest(thornrest_plan, no_support): return false
	observe_main_quest("Thornrest sends help", "court_confrontation")
	mark_chapter(int(campaign.session.data.tick))
	check((campaign.finale_record().get("preparation", {}).get("forest_relay") == "ready") == (not no_support),
		label + " the road crew lights the Forest stone only after a completed relief")
	if not await on_road(1480, 0): return false
	var court_method := "interrupt" if no_support else ("persuade" if ending == "restore" else "")
	if not await play_court(profile, court_method, not no_support): return false
	mark_chapter(int(campaign.session.data.tick))
	if not await prepare_relay_release(profile == 0): return false
	if ending != "seal" and not await prepare_ending(ending): return false
	if no_support:
		var choices := Finale.endings(campaign.finale_record(), campaign.road_story_record(), app.session.data, campaign._fort_support())
		check(choices.seal.available and not choices.open.available and choices.open.detail.contains("Nobody is free"),
			label + " the solo seal remains available without any prepared surface watch")
	var expected: Dictionary = campaign.road_story_record().duplicate()
	var before_people: Dictionary = campaign.session.data.district.state.hush.people.duplicate(true)
	var before_seal: Dictionary = campaign.session.data.progression.duplicate(true)
	var ending_button: String = Story.ACTIONS[3][ending]
	var confirmation := "Commit to " + str(Finale.TITLES[ending])
	campaign.store.fail_write = true
	var rejected := await choose_campaign_button(ending_button) and await choose_campaign_button(confirmation)
	campaign.store.fail_write = false
	if not rejected: return false
	check(campaign.road_story_record() == expected and campaign.modal == "Checkpoint unavailable"
		and campaign.session.data.progression == before_seal
		and campaign.session.data.district.state.hush.people == before_people,
		label + " rolls back the ending, survivor assignments and XP on a failed relay checkpoint")
	if not await choose_campaign_button("Try again") or not await choose_campaign_button(ending_button): return false
	if not await choose_campaign_button(confirmation): return false
	check(campaign.road_story_record().last_relay == ending and campaign._road_waypoint() == "wayfarers_rest",
		label + " commits the selected ending and routes west on the surface")
	if ending == "bargain":
		var returned: Array = campaign.finale_record().result.returned
		check(returned == ["tavin"], label + " the bargain returns only the named neighbour")
		survivors.tavin.merge({"status": "returned", "space": "surface", "anchor": HushRescue.REFUGE,
			"last_safe_anchor": HushRescue.REFUGE, "destination": HushRescue.REFUGE}, true)
	elif ending == "open":
		for watcher: String in Finale.HUSH_WATCH:
			survivors[watcher].merge({"status": "watch", "anchor": HushRescue.GATHER,
				"last_safe_anchor": HushRescue.GATHER, "destination": HushRescue.GATHER}, true)
	check(campaign.session.data.progression.xp == before_seal.xp + Progression.MILESTONES.last_road,
		label + " claims the final relay XP once after retry")
	var slot: String = campaign.slot
	campaign.load_journey(slot)
	await frames(18)
	app = campaign.district
	observe_main_quest("final relay checkpoint restored", "innkeeper")
	check(campaign.world.player.is_on_floor() and campaign.road_story_record().last_relay == ending,
		label + " resumes the completed ending on the Court approach")

	if use_live_fort:
		if not await take_trail("Wayfarer’s Rest"): return false
	else:
		if not await on_road(1480, 0) or not await on_road(550, 0): return false
		if not await walk_branch(false): return false
	await frames(18)
	app = campaign.district
	if not check_playable("surface", "returns to the district on the same journey"): return false
	var threshold: Node3D = app.world.hush_world
	check(app.session.hush_people() == survivors and (threshold.crossing_gate.collision_layer == 0) == (ending == "seal"),
		label + " keeps the exact survivor outcomes and the correct physical Hush passage")
	var arch := target_area("hush_threshold" if ending == "seal" else "hush_enter")
	var state := {"seal": "sealed", "restore": "stabilised", "open": "Both on watch", "bargain": "Listener’s passage"}
	check(arch != null and arch.get_meta("interaction").title.contains(state[ending])
		and threshold.crossing_light.visible == (ending != "seal")
		and threshold.find_children("*", "Label3D", true, false).is_empty(),
		label + " the arch shows passage by its light and reports the ending on approach")
	if not await use_target("innkeeper", Vector2(0, -2.2)): return false
	if not await press_button(Story.ACTIONS[4].report): return false
	check(campaign.road_story_record().has("wayfarers_rest") and app.modal == "road_epilogue", label + " reports back in the inn")
	var court_choice := CourtBreach.choice_summary(campaign.session.data.court_breach)
	check(not court_choice.is_empty() and app.modal_root.find_children("*", "Label", true, false).any(
		func(node: Node): return node.text == court_choice), label + " reports the actual choice at the Court")
	var progress: Dictionary = app.session.data.progression.duplicate(true)
	var main_awards := ["inn_defence", "festival", "bell_warden", "hush_expedition",
		"nessa_fort", "thornrest", "pale_court", "last_road", "road_home"]
	check(main_awards.all(func(id): return progress.milestones.has(id))
		and progress.milestones.has("hush_rescue") == rescued,
		"%s earns the route milestones and applicable rescue reward: %s" % [label, progress.milestones])
	# The original defence replay additionally earns the two controlled raider kills.
	# An escort, withdrawal or Miri-only rescue can complete the story at level three.
	var minimum_level := 3 if use_live_fort else 4
	check(Progression.level(progress) >= minimum_level,
		"%s reaches the expected level floor with %d XP" % [label, progress.xp])
	campaign.load_journey(slot, app)
	await frames(18)
	app = campaign.district
	var saved: RefCounted = campaign.store.load_session(slot)
	check(saved.data.road_story.size() == Story.STOPS.size() and saved.data.road_story.last_relay == ending and app.session.hush_people() == survivors,
		label + " retains the complete ending and survivors after reload")
	check(saved.data.progression == progress and app.session.data.progression == progress,
		label + " preserves all combat and quest progression after returning and reloading")
	check(campaign.main_quest_marker().is_empty() and not campaign.quest_guide.is_visible_in_tree(),
		label + " clears the main marker after the final report and reload")
	tap(KEY_J)
	await settle_menu()
	check(campaign.panel != null and campaign.panel.find_children("*", "Label", true, false).any(
		func(line: Label): return line.text == Story.MARKET_ROLL_LEAD),
		label + " the main Journal remembers the optional market destination after reload")
	if not await choose_campaign_button("Side quests"): return false
	var lines: Array[Node] = app.modal_root.find_children("*", "Label", true, false)
	check(lines.any(func(line: Label): return line.text == "Miri · Safe at Wayfarer’s Rest"),
		label + " the detailed journal lists Miri at the inn after the report and reload")
	await cancel_menu()
	mark_chapter(int(app.session.data.tick))
	route_ticks["%08X" % profile] = section_start - start_tick
	chapter_ticks["%08X" % profile] = sections
	return await check_market_return(ending, escort_count)


func check_market_return(ending: String, escort_count: int) -> bool:
	var original: Dictionary = app.session.data.festival.duplicate(true)
	var people: Dictionary = app.session.hush_people().duplicate(true)
	var road: Dictionary = campaign.road_story_record().duplicate(true)
	var groups := Festival.outcomes(original)
	var halia := target_area("festival_workbench")
	var destination := "festival_workbench"
	if ending == "seal":
		if halia != null:
			halia.get_parent().queue_free()
			await frames(1)
		destination = "festival_refuge"
	var refuge := target_area("festival_refuge")
	check(refuge != null and refuge.get_meta("interaction").title.contains("roll call")
		and refuge.get_node("SurveyorLantern").is_visible_in_tree(),
		label + " the market refuge lantern offers the roll call on approach after the inn report")
	var inn := TestSettlementLayout.house_center(app.session.manifest, "inn")
	var from_inn := traveller_position() - inn
	if absf(from_inn.x) < 5.0 and from_inn.z > -5.0 and from_inn.z < 10.5:
		if app.world._inside_inn(traveller_position()):
			# Line up with the narrow south doorway before walking toward the market.
			for step in 30:
				var dx := inn.x - traveller_position().x
				if absf(dx) < 0.17: break
				key(KEY_A, dx < 0.0)
				key(KEY_D, dx > 0.0)
				await physics_frame
			release_all()
		if not await follow_route([Vector2(traveller_position().x, inn.z + 10.5),
			Vector2(inn.x + 8.0, inn.z + 10.5)]): return false
	if not await use_target(destination): return false
	check(app.modal == "market_accounting", label + " opens the market roll in the field")
	if app.modal != "market_accounting": return false
	check(app.page_scroll.scroll_vertical == 0, label + " shows the roll from the first line")
	var expected_context := {
		"seal": "The Fane crossing is sealed.", "restore": "The relays hold the Fane crossing steady.",
		"open": Finale.hush_watch_summary(app.session.data), "bargain": "The Listener still has a way through the Fane.",
	}
	var messages: Array = app.modal_root.find_children("*", "Label", true, false).map(func(node: Node): return node.text)
	var sheltered := 0
	for id: String in Festival.GROUPS:
		var confirmed: bool = groups[id].status == "safe"
		if confirmed: sheltered += 1
		var status := "Reached the market refuge" if confirmed else "Still missing"
		check(messages.has(Festival.GROUPS[id].name + " · " + status),
			label + " reports the saved fate of " + Festival.GROUPS[id].name)
	check(sheltered == escort_count and messages.any(func(line: String): return line.begins_with(expected_context[ending])),
		label + " gives the known shelter count and the actual ending conditions")
	await cancel_menu()
	if not await use_target(destination): return false
	check(app.modal == "market_accounting" and app.session.data.festival == original and app.session.hush_people() == people
		and campaign.road_story_record() == road and app.hush_crossing_sealed() == (ending == "seal"),
		label + " the repeat visit leaves the rescue history and passage unchanged")
	await cancel_menu()
	return true


func run() -> void:
	campaign = HushCampaign.new()
	campaign.legacy_quest = false
	root.add_child(campaign)
	Engine.max_fps = 0
	var path := OS.get_cache_dir().path_join("embervale-road-story-" + str(OS.get_process_id()))
	campaign.store = ReplayStore.new(path)
	var seeds := [0xA186FA44] if "--generated" in OS.get_cmdline_user_args() else [0, 1]
	for profile: int in seeds:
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
