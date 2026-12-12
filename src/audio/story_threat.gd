extends RefCounted


static func current(journey: Node) -> String:
	if not is_instance_valid(journey) or not is_instance_valid(journey.world): return ""
	var world: Node3D = journey.world
	if not world.spawn_checked or journey.session.data.hp <= 0: return ""
	if is_instance_valid(world.hush_ward) and world.hush_ward.engaged(): return "boss"
	var guard: Node3D = world.dungeon_guard
	if is_instance_valid(guard) and guard.hp > 0 and guard.phase in ["chase", "windup", "active", "recovery"]:
		return "pursuit"

	# patrol_danger() also blocks camping near idle hunters. Only score an
	# actual pursuit, including a search after losing sight or a camp ambush.
	if not world.patrols or world.enemies.is_empty() or world.patrols.in_shelter(world.player.global_position):
		return ""
	for hunter in world.enemies:
		if is_instance_valid(hunter) and hunter.hp > 0 and not hunter.retreating \
				and hunter.guard_focus == null and hunter.engaged():
			return "pursuit"
	return ""
