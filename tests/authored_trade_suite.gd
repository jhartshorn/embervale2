extends "res://tests/authored_campaign_suite.gd"
## Walk the new yards with the normal controller, interaction, save and
## journal paths. Only the travel between landmarks is skipped.
const StoryPoints := preload("res://src/world/authored_story_points.gd")
const World := preload("res://src/world/authored_world.gd")
const Works := preload("res://src/world/authored_trade_sites.gd")
const STORIES := ["last_graft", "blue_channel", "glass_freight", "first_frost"]


func _run() -> void:
	var app := App.new()
	root.add_child(app)
	var directory := OS.get_cache_dir().path_join("embervale-trade-%d" % OS.get_process_id())
	app.store = LegacyStore.new(directory.path_join("legacy"))
	app.authored_store = ReplayStore.new(directory.path_join("story"))
	app.settings.bob = 0.0
	await process_frame
	_press_button(app, "Story Mode")
	_press_button(app, "New journey · Mage")
	await _frames(20)
	var journey: Node = app.authored
	_check_links(journey)
	_check_story_survey(journey)
	_check_leads(journey)
	for story in STORIES:
		var steps: Array = SideQuests.QUESTS[story].steps
		for index in steps.size():
			var stage: Dictionary = steps[index]
			var action: String = stage.options.keys()[-1]
			await _visit(journey, stage.site, action, story, index)
	_check(SideQuests.leads(journey.session.side_quests).is_empty(), "accepted leads leave the suggestions")
	_check(SideQuests.result(journey.session.side_quests, "last_graft") == "east", "sheltered planting is final")
	var west := {}
	SideQuests.act(west, "region_thornapple")
	SideQuests.act(west, "region_orra")
	_check(SideQuests.valid(west) and SideQuests.result(west, "last_graft") == "west"
		and SideQuests.act(west, "region_orra_east").is_empty(), "roadside planting cannot be overwritten")
	var old: Dictionary = journey.session.side_quests.duplicate(true)
	journey = await _resume(app, journey)
	if journey:
		_check(journey.session.side_quests == old and journey.session.checkpoint == "cloudfold"
			and journey.world.player.is_on_floor(), "Continue restores all four stories at the last stop")
		_check(journey.world.regional_sites._active.cloudfold.progress == 2, "the windbreak survives Continue")
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("TRADE ROADS · %d checks · %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _check_links(journey: Node) -> void:
	var g: RefCounted = journey.geography
	var network := Roads.new(g.roads())
	for endpoints in [
		[Vector2(-298, 169), Vector2(-291, -244), 450],
		[Vector2(-1400, -389), Vector2(-1280, -720), 500],
		[Vector2(-1280, -720), Vector2(-1060, -1450), 840],
		[Vector2(1944, -102), Vector2(2010, -1018), 990],
	]:
		_check(network.distance_between(endpoints[0], endpoints[1]) < endpoints[2],
			"short road joins %s and %s" % [endpoints[0], endpoints[1]])
	for site: Dictionary in g.landmarks():
		if not Works.SITES.has(site.id): continue
		_check(g.biome_at(site.point.x, site.point.y) == site.biome
			and is_finite(network.distance_between(Vector2.ZERO, site.point))
			and Session.checkpoint_label("surface", site.id) == site.title,
			site.title + " matches the terrain, network and Continue screen")


func _check_story_survey(journey: Node) -> void:
	# A dungeon has the surface survey, but no loaded actors or props.
	var interior := World.new()
	interior.session = Session.new()
	interior.active_area = "fane"
	for site: Dictionary in journey.geography.landmarks(): interior._landmarks[site.id] = site
	for id: String in SideQuests.QUESTS:
		var steps: Array = SideQuests.QUESTS[id].steps
		for index in steps.size():
			interior.session.side_quests[id] = {"step": index}
			var stage: Dictionary = steps[index]
			var points := StoryPoints.for_story(interior, {"id": id})
			var centre: Vector2 = interior._landmarks[stage.site].point
			_check(points.size() == stage.options.size() and not points.has(centre),
				"%s step %d maps every interaction away from the site centre" % [id, index])
			if points.size() > 1: _check(points[0] != points[1], id + " separates the two choices")
		interior.session.side_quests[id].step = steps.size()
		_check(StoryPoints.for_story(interior, {"id": id}).is_empty(), id + " has no goal when complete")
	for pair in [[CoastStory.BRIEFED, CoastStory.LOG], [CoastStory.INSPECTED, CoastStory.SIGNAL],
			[CoastStory.LIT, CoastStory.CREW]]:
		interior.session.coast_story = pair[0]
		_check(StoryPoints.for_story(interior, {"title": "Brine Head"}) == PackedVector2Array([pair[1]]),
			"Brine Head keeps its survey point from a dungeon at " + pair[0])
	interior.free()


func _check_leads(journey: Node) -> void:
	journey._journal()
	_press_overlay(journey, "Regional stories")
	for id in STORIES:
		var story: Dictionary = SideQuests.QUESTS[id]
		if not _press_overlay(journey, story.title): break
		if not _press_overlay(journey, "Show on atlas"): break
		_check(journey.map_view.side_id == story.steps[0].site, id + " shows the correct starting landmark")
		_check(journey.map_view.side_points == StoryPoints.for_story(journey.world, {"id": id}),
			id + " maps the unloaded lead at its interaction point")
		_press_overlay(journey, "Back to story")
		_press_overlay(journey, "Back to regional stories")
	journey.dismiss_dialogue()
	_check(journey.session.side_quests.is_empty(), "browsing does not accept any leads")


func _visit(journey: Node, id: String, action: String, story: String, index: int) -> void:
	var surveyed := StoryPoints.for_story(journey.world, {"id": story})
	journey.session.enter_area("surface", id)
	journey._mount_world()
	await _frames(19)
	var w: Node = journey.world
	var centre: Vector3 = w.anchor(id)
	var target: Vector3 = w.anchor(action)
	if not _check(w.player.is_on_floor() and target.is_finite(), id + " has a safe spawn and a contact"): return
	var live := StoryPoints.for_story(w, {"id": story})
	var options: Array = SideQuests.QUESTS[story].steps[index].options.keys()
	for n in options.size():
		var local: Vector3 = w.surface.to_local(w.anchor(options[n]))
		var point := Vector2(local.x, local.z)
		_check(live.size() > n and surveyed.size() > n and live[n].distance_to(point) < 0.001
			and surveyed[n].distance_to(point) < 0.001, "survey and live point agree for " + options[n])
	if Session.TOWNS.has(id):
		journey.session.data.hp = 3
		if _check(w.focused().get("id") == "rest_" + id, id + " offers rest"):
			journey.interact()
			_check(journey.session.data.hp == Session.MAX_HP, id + " restores health")
	if id == "thornapple" or id == "mosslight":
		var point: Vector2 = w.surface.places[id]
		for path in journey.geography.roads():
			var knot: int = path.find(point)
			if knot < 3 or knot + 3 >= path.size(): continue
			for offset in [-3, 0, 3, 0]:
				var foot: Vector3 = w.surface.to_global(w.surface.ground(path[knot + offset]))
				_check(await _walk_to(w.player, Vector2(foot.x, foot.z)), id + " road clear at %d" % offset)
	var approach := target.move_toward(centre, 1.15)
	_check(await _walk_to(w.player, Vector2(approach.x, approach.z)), id + " reachable on foot")
	if not _check(w.focused().get("id") == action, id + " focuses " + action): return
	var before: Node = w.regional_sites._active[id].node
	if id == "orra":
		journey.store.fail_write = true
		journey.interact()
		journey.store.fail_write = false
		_check(SideQuests.step(journey.session.side_quests, story) == index
			and before == w.regional_sites._active[id].node and w.focused().get("id") == action,
			"failed graft save leaves both beds available")
	journey.interact()
	_check(journey.modal == "dialogue" and not before.is_inside_tree(), id + " changes on success")
	journey.dismiss_dialogue()
	await _frames(6)
	var restored: RefCounted = journey.store.load_session(journey.slot)
	_check(restored and restored.checkpoint == id and restored.quest.stage == Quest.WAYFARERS_REST
		and SideQuests.step(restored.side_quests, story) == index + 1, action + " saves without changing the main quest")
	if id == "star_ring":
		journey.interact()
		var forecast := false
		for label: Label in journey.overlay.find_children("*", "Label", true, false):
			if "Cloudfold in one hour" in label.text: forecast = true
		_check(forecast, "a second reading shows the weather along the high road")
		journey.dismiss_dialogue()
