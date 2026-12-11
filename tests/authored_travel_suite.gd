extends "res://tests/authored_campaign_suite.gd"

# Use the same road, calling and movement for each pair of walks. Only the
# time of departure changes. No sprinting, combat input or stops to heal.
const Patrols = preload("res://src/world/authored_patrols.gd")
const WALK_METRES := 380.0
const CONTACT_RANGE := 14.0
const TICKS_PER_SECOND := 60

class Walk:
	var contacts := {}
	var attackers := {}
	var peak := 0
	var ticks := 0
	var previous_contact := 0
	var longest_gap := 0
	var hp_lost := 0
	var metres := 0.0

	func observe(world: Node3D) -> void:
		ticks += 1
		hp_lost = maxi(hp_lost, Session.MAX_HP - int(world.session.data.hp))
		# A single enemy trailing the player cannot mask an empty stretch.
		longest_gap = maxi(longest_gap, ticks - previous_contact)
		var nearby := 0
		for enemy: Node3D in world.enemies:
			if not is_instance_valid(enemy) or enemy.hp <= 0: continue
			if enemy.phase not in ["chase", "windup", "active"]: continue
			if enemy.global_position.distance_squared_to(world.player.global_position) > CONTACT_RANGE ** 2: continue
			nearby += 1
			if not contacts.has(enemy.id):
				contacts[enemy.id] = true
				previous_contact = ticks
			if enemy.phase == "windup": attackers[enemy.id] = true
		peak = maxi(peak, nearby)

	func report() -> Dictionary:
		return {"contacts": contacts.size(), "attackers": attackers.size(), "peak": peak, "hp_lost": hp_lost,
			"metres": snappedf(metres, 0.1), "seconds": snappedf(float(ticks) / TICKS_PER_SECOND, 0.1),
			"longest_gap_seconds": snappedf(float(longest_gap) / TICKS_PER_SECOND, 0.1)}


func _run() -> void:
	var directory := OS.get_cache_dir().path_join("embervale-authored-travel-" + str(OS.get_process_id()))
	var app := App.new()
	root.add_child(app)
	app.authored_store = Store.new(directory.path_join("authored"))
	app.store = LegacyStore.new(directory.path_join("legacy"))
	await process_frame
	_check_scout_distribution()
	await _check_first_scout(app)
	await _compare(app, "Fighter", "river_bridge", "sunken_fane")
	await _compare(app, "Mage", "glasswell", "broken_sundial")
	# Keep a long stretch that reaches the causeway with no deliberate healing.
	await _compare(app, "Fighter", "wayfarers_rest", "mirecross", 850.0)
	app.queue_free()
	await _drain_audio()
	for failure in failures: printerr("FAIL · " + failure)
	print("AUTHORED_TRAVEL_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _check_scout_distribution() -> void:
	var uniform := 0
	var cells := 0
	var crossings := 0
	var bounds: Rect2 = Geography.WORLD_BOUNDS
	for x in range(int(bounds.position.x / Patrols.CELL), int(bounds.end.x / Patrols.CELL), 8):
		for y in range(int(bounds.position.y / Patrols.CELL), int(bounds.end.y / Patrols.CELL), 8):
			var local := 0
			for i in 8:
				for j in 8:
					if Patrols.scout_crosses(Vector2i(x + i, y + j)): local += 1
			if local == 0 or local == 64: uniform += 1
			cells += 64
			crossings += local
	_check(uniform == 0 and crossings > cells * 0.25 and crossings < cells * 0.4,
		"scouts mix crossings and verge approaches within each 512 m stretch of the valley")


func _compare(app: Node, calling: String, start: String, goal: String, metres := WALK_METRES) -> void:
	var day := await _travel(app, calling, start, goal, false, metres)
	var night := await _travel(app, calling, start, goal, true, metres)
	_check(night.contacts.size() > day.contacts.size(), start + " brings more close pursuit at night")
	_check(night.attackers.size() > day.attackers.size(), start + " brings more attacks after dark")


func _travel(app: Node, calling: String, start: String, goal: String, night: bool, metres: float) -> Walk:
	var label := "%s to %s / %s / %s" % [start, goal, calling, "night" if night else "day"]
	var session := Session.new(calling)
	session.quest.stage = Quest.RELAY_TALLY if start == "wayfarers_rest" else Quest.SUNKEN_FANE
	session.enter_area("surface", start)
	session.valley_ticks = (21 if night else 12) * 60 * Session.Almanac.TICKS_PER_MINUTE
	app._launch_handcrafted(session, app.authored_store.new_slot())
	await _frames(18)
	var world: Node3D = app.authored.world
	var player: CharacterBody3D = world.player
	# The native renderer can still be preparing the first terrain tiles.
	for frame in 120:
		if app.authored.playing() and player.is_on_floor(): break
		await physics_frame
	var destination: Vector2 = world.surface.places[goal]
	var previous: Vector2 = world.global_map_point()
	var target := Vector3.INF
	var stats := Walk.new()
	_check(app.authored.playing() and player.is_on_floor(), label + " starts on solid ground")
	var limit := ceili(metres / 4.0 + 5.0) * TICKS_PER_SECOND
	while stats.ticks < limit and stats.metres < metres:
		if not is_instance_valid(world) or app.authored.world != world or session.data.hp <= 0: break
		var point: Vector2 = world.global_map_point()
		var step := previous.distance_to(point)
		if step > 1.0: break
		stats.metres += step
		previous = point
		stats.observe(world)
		if stats.ticks % 10 == 1:
			var guide: Dictionary = world.roads.guidance(point, destination)
			if guide.is_empty(): break
			target = world.surface.to_global(world.surface.road_position(guide.point))
		Dungeons.walk(player, target)
		await physics_frame
	Dungeons.stop()
	print("AUTHORED_TRAVEL ", label, " ", JSON.stringify(stats.report()))
	_check(stats.metres >= metres and is_instance_valid(world) and app.authored.world == world
		and session.data.hp > 0, label + " covers the route alive without a respawn")
	_check(stats.contacts.size() >= floori(metres / (90.0 if night else 150.0)), label + " meets regular close pursuit")
	_check(stats.longest_gap <= (27 if night else 35) * TICKS_PER_SECOND, label + " avoids long empty stretches")
	if night:
		_check(stats.peak >= 2, label + " faces a group")
		_check(not stats.attackers.is_empty(), label + " sees an attack windup")
	app._close_handcrafted()
	await process_frame
	return stats


# Start at the inn, use a real staff bolt on the first scout and keep playing
# through the whole death animation. The roster must release the freed node.
func _check_first_scout(app: Node) -> void:
	var session := Session.new("Mage")
	app._launch_handcrafted(session, app.authored_store.new_slot())
	await _frames(30)
	var journey: Node = app.authored
	var world: Node3D = journey.world
	var player: CharacterBody3D = world.player
	var manager: Node = world.patrols
	_check(world.enemies.is_empty() and manager.in_shelter(player.position), "the inn yard is safe at departure")
	session.data.hp = 8
	world.enter_home("wayfarers_rest_0")
	await _frames(630)
	_check(session.data.hp == 10 and world.enemies.is_empty(), "a quiet room allows recovery without new patrols")
	world.exit_home()
	await _frames(10)
	var goal: Vector2 = world.surface.places.river_bridge
	var scout_id := ""
	var target := Vector3.INF
	var checked_hud := false
	var saw_spawn := false
	for tick in 2000:
		if not is_instance_valid(world) or journey.world != world: break
		var point: Vector2 = world.global_map_point()
		if tick % 10 == 0:
			var route: Dictionary = world.roads.guidance(point, goal)
			if route.is_empty(): break
			target = world.surface.to_global(world.surface.road_position(route.point))
		if point.distance_to(goal) < 9.0: break
		var scout: Node3D
		for actor in world.enemies:
			if actor.travel:
				scout = actor
				break
		if scout != null and not saw_spawn:
			saw_spawn = true
			var eye: Vector3 = scout.position + Vector3.UP
			_check(scout.daytime_patrol and scout.hp == roundi(scout.combat_profile.health * 0.5)
				and scout.position.distance_to(player.position) > 23.0 and not manager.in_shelter(scout.position)
				and (not player.camera.is_position_in_frustum(eye) or not world.visible_between(player.camera.global_position, eye)),
				"a half-strength scout appears on distant, hidden ground")
		if scout != null and scout.engaged():
			Dungeons.stop()
			if not checked_hud and journey.combat_hud.visible:
				checked_hud = true
				journey._journal()
				_check(journey.overlay.find_children("*", "Label", true, false).any(
					func(label): return label.text.contains("Lose the patrol")), "the journal explains why waiting is unavailable")
				journey.dismiss_dialogue()
			scout_id = scout.id
			var offset: Vector3 = player.position - scout.position
			player.rotation.y = atan2(offset.x, offset.z)
			if player.attack_tick < 0: player.action("primary")
		else:
			Dungeons.walk(player, target)
		await physics_frame
	Dungeons.stop()
	_check(checked_hud and saw_spawn and not scout_id.is_empty(), "the first road fight shows the combat HUD")
	_check(is_instance_valid(world) and journey.world == world and manager.in_shelter(player.position)
		and world.global_map_point().distance_to(goal) < 9.0 and not world.patrol_danger(),
		"the Mage reaches Alder Bridge and breaks pursuit")
	if is_instance_valid(world):
		_check(not scout_id.is_empty() and not manager.active.has(scout_id)
			and session.patrol_health(scout_id, 28) == 0, "the corpse releases its slot while the defeat is still recorded")
		world.reset_patrols()
		_check(manager.active.is_empty() and world.enemies.is_empty(), "clearing the roster after corpse expiry is safe")
	app._close_handcrafted()
	await process_frame
