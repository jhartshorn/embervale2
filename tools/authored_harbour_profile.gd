extends "res://tools/authored_living_profile.gd"
## Use the same foreground timer as the valley profile. Check the quay
## before the signal quest, then the full fleet through the live spyglass.

func _tour(journey: Node) -> void:
	journey.session.enter_area("surface", "tidewatch")
	journey.session.quest.stage = Quest.TIDEWATCH
	journey.session.valley_ticks = 480 * 60
	journey._mount_world()
	await _frames(60)
	var world: Node3D = journey.world
	var surface: Node3D = world.surface
	_place_player(world.player, surface.to_global(surface.ground(Vector2(659, 130), 0.3)), 0)
	await _frames(45)
	await _sample("fish_market")
	_place_player(world.player, surface.to_global(Vector3(667, 1.55, 154)), 0)
	await _frames(45)
	await _sample("tidewatch_quay")
	_place_player(world.player, surface.to_global(Vector3(667, 1.55, 162)), 0)
	await _frames(30)
	journey.session.coast_story = CoastStory.COMPLETE
	world.update_quest()
	journey.interact()
	if not _check(journey._watching_fleet(), "live spyglass view"): return
	for period in [[510, "day"], [1205, "night"]]:
		journey.session.valley_ticks = period[0] * 60
		await _frames(45)
		await _sample("fleet_" + period[1])
	journey.interact()
