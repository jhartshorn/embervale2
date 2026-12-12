extends RefCounted
## Walk the same routes as the field guide and use the player's normal attack inputs.

const MOVE := ["move_left", "move_right", "move_forward", "move_back"]


static func approach_guard(world: Node3D, waypoint: Vector3) -> void:
	var guard: CharacterBody3D = world.dungeon_guard
	var player: CharacterBody3D = world.player
	var target := guard.global_position
	var delta := target - player.global_position
	delta.y = 0.0
	var mage: bool = world.session.data.calling == "Mage"
	var reach := 7.0 if mage else 1.9
	if delta.length() > reach or not world.visible_between(player.action_origin(), target + Vector3.UP):
		walk(player, waypoint)
		return
	if player.facing_direction().dot(delta.normalized()) < (0.98 if mage else 0.87):
		walk(player, target)
		return
	stop()
	player.action("heavy" if player.combat_ready("heavy") else "primary")


static func fight(world: Node3D, approach: Vector3) -> void:
	var ward: Node3D = world.hush_ward
	var player: CharacterBody3D = world.player
	var point := player.global_position
	var source := ward.global_position
	var offset := source - point
	offset.y = 0.0
	var distance := offset.length()
	if not ward.engaged():
		var clear: bool = distance < 6.0 and world.visible_between(player.action_origin(), source + Vector3.UP)
		walk(player, source if clear else approach)
		return
	if ward.phase == "windup":
		if ward._hit_floor(point):
			var safe := _dodge_point(world, point, source)
			if safe.is_finite():
				walk(player, safe)
				return
			if ward.attack == "ring" and ward.phase_length - ward.elapsed < 0.28:
				player.action("jump")
		stop()
		return
	var mage: bool = world.session.data.calling == "Mage"
	if not mage and distance > 1.95:
		walk(player, source)
		return
	if player.facing_direction().dot(offset.normalized()) < 0.98:
		walk(player, source)
		return
	stop()
	if not ward.vulnerable(): return
	var heavy: bool = player.combat_ready("heavy") and ward.phase_length - ward.elapsed > 0.6
	player.action("heavy" if heavy else "primary")


static func _dodge_point(world: Node3D, point: Vector3, source: Vector3) -> Vector3:
	var result := Vector3.INF
	var best := INF
	var space := world.get_world_3d().direct_space_state
	for radius: float in [1.7, 2.6, 3.6]:
		for tick in 12:
			var angle := TAU * float(tick) / 12.0
			var sample := point + Vector3(cos(angle), 0.0, sin(angle)) * radius
			if world.hush_ward._hit_floor(sample): continue
			var score := 2.0 * radius + sample.distance_to(source)
			if score >= best: continue
			var ground := PhysicsRayQueryParameters3D.create(sample + Vector3.UP * 0.4,
				sample - Vector3.UP * 0.45, 1)
			var floor := space.intersect_ray(ground)
			if floor.is_empty() or floor.normal.y < 0.8: continue
			if not world.visible_between(point + Vector3.UP * 0.55, sample + Vector3.UP * 0.55): continue
			result = sample
			best = score
		if result.is_finite(): break
	return result


static func walk(player: CharacterBody3D, waypoint: Vector3) -> void:
	var delta := waypoint - player.global_position
	delta.y = 0.0
	var direction := delta.normalized()
	var right: Vector3 = player.camera.global_basis.x
	var back := right.cross(Vector3.UP)
	var x := direction.dot(right)
	var y := direction.dot(back)
	_strength(MOVE[0], -x)
	_strength(MOVE[1], x)
	_strength(MOVE[2], -y)
	_strength(MOVE[3], y)


static func _strength(action: String, strength: float) -> void:
	if strength > 0.01: Input.action_press(action, strength)
	else: Input.action_release(action)


static func stop() -> void:
	for action in MOVE: Input.action_release(action)
