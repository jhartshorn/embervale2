extends SceneTree

const Arcade = preload("res://src/arcade/run.gd")
const Router = preload("res://src/input/router.gd")
const CompanionVisual = preload("res://src/arcade/companion_visual.gd")
const Profile = preload("res://src/arcade/profile.gd")
const Progression = preload("res://src/arcade/progression.gd")

class BlockedProfile extends Profile:
	var blocked := false

	func _replace_profile(temporary: String) -> Error:
		if blocked:
			return ERR_CANT_CREATE
		return super._replace_profile(temporary)


var scratch := OS.get_cache_dir().path_join("embervale-survival-%s" % Crypto.new().generate_random_bytes(8).hex_encode())
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DirAccess.make_dir_recursive_absolute(scratch) != OK:
		printerr("Could not create the isolated Survival profile directory.")
		quit(1)
		return
	_stage_path()
	_talents()
	_setup_codes()
	_migration()
	_companions()
	for file in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	DirAccess.remove_absolute(scratch)
	print("ARCADE_PROGRESSION_RESULT ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)
		printerr("FAIL: ", description)


func _stage_path() -> void:
	var path := scratch.path_join("stages.json")
	var profile := BlockedProfile.new(path)
	var snapshot := profile.snapshot()
	_check(snapshot.stage == 0 and snapshot.stages.size() == 4 and snapshot.stages[0].selected
		and snapshot.next_goal == snapshot.stages[1].requirement and not profile.select_stage(1)
		and not profile.select_stage(-1) and not profile.select_stage(4), "Only the Commons is open initially")
	_check(Progression.run_goal(snapshot, 0, 61, 0, false) == snapshot.next_goal
		and Progression.run_goal(snapshot, 0, 62, 1, false).contains("The Jam Orchard secured")
		and Progression.run_goal(snapshot, 2, 331, 5, true).contains("Play The Turnip Commons"),
		"Pause marks the first champion goal met and cannot promise a stage skip on a shared run")
	var commons := profile.run_setup(81, Profile.STANDARD)
	var secret := {"secret": true}
	profile.finish_run(180.0, 200, 0, 0, commons)
	_check(not profile.select_stage(1), "Surviving alone does not clear the Commons")
	profile.blocked = true
	var wallet := profile.tickets
	_check(profile.finish_run(73.0, 50, 1, 0, commons, 0, secret) == -1 and profile.settled_unlocks.is_empty()
		and profile.tickets == wallet and not profile.snapshot().stages[1].unlocked
		and Profile.new(path).snapshot().stages[0].secret.is_empty(), "A failed settlement grants no unlocks")
	profile.blocked = false
	_check(profile.finish_run(73.0, 50, 1, 0, commons, 0, secret) == 3 and profile.settled_unlocks.size() == 1
		and profile.tickets == wallet + 3 and profile.snapshot().stages[0].secret == Progression.STAGES[0].secret,
		"The retry banks tickets, the relic and the Orchard together")
	snapshot = profile.snapshot()
	_check(snapshot.next_goal.contains("Select The Jam Orchard")
		and Progression.run_goal(snapshot, 0, 180, 2, false).contains("Play The Jam Orchard")
		and profile.select_stage(1), "The lobby and repeated Commons runs point to the new stage")
	snapshot = profile.snapshot()
	_check(Progression.run_goal(snapshot, 1, 179.99, 2, false) == snapshot.next_goal
		and Progression.run_goal(snapshot, 1, 180, 2, false).contains("The Soup Fen secured"),
		"The Orchard goal updates at the same threshold as settlement")
	profile.finish_run(325.0, 900, 5, 0, commons, 0, {"crown_time": 315.0, "secret": true})
	_check(profile.settled_unlocks.is_empty() and not profile.select_stage(2), "Another Commons clear cannot skip a stage")
	var orchard := Profile.new(path).run_setup(81, Profile.STANDARD)
	profile.finish_run(179.99, 200, 2, 0, orchard, 0, secret)
	_check(orchard.stage == 1 and not profile.select_stage(2), "An early Orchard exit misses the 3:00 gate")
	profile.finish_run(180.0, 200, 2, 0, orchard)
	_check(profile.select_stage(2) and profile.seed_record(orchard).runs == 2
		and profile.seed_record(commons).runs == 3, "The Fen opens at 3:00 and same-seed stage records stay separate")
	var fen := profile.run_setup(81, Profile.RELAXED)
	_check(Progression.run_goal(profile.snapshot(), 2, 310, 4, false) == Progression.stage_goal(2)
		and Progression.run_goal(profile.snapshot(), 2, 310, 5, true).contains("The Unlicensed Cemetery secured"),
		"Pause tracks a Fen Crown win separately from elapsed time")
	profile.finish_run(305.0, 400, 4, 0, fen, 0, {"crown_time": 306.0})
	_check(not profile.select_stage(3), "Reaching the Crown is not a win")
	profile.finish_run(330.0, 650, 5, 0, fen, 0, {"crown_time": 326.0, "secret": true})
	_check(profile.select_stage(3), "Defeating the Fen Crown on Relaxed opens the Cemetery")
	var cemetery := profile.run_setup(81, Profile.STANDARD)
	_check(Progression.run_goal(profile.snapshot(), 3, 315, 5, true).contains("Cemetery Crown secured"),
		"The final Crown goal reports completion without another unlock")
	profile.finish_run(335.0, 750, 5, 0, cemetery, 0, {"crown_time": 313.0})
	snapshot = Profile.new(path).snapshot()
	_check(snapshot.stages[3].completed and snapshot.next_goal.contains("3/4") and profile.settled_unlocks.size() == 1,
		"The Cemetery Crown persists and points to missing relics")
	profile.finish_run(335.0, 750, 5, 0, cemetery, 0, {"crown_time": 313.0, "secret": true})
	_check(profile.settled_unlocks.is_empty() and Profile.new(path).snapshot().next_goal.contains("All secrets found"),
		"Finishing the collection counts each stage once")


func _talents() -> void:
	var path := scratch.path_join("talents.json")
	var profile := BlockedProfile.new(path)
	_check(profile.run_tickets(15, 9, 0, 0) == 0 and profile.run_tickets(15, 10, 0, 0) == 1
		and profile.run_tickets(40, 10, 0, 0) == 1 and profile.run_tickets(15, 10, 0, 1) == 1,
		"The opening KO award fills a zero payout without stacking")
	_check(not profile.buy_talent("heart") and not profile.buy_talent("bad_id"), "Invalid or unaffordable purchases fail")
	profile.finish_run(15, 10, 0, 0)
	profile.finish_run(0, 0, 0, 503)
	var original := profile.run_setup(88, Profile.STANDARD)
	var second := Profile.new(path)
	profile.blocked = true
	_check(not profile.buy_talent("heart") and profile.run_setup(88, Profile.STANDARD) == original
		and profile.tickets == 504, "A failed purchase grants no rank and spends nothing")
	profile.blocked = false
	for id: String in ["heart", "might", "reach"]:
		for cost in [4, 12, 24, 48, 80]:
			var before := profile.tickets
			_check(profile.buy_talent(id) and profile.tickets == before - cost, "Buy %s for %d" % [id, cost])
			if id == "heart" and cost == 4:
				_check(not second.buy_talent(id) and second.tickets == profile.tickets and not second.error.is_empty(),
					"A stale menu cannot silently buy a more expensive rank")
		_check(not profile.buy_talent(id), "Cap %s at rank five" % id)
	var saved := Profile.new(path)
	var boosted := saved.run_setup(88, Profile.STANDARD)
	_check(saved.tickets == 0 and boosted.talents == {"heart": 5, "might": 5, "reach": 5}
		and original.talents == Progression.NO_TALENTS
		and Progression.talent_summary(boosted.talents) == "+40 HP · +20% damage · +2.0 m pickup",
		"Saved ranks match their advertised bonuses and leave old setups unchanged")
	saved.finish_run(120, 70, 0, 0, original)
	saved.finish_run(85, 50, 0, 0, boosted)
	_check(saved.seed_record(original).runs == 1 and saved.seed_record(boosted).best_time == 85.0,
		"Different boosts create independent records")


func _setup_codes() -> void:
	var profile := Profile.new(scratch.path_join("shared.json"))
	var shared := profile.run_setup(Profile.MAX_SEED, Profile.CROSSFIRE)
	shared.stage = 2
	shared.talents = {"heart": 5, "might": 3, "reach": 1}
	var daily := Profile.daily_setup("2028-02-29")
	for setup: Dictionary in [daily, shared]:
		var code := Profile.setup_code(setup)
		_check(not code.is_empty() and code.length() <= 34 and Profile.decode_setup_code(code).setup == setup,
			"Shared stage and talent ranks round trip for " + setup.challenge)
	_check(daily.talents == Progression.NO_TALENTS, "The Daily Trial excludes purchased bonuses")
	daily.talents.heart = 1
	_check(not Profile.can_retry(daily), "Daily setups reject injected boosts")
	profile.finish_run(340.0, 730, 5, 0, shared, 0, {"crown_time": 315.0, "secret": true})
	_check(not profile.select_stage(1) and not profile.snapshot().stages[2].secret.is_empty()
		and profile.run_setup(0, Profile.STANDARD).talents == Progression.NO_TALENTS,
		"A shared run records a discovery without granting its loadout or skipping stage goals")
	for invalid in ["4000", "0600", "005F", "9999"]:
		var body := "EV%d-N00F%s-00000000" % [Profile.RULES_VERSION, invalid]
		var code := body + "-" + body.sha256_text().left(6).to_upper()
		_check(Profile.decode_setup_code(code).setup.is_empty(), "Reject out-of-range setup fields " + invalid)
	shared.talents.heart = 1.5
	_check(not Profile.can_retry(shared), "Partial ranks cannot be replayed")


func _migration() -> void:
	var path := scratch.path_join("old.json")
	var old := {"seed": 193, "challenge": "standard", "starter": "lantern",
		"pool": ["bell", "cheese", "lantern", "turnip"], "rules": 3}
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 4, "tickets": 13, "runs": 5, "unlocked": ["lantern", "cheese"],
		"starter": "cheese", "medals": ["first_crown"], "seed_records": [{"setup": old, "runs": 3}]}))
	file.close()
	var profile := Profile.new(path)
	_check(profile.buy_talent("reach"), "A pre-expansion wallet funds the first rank")
	profile = Profile.new(path)
	_check(profile.starter == "cheese" and profile.tickets == 9 and profile.medals()[0].earned
		and profile.seed_record(old).runs == 3 and not Profile.can_retry(old) and not profile.select_stage(1),
		"Migration keeps old records, medals and gear without inferring new stage clears")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": Profile.VERSION, "stage": 3, "clears": 0,
		"talents": {"heart": "5", "might": 6, "reach": 1}, "secrets": [2, 2, 8, "3"]}))
	file.close()
	profile = Profile.new(path)
	var setup := profile.run_setup(10, Profile.STANDARD)
	_check(setup.stage == 0 and setup.talents == {"heart": 0, "might": 0, "reach": 1}
		and profile.snapshot().stages[3].secret.is_empty(), "Ignore malformed fields and keep valid ranks")


func _companions() -> void:
	var path := scratch.path_join("flock.json")
	var game := Arcade.new()
	game.configure(Router.new(), {"volume": 0.0}, path)
	root.add_child(game)
	game.set_physics_process(false)
	var forms: Array = Arcade.Exploration.FORMS.keys()
	_check(forms == Profile.GOOSE_FORMS, "The collection recognises every shrine form")
	for index in forms.size():
		var form: String = forms[index]
		game.start_run(559)
		var hunt := game.exploration
		_check(not hunt.hatched and hunt.form.is_empty() and hunt.progress().contains("0/3"),
			"Every retry starts with egg progress and no powers")
		var center := Vector2.ZERO
		for i in hunt.required + 1 + Arcade.Exploration.TRAINING_SHRINES:
			center = hunt.nearest(center, true).point
			hunt.follow(center)
			hunt.collect(center)
			if i == hunt.required:
				_check(hunt.rank == 1 and hunt.progress().contains("0/8"), "The egg starts a new growth counter")
		_check(hunt.choosing() and hunt.rank == 2 and hunt.progress().contains("Choose")
			and hunt.hunt().contains("+50%"), "A grown gosling offers the four shrine choices")
		var shrines := hunt.sites.filter(func(site): return site.has("form"))
		_check(shrines.size() == 4, "All four forms are available together")
		game.arena.show_sites(hunt.sites)
		hunt.follow(center + Vector2(1000, -1000))
		_check(hunt.nearest(center + Vector2(1000, -1000), true).has("form"),
			"Leaving the field retains a bearing back to the choice")
		hunt.follow(center)
		var before := hunt.count
		var altar: Vector2 = center + Arcade.Exploration.FORMS[form].direction * 9.0
		_check(hunt.collect(altar).get("form") == form and hunt.form == form and not hunt.choosing(),
			"Walking to the chosen shrine commits to " + form)
		for shrine in shrines:
			_check(hunt.collect(shrine.point).is_empty(), "No duplicate choice or second form")
		_check(hunt.count == before and hunt.hunt().contains(Arcade.Exploration.FORMS[form].description),
			"The form is explained in Pause and grants no free shrine progress")
		var portrait := CompanionVisual.portrait(form)
		_check(portrait.get_child(0).own_world_3d and portrait.accessibility_name.contains("Goose"),
			"The collection portrait has an isolated world and a name")
		portrait.free()
		game.stage.gosling = Vector2.ZERO
		_check_power(game, form)
		game._finish("You cashed out")
		var collected: Array = Profile.new(path).snapshot().forms
		_check(collected.size() == index + 1 and form in collected, "The form is banked on settlement")
	game.free()


func _check_power(game: Arcade, form: String) -> void:
	var power := game.exploration.power
	match form:
		"war":
			var front := game.horde.spawn(&"pot", Vector2(3, 0), 11)
			var back := game.horde.spawn(&"pot", Vector2(8, 0), 11)
			var side := game.horde.spawn(&"pot", Vector2(6, 4), 11)
			for mob in game.horde.mobs:
				mob.born = 1.0
			for i in 45:
				game.stage.gosling = Vector2.ZERO
				power.tick(game, 1.0 / 60.0)
			_check(is_equal_approx(front.max_hp - front.hp, 58.0) and is_equal_approx(back.max_hp - back.hp, 58.0)
				and side.hp == side.max_hp and game.stage.gosling == Vector2.ZERO,
				"The War Goose strikes a line once each and returns")
		"guardian":
			for x in [1.0, 2.0]:
				var shot := Arcade.Horde.Potshot.new()
				shot.point = Vector2(x, 0)
				shot.heading = Vector2.LEFT
				game.horde.potshots.append(shot)
			_check(power.tick(game, 0.1) == &"guardian" and power.tick(game, 0.1) == &""
				and game.invulnerable > 0 and game.horde.potshots.size() == 1 and game.horde.potshots[0].point.x == 2,
				"The Guardian Goose blocks the nearest incoming shot and protects the mage while recharging")
		"treasure":
			var loot := Arcade.Pickup.new(&"ticket", Vector2(17, 0), 1)
			var crown := Arcade.Pickup.new(&"cache", Vector2(12, 0), 5)
			crown.invitation = true
			game._add_drop(loot)
			game._add_drop(crown)
			_check(power.tick(game, 0.1) == &"treasure" and loot.attracted and not crown.attracted,
				"The Treasure Goose draws in distant loot without forcing the Crown decision")
			game.exploration.count += 4
			power.tick(game, 0.1)
			power.tick(game, 0.1)
			_check(game.drops.size() == 3 and game.drops.back().kind == &"cache" and game.drops.back().attracted,
				"Four more shrines dig up exactly one extra cache")
		"storm":
			var lone := game.horde.spawn(&"pot", Vector2(1, 0), 11)
			lone.born = 1.0
			_check(power.tick(game, 0.1) == &"", "Storm Goose waits for a pack")
			for i in 8:
				game.horde.spawn(&"pot", Vector2(8, i * 0.2), 11).born = 1.0
			_check(power.tick(game, 0.3) == &"storm" and lone.hp == lone.max_hp
				and game.horde.mobs.filter(func(mob): return mob.hp < mob.max_hp).size() == 6,
				"Storm Goose selects a group rather than the nearest lone target and hits at most six")
