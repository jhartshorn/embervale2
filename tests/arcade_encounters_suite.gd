extends SceneTree

const Horde = preload("res://src/arcade/horde.gd")
const Arena = preload("res://src/arcade/arena.gd")
const FieldWard = preload("res://src/arcade/field_ward.gd")
const Exploration = preload("res://src/arcade/exploration.gd")
const Stage = preload("res://src/arcade/stage.gd")
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_formations()
	_check_distant_pincer()
	_check_interception()
	_check_regional_packs()
	_check_champion_schedule()
	_check_crown_phase()
	_check_stage_crowns()
	_check_stun_and_speed()
	_check_exploration()
	_check_field_ward()
	_check_potshot_deflection()
	print("ARCADE_ENCOUNTERS_RESULT ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _first_pack(elapsed: float, player: Vector2, seed := 822) -> Horde:
	var horde := Horde.new(seed)
	horde.next_champion = INF
	horde.next_spawn = 0.0
	horde.advance(0.0, elapsed, player)
	return horde


func _check_formations() -> void:
	var pincer := _first_pack(4.0 * Horde.WAVE_SECONDS, Vector2.ZERO)
	var fan := _first_pack(5.0 * Horde.WAVE_SECONDS, Vector2.ZERO)
	var file := _first_pack(8.0 * Horde.WAVE_SECONDS, Vector2.ZERO)
	_expect(pincer.mobs.size() >= 2 and fan.mobs.size() >= 2 and file.mobs.size() >= 2,
		"Each mid-run formation has at least two enemies.")
	if not failures.is_empty():
		return
	var pincers := absf(pincer.mobs[0].point.angle_to(pincer.mobs[1].point))
	var spread := absf(fan.mobs[0].point.angle_to(fan.mobs[1].point))
	var file_spacing := absf(file.mobs[0].point.angle_to(file.mobs[1].point))
	_expect(pincers > PI * 0.5 and spread > file_spacing and spread < PI * 0.5,
		"Pincers approach from two sides, and fans are wider than files.")
	var outpost := Vector2(516, -2100)
	var edge := _first_pack(4.0 * Horde.WAVE_SECONDS, outpost)
	var retry := _first_pack(4.0 * Horde.WAVE_SECONDS, outpost)
	for index in edge.mobs.size():
		var point := edge.mobs[index].point
		_expect(point.distance_to(outpost) >= 12.0 and point.distance_to(outpost) <= Horde.PACK_ENTRY_MAX + 0.01,
			"Regular packs spawn at a safe distance even far from spawn.")
		_expect(point.is_equal_approx(retry.mobs[index].point) and edge.mobs[index].kind == retry.mobs[index].kind,
			"Matching seeds and runner positions produce the same formation and enemies.")
	for index in Horde.MAX_MOBS - 3 - edge.mobs.size():
		edge.spawn(&"skull", outpost, 5)
	edge.next_spawn = 0.0
	edge.advance(0.0, 4.0 * Horde.WAVE_SECONDS, outpost)
	_expect(edge.mobs.size() == Horde.MAX_MOBS - 2, "Regular formations reserve champion slots.")


func _check_distant_pincer() -> void:
	var elapsed := 4.0 * Horde.WAVE_SECONDS
	var outpost := Vector2(516, -2100)
	for seed in 400:
		var horde := _first_pack(elapsed, outpost, seed)
		var first := horde.mobs[0].point - outpost
		var second := horde.mobs[1].point - outpost
		_expect(first.length() >= Horde.PACK_ENTRY_MIN - 0.01 and second.length() >= Horde.PACK_ENTRY_MIN - 0.01,
			"Both pincer leads retain entry clearance at the outpost on seed %d." % seed)
		_expect(first.length() <= Horde.PACK_ENTRY_MAX + 0.01
			and second.length() <= Horde.PACK_ENTRY_MAX + 0.01
			and absf(first.angle_to(second)) > 2.3,
			"The leading pincer mobs remain on distinct legal flanks at the outpost on seed %d." % seed)


func _check_interception() -> void:
	var horde := Horde.new(351)
	horde.next_champion = INF
	for index in 3:
		horde.mobs.clear()
		horde.next_spawn = 0.0
		horde.advance(0.0, 65.0 + index, Vector2.RIGHT * (index + 1) * 5.0)
	var player := Vector2(15, 0)
	_expect(horde.mobs.size() == 3 and horde.mobs[0].kind == &"goose" and horde.mobs[2].kind == &"pot",
		"A sustained run into the third wave meets both a charger and a ranged flanker.")
	if horde.mobs.size() < 3:
		return
	for mob in horde.mobs:
		var offset := mob.point - player
		_expect(offset.x > 0 and offset.y < 0 and offset.length() >= Horde.PACK_ENTRY_MIN - 0.01,
			"The whole ambush enters at a safe distance, leaving the opposite side clear.")
	var pot := horde.mobs[2]
	player += Vector2.RIGHT * 2.4
	pot.born = 1.0
	horde._move_mob(pot, player, 0.0)
	var aim := pot.facing
	_expect(pot.spit_charge == Horde.SPIT_WINDUP and aim.x > 0.0,
		"The pot predicts forward travel and gives the full warning.")
	horde._move_mob(pot, player + Vector2.DOWN * 5.0, Horde.SPIT_WINDUP)
	_expect(horde.potshots.size() == 1 and horde.potshots[0].heading.is_equal_approx(aim),
		"Sidestepping during the warning does not retarget the volley.")
	horde.next_spawn = 0.0
	horde.advance(0.0, 68.0, player + Vector2.DOWN * 5.0)
	_expect(not horde._running_straight(), "Turning breaks the pursuit pattern.")


func _check_regional_packs() -> void:
	for region in range(1, 4):
		var horde := Horde.new(351, false, region)
		var kind: StringName = [&"", &"goose", &"pot", &"skull"][region]
		for index in (5 if region == 2 else 4):
			horde.mobs.clear()
			horde.next_spawn = 0.0
			horde.advance(0.0, 20.0 + index, Vector2.ZERO)
		_expect(horde.mobs.size() == (4 if region == 3 else 2),
			"Regional packs bring an extra attacker or a larger skull swarm.")
		for mob in horde.mobs:
			_expect(mob.kind == kind, "Regional waves use their advertised enemies.")
			if region == 3:
				_expect(mob.speed > 4.4, "Cemetery swarms move faster than ordinary skulls.")
		if region == 2 and horde.mobs.size() >= 2:
			_expect(horde.mobs[0].point.dot(horde.mobs[1].point) < 0.0,
				"Fen volleys approach from opposite sides.")


func _check_champion_schedule() -> void:
	var horde := Horde.new(822)
	horde.next_spawn = INF
	var expected := [&"goose", &"pot", &"goose", &"pot", &"boss",
		&"pot", &"goose", &"pot", &"goose", &"boss"]
	for index in expected.size():
		var expected_time := (index + 1) * Horde.CHAMPION_SECONDS
		_expect(horde.next_champion_kind() == expected[index] and horde.next_champion == expected_time,
			"The upcoming champion matches minute %d on the schedule." % (index + 1))
		_expect(horde.next_crown_time() == (300.0 if index < 5 else 600.0),
			"The briefing follows the next scheduled Crown.")
		horde.advance(0.0, expected_time, Vector2.ZERO)
		_expect(horde.mobs.back().kind == expected[index] and horde.mobs.back().champion,
			"The scheduled champion actually spawns at minute %d." % (index + 1))
	_expect(horde.next_crown_time() == 900.0, "Crown scheduling continues into overtime.")


func _check_crown_phase() -> void:
	var horde := Horde.new(822)
	var boss := horde.spawn(&"boss", Vector2.ZERO, 11, true)
	boss.born = 1.0
	boss.honk_in = Horde.CROWN_HONK_RECOVERY
	boss.rush_in = Horde.CROWN_RUSH_RECOVERY
	boss.honk_charge = 0.3
	boss.hit(boss.max_hp * 0.4, Vector2.ZERO)
	_expect(not boss.enraged, "The Crown keeps the opening cadence above half health.")
	boss.hit(boss.hp - boss.max_hp * 0.5, Vector2.ZERO)
	_expect(boss.enraged and boss.honk_in == Horde.ENRAGE_HONK_DELAY
		and boss.rush_in == Horde.ENRAGED_RUSH_RECOVERY and boss.honk_charge == 0.3,
		"The halfway transition brings the next honk forward and preserves an honk already winding up.")
	boss.honk_charge = 0.0
	horde._tick_honk(boss, 16.0, Horde.ENRAGE_HONK_DELAY * 0.5)
	_expect(boss.honk_charge == 0.0, "The first enraged honk still waits for the remaining recovery.")
	horde._tick_honk(boss, 16.0, Horde.ENRAGE_HONK_DELAY * 0.5)
	_expect(boss.honk_charge == Horde.HONK_WINDUP and boss.honk_in == Horde.ENRAGED_HONK_RECOVERY,
		"Enraged honks keep their full warning duration and return to normal enraged recovery.")
	boss.honk_charge = 0.0
	boss.rush_in = 0.0
	horde._move_mob(boss, Vector2.DOWN * 4.0, 0.0)
	_expect(boss.phase == Horde.CROWNED_RUSH_SECONDS and boss.rush_in == Horde.ENRAGED_RUSH_RECOVERY,
		"Enraged rushes keep the full warning duration.")
	boss = horde.spawn(&"boss", Vector2.ZERO, 11, true)
	boss.phase = 0.2
	boss.honk_in = 0.1
	boss.hit(boss.max_hp * 0.6, Vector2.ZERO)
	_expect(boss.enraged and boss.phase == 0.2 and boss.honk_in == 0.1,
		"The halfway transition preserves a rush in flight and never delays a sooner honk.")
	var goose := horde.spawn(&"goose", Vector2.ZERO, 11, true)
	goose.hit(goose.max_hp * 0.75, Vector2.ZERO)
	_expect(not goose.enraged, "Regular champions keep their original moves.")
	var defeated := horde.spawn(&"boss", Vector2.ZERO, 11, true)
	defeated.hit(defeated.max_hp, Vector2.ZERO)
	_expect(not defeated.enraged and defeated.hp == 0.0, "A lethal hit resolves without a phase gate.")


func _check_stage_crowns() -> void:
	var stage := Stage.new()
	root.add_child(stage)
	stage.configure(0.0, true)
	var player := Vector2.DOWN * 8.0
	for region in range(1, 4):
		var horde := Horde.new(42, false, region)
		horde.next_spawn = INF
		horde.next_champion = INF
		var boss := horde.spawn(&"boss", Vector2.ZERO, 11, true)
		boss.born = 1.0
		boss.command_in = 0.0
		var old := horde.spawn(&"pot", Vector2.LEFT * 8.0, 8)
		old.hp = 0.0
		horde.record_defeat(old)
		horde.mobs.erase(old)
		horde.advance(0.0, 301.0, player)
		var windup := boss.command_duration
		_expect(boss.command_left == windup and windup >= 0.8 and boss.crown == region,
			"Each regional Crown announces its move before the attack.")
		var facing := boss.facing
		var dodge := player + Vector2.RIGHT * 4.0
		horde._move_mob(boss, dodge, windup * 0.5)
		stage.sync(horde.mobs, [], player, Vector2.UP, 302.0, 1.0 / 60.0,
			false, false, true, {}, horde.potshots, horde)
		var visual := stage.champion_visuals[boss]
		_expect(visual.regalia != null and visual.regalia.get_child_count() >= 1,
			Horde.crown_name(region) + " has visible regional regalia.")
		_expect(horde.mobs.size() == 1 and horde.potshots.is_empty() and boss.facing == facing,
			"A sidestep cannot redirect a command after its tell.")
		boss.hit(boss.max_hp * 0.55, Vector2.ZERO)
		_expect(boss.enraged and boss.command_left == windup * 0.5,
			"The second phase preserves the attack in progress.")
		horde._move_mob(boss, dodge, windup * 0.5)
		_expect(boss.command_issued and boss.command_count == 1, "The command resolves once at the announced time.")
		match region:
			1:
				_expect(horde.mobs.size() == 6 and horde.ground_speed(boss.point) == 0.60
					and horde.ground_speed(player) == 1.0, "The Queen leaves a local jam trail and summons five geese when enraged.")
				for goose: Horde.Mob in horde.mobs.slice(1):
					_expect(goose.royal_charge and goose.is_winding_up() and goose.facing == facing,
						"The royal flock warns before a coordinated charge.")
				horde.mobs.clear()
				horde.advance(Horde.JAM_SECONDS, 307.0, player)
				_expect(horde.jam.is_empty() and horde.ground_speed(Vector2.ZERO) == 1.0, "Jam expires on the game clock.")
			2:
				_expect(horde.potshots.size() == Horde.VOLLEY_SPOKES and horde.potshots[0].heading.is_equal_approx(facing),
					"The first spoke follows the original aim.")
				var next_angle := horde.potshots[0].heading.rotated(PI / Horde.VOLLEY_SPOKES)
				horde._move_mob(boss, dodge, windup)
				_expect(horde.potshots[Horde.VOLLEY_SPOKES].heading.is_equal_approx(next_angle),
					"Another full windup turns the second volley into the first one's gaps.")
				horde._move_mob(boss, dodge, windup)
				_expect(horde.mobs.size() == 3 and horde.mobs[1].mini and horde.mobs[2].mini,
					"The cauldron releases two miniature pots as the volley ends.")
			3:
				_expect(horde.mobs.size() == 13 and horde.mobs[1].kind == old.kind
					and horde.mobs[1].point == old.point, "A defeated enemy rises at its grave beside an expanding skeleton ring.")
				var revived := horde.mobs[1]
				horde.record_defeat(revived)
				_expect(horde._graves.is_empty(), "A raised enemy cannot be resurrected repeatedly.")
				var skull := horde.mobs.back() as Horde.Mob
				var start := skull.point.length()
				skull.born = 1.0
				horde._move_mob(skull, player, 0.25)
				_expect(skull.march > 0.0 and skull.point.length() > start, "Skeletons march outwards before pursuit.")
		boss.point = Vector2.ONE * 99
		if not horde.mobs.has(boss):
			horde.mobs.append(boss)
		boss.command_left = 0.25
		horde._trim_trail(player)
		_expect(boss.command_left == 0.0, "Distant bosses never cut ahead with a charged command.")
	stage.free()


func _check_stun_and_speed() -> void:
	var horde := Horde.new(42)
	horde.speed_factor = 1.25
	var goose := horde.spawn(&"goose", Vector2.ZERO, 1)
	goose.phase = Horde.GOOSE_RUSH_SECONDS
	goose.born = 1.0
	var travel := goose.rush_warning_distance(1.0 / 60.0)
	while goose.phase > 0.0:
		horde._move_mob(goose, Vector2.DOWN * 8.0, 1.0 / 60.0)
	_expect(is_equal_approx(goose.point.y, travel), "Accelerated geese stop at the telegraphed endpoint.")
	goose.phase = 0.3
	goose.stun_for(1.0)
	var origin := goose.point
	horde._move_mob(goose, Vector2.ZERO, 0.5)
	_expect(goose.point == origin and goose.phase == 0.0 and horde.contact_damage(origin) == 0,
		"Stunned regular enemies lose their charge and cannot harm the player.")
	horde._move_mob(goose, Vector2.ZERO, 0.5)
	_expect(horde.contact_damage(origin) == goose.damage, "Contact returns when the stun ends.")


func _check_exploration() -> void:
	var far := Vector2(2011, -1421)
	for region in 4:
		var arena := Arena.new()
		arena.configure(89, region)
		var atlas := Exploration.new(89, region)
		arena.show_sites(atlas.sites)
		var first := atlas.nearest(Vector2.ZERO)
		_expect(first.kind == "star" and first.point.length() < 18 and not arena.has_node("TerrainCircles"),
			"The opening shrine grants an upgrade and replaces the terrain circles.")
		_expect(atlas.collect(first.point) == first and atlas.collect(first.point).is_empty(),
			"Collecting a shrine twice cannot duplicate its reward.")
		var home := atlas.sites.duplicate(true)
		for step in 120:
			var player := far * step / 119.0
			arena.follow(player)
			if atlas.follow(player):
				arena.show_sites(atlas.sites)
		var retry := Exploration.new(89, region)
		retry.follow(far)
		_expect(atlas.sites == retry.sites and atlas.sites.size() == 25 and arena._sites.size() == 25
			and arena._ground.position.distance_to(Vector3(far.x, 0, far.y)) < 30,
			"Travel keeps the local terrain populated with the same seeded landmarks.")
		atlas.follow(Vector2.ZERO)
		_expect(atlas.sites == home and atlas.collect(first.point).is_empty(),
			"Leaving the area and returning restores only unclaimed shrines.")
		arena.free()
	var horde := Horde.new(82, true)
	var old := horde.spawn(&"skull", Vector2.ZERO, 1)
	var boss := horde.spawn(&"boss", Vector2.ZERO, 11, true)
	boss.hit(boss.max_hp * 0.7, Vector2.ZERO)
	boss.honk_hit = true
	boss.phase = 0.2
	var remaining := boss.hp
	horde.advance(0.0, 44.2, far)
	_expect(old not in horde.mobs and boss in horde.mobs and boss.hp == remaining and boss.enraged
		and boss.point.distance_to(far) > 12 and boss.point.distance_to(far) < 20
		and not boss.honk_hit and boss.born == 0 and boss.phase == 0, "Retire stragglers and safely reintroduce the wounded Crown.")
	var clear := far + horde.lane_direction.orthogonal() * 5.0
	horde.advance(0.0, 46.6, clear)
	_expect(horde.lane_origin == far and horde.contact_damage(far) == Horde.CROSSFIRE_DAMAGE
		and horde.contact_damage(clear) == 0, "Crossfire stays on the announced line during travel.")


func _check_field_ward() -> void:
	var ward := FieldWard.new(351, Vector2(300, -300))
	_expect(ward.point == FieldWard.new(351, Vector2(300, -300)).point
		and is_equal_approx(ward.point.distance_to(Vector2(300, -300)), 18.0),
		"The ward starts at a repeatable, reachable interior point.")
	_expect(not ward.advance(1.0, 149.5, ward.point) and ward.prompt(149.5).is_empty(),
		"The ward is inactive before the promised start.")
	_expect(not ward.advance(1.0, 150.5, ward.point) and is_equal_approx(ward.held, 0.5),
		"Only the portion of a tick after opening counts.")
	var outside := ward.point + Vector2.UP * (FieldWard.RADIUS + 16.9)
	_expect(ward.prompt(150.5) == "Hold ward 0/8 s · +3 tickets · 45\u00a0s\u00a0left"
		and ward.reachable(150.5, outside, 5.8) and not ward.reachable(150.5, Vector2.ZERO, 5.8)
		and not ward.reachable(187.0, outside, 5.8),
		"The compact ward shows approach, progress and remaining time.")
	ward.advance(3.0, 153.5, ward.point)
	ward.advance(1.0, 154.5, Vector2.ZERO)
	ward.advance(0.0, 154.5, ward.point)
	_expect(is_equal_approx(ward.held, 3.5) and ward.prompt(154.5) == "Hold ward 3/8 s · +3 tickets · 41\u00a0s\u00a0left",
		"Leaving and freezing the run preserve exact time held behind the whole-second prompt.")
	_expect(ward.advance(4.5, 159.0, ward.point)
		and not ward.advance(1.0, 160.0, ward.point)
		and ward.prompt(160.0).is_empty(), "Eight cumulative seconds complete and hide the ward once.")
	var missed := FieldWard.new(351, Vector2(300, -300))
	_expect(not missed.advance(1.0, 195.5, missed.point) and is_equal_approx(missed.held, 0.5)
		and not missed.advance(8.0, 203.5, missed.point) and missed.prompt(203.5).is_empty(),
		"The ward cannot charge after the window closes.")


func _check_potshot_deflection() -> void:
	var horde := Horde.new(822)
	var later := Horde.Potshot.new()
	later.point = Vector2(5.0, 0)
	later.damage = 10
	var crossing := Horde.Potshot.new()
	crossing.previous_point = Vector2(3.0, -2.0)
	crossing.point = Vector2(3.0, 2.0)
	var clear := Horde.Potshot.new()
	clear.point = Vector2(3.0, 0.8)
	horde.potshots.assign([later, crossing, clear])
	var impact := horde.deflect_potshot(Vector2.ZERO, Vector2(6.0, 0.0))
	_expect(impact.is_finite() and is_equal_approx(impact.x, 3.0) and impact.y < 0.0
		and not horde.potshots.has(crossing) and horde.potshots.has(later) and horde.potshots.has(clear),
		"A dash sweep removes only the earliest crossing, even when its endpoints miss.")
	_expect(horde.contact_damage(later.point) == later.damage and horde.last_impact_source == &"potshot",
		"The remaining shot can still hit.")
	_expect(horde.deflect_potshot(Vector2.ZERO, Vector2(6.0, 0.0)) == Vector2.INF and horde.potshots.has(clear),
		"Passing outside the shot's hit radius leaves it intact.")
