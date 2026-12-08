extends SceneTree
# Run with Godot --headless --path . --script res://tests/arcade_pacing_suite.gd.
# These steering policies play the live clock, spells, drops and champions.
# They isolate balance from menu focus and device timing, which arcade_suite covers.

const Arcade = preload("res://src/arcade/run.gd")
const Profile = preload("res://src/arcade/profile.gd")
const Router = preload("res://src/input/router.gd")
const DELTA := 1.0 / 60.0
const OVERTIME_TARGET := 370.0
const SCENARIOS := [
	{"seed": 193, "challenge": Profile.STANDARD, "starter": "lantern",
		"evolution": "focused_bolt", "cash_out": true},
	{"seed": 351, "challenge": Profile.CROSSFIRE, "starter": "lantern",
		"evolution": "wide_sweep", "cash_out": false},
	{"seed": 1207, "challenge": Profile.CROSSFIRE, "starter": "cheese",
		"evolution": "focused_bolt", "cash_out": false},
]
const DRAFT_PRIORITY := ["bell", "turnip", "lantern", "magnet", "cheese", "seconds", "gravy", "boots"]

var scratch := OS.get_cache_dir().path_join("embervale-arcade-pacing-%s" % Crypto.new().generate_random_bytes(8).hex_encode())
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DirAccess.make_dir_recursive_absolute(scratch) != OK:
		printerr("Could not create an isolated Arcade pacing directory.")
		quit(1)
		return
	for scenario: Dictionary in SCENARIOS:
		await _play(scenario)
	for file in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	DirAccess.remove_absolute(scratch)
	print("ARCADE_PACING_RESULT ", JSON.stringify({"runs": SCENARIOS.size(), "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _play(scenario: Dictionary) -> void:
	var profile_path := scratch.path_join("%s.json" % scenario.seed)
	# Exercise the alternate starter as a pre-existing, purchased loadout.
	if scenario.starter != "lantern":
		var file := FileAccess.open(profile_path, FileAccess.WRITE)
		if file == null:
			failures.append("Could not write alternate starter fixture.")
			return
		file.store_string(JSON.stringify({"version": 1, "unlocked": ["lantern", scenario.starter],
			"starter": scenario.starter}))
		file.close()
	var game := Arcade.new()
	game.configure(Router.new(), {"volume": 0.0, "bob": 0.0}, profile_path)
	root.add_child(game)
	game.start_run(scenario.seed, scenario.challenge)
	game.set_process(false)
	game.set_physics_process(false)
	var first_draft := -1.0
	var first_damage := -1.0
	var crown_at := -1.0
	var crown_cache_at := -1.0
	var evolution_at := -1.0
	var priorities: Array = DRAFT_PRIORITY if scenario.evolution == "focused_bolt" 		else ["bell", "cheese", "turnip", "magnet", "lantern", "seconds", "gravy", "boots"]
	var remaining_steps := ceili(OVERTIME_TARGET / DELTA) + 250
	while remaining_steps > 0 and game.state != "results":
		if game.state == "run" and game.elapsed >= OVERTIME_TARGET:
			break
		remaining_steps -= 1
		match game.state:
			"upgrade":
				if first_draft < 0.0:
					first_draft = game.elapsed
				var offers := game.rewards.choices()
				var chosen: String = _pick(offers, priorities, scenario.evolution)
				game._choose_upgrade(chosen)
				if chosen == scenario.evolution:
					evolution_at = game.elapsed
			"cashout":
				crown_cache_at = game.elapsed
				game.hud.action_requested.emit("end_run" if scenario.cash_out else "continue_run", null)
			"run":
				var heading := _steer(game, scenario.evolution == "wide_sweep")
				var hp := game.health
				game.step(DELTA, heading)
				if game.health < hp and first_damage < 0.0:
					first_damage = game.elapsed
				if game.boss_defeated and crown_at < 0.0:
					crown_at = game.elapsed
			_:
				failures.append("Unexpected state %s on seed %s." % [game.state, scenario.seed])
				break
	if game.state == "run":
		game._pause()
		game.hud.action_requested.emit("end_run", null)

	var saved := Profile.new(profile_path)
	var banked := saved.seed_record(game.run_setup)
	var proof := {"seed": scenario.seed, "challenge": scenario.challenge, "starter": game.run_setup.starter,
		"first_draft": _seconds(first_draft), "first_damage": _seconds(first_damage),
		"crown_defeated": _seconds(crown_at), "crown_cache_collected": _seconds(crown_cache_at),
		"evolution": game.rewards.evolution, "evolved_spell": game.rewards.evolved_spell,
		"evolution_at": _seconds(evolution_at), "bank_at": _seconds(game.elapsed),
		"kills": game.kills, "health": game.health, "tickets": saved.tickets}
	print("ARCADE_PACING_RUN ", JSON.stringify(proof))
	_expect(remaining_steps > 0, "complete within the simulation budget", scenario)
	_expect(first_draft > 0.0 and first_draft < 45.0, "early draft", scenario)
	_expect(crown_at >= 300.0 and crown_cache_at >= crown_at, "real Crown defeat and cash-out cache", scenario)
	_expect(evolution_at >= first_draft and evolution_at < crown_at, "evolution chosen before the Crown", scenario)
	_expect(game.state == "results" and game.result_reason == "You cashed out" and banked.get("runs") == 1
		and saved.tickets > 0 and saved.runs == 1, "settle rewards and matching setup once", scenario)
	_expect(not scenario.cash_out or is_equal_approx(game.elapsed, crown_cache_at), "cash out at the Crown", scenario)
	_expect(scenario.cash_out or game.elapsed >= OVERTIME_TARGET, "finish the overtime sample alive", scenario)
	game.queue_free()
	await process_frame


func _pick(offers: Array[Dictionary], priorities: Array, evolution: String) -> String:
	var chosen: String = offers[0].id
	if offers[0].has("evolves"):
		return evolution
	for offer: Dictionary in offers:
		if priorities.find(offer.id) < priorities.find(chosen):
			chosen = offer.id
	return chosen


func _steer(game: Arcade, close_range: bool) -> Vector2:
	var discomfort := 6.7 if close_range else 8.0
	var avoidance := Vector2.ZERO
	var dash := false
	for mob: Arcade.Horde.Mob in game.horde.mobs:
		var offset := game.player - mob.point
		var distance := offset.length()
		if distance < discomfort:
			var danger := 2.0 if mob.champion else 1.0
			avoidance += offset.normalized() * pow((discomfort - distance) / discomfort, 3.0) * danger
			dash = dash or distance < 2.65
	for shot: Arcade.Horde.Potshot in game.horde.potshots:
		var offset := game.player - shot.point
		var distance := offset.length()
		if distance < 5.0:
			avoidance += offset.normalized() * pow((5.0 - distance) / 5.0, 3.0) * 2.0
	var goal := game.player.direction_to(Vector2.ZERO) * 0.24
	var best_pickup := -1.0
	for drop: Arcade.Pickup in game.drops:
		var offset := drop.point - game.player
		var value := 2.0 if drop.kind == &"xp" else 3.0
		if drop.kind == &"cache" or (drop.kind == &"feast" and game.health < game.rewards.max_health() - 15):
			value = 8.0
		var interest := value / maxf(1.0, offset.length())
		if interest > best_pickup:
			best_pickup = interest
			goal = offset.normalized() * 0.78
	if game.horde.lane_phase != Arcade.Horde.CrossfirePhase.OFF:
		var normal := game.horde.lane_direction.orthogonal()
		var distance := game.player.dot(normal)
		if absf(distance) < Arcade.Horde.CROSSFIRE_HALF_WIDTH + 1.2:
			avoidance += normal * (-2.0 if distance < 0.0 else 2.0)
	var heading := (goal + avoidance).limit_length()
	if dash:
		game._dash(heading)
	return heading


func _expect(condition: bool, result: String, scenario: Dictionary) -> void:
	if not condition:
		failures.append("%s %s · %s" % [scenario.challenge, scenario.seed, result])


func _seconds(value: float) -> float:
	return snappedf(value, 0.1)
