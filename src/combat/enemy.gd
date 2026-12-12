extends CharacterBody3D

const NightEncounters = preload("res://src/game/night_encounters.gd")
const Profiles = preload("res://src/combat/enemy_profiles.gd")
const EnemyVisuals = preload("res://src/combat/enemy_visuals.gd")
const Cues = preload("res://src/combat/enemy_attack_cues.gd")
const GroundProbe = preload("res://src/world/campaign_pathfinder.gd")

const BOLT_SPEED = 13.0
const BOLT_RADIUS = 0.48
const SLAM_FLASH_TICKS = 11
const TROLL_HEAL_DELAY = 180
const TROLL_HEAL_INTERVAL = 48
const TROLL_HEAL_AMOUNT = 8
const TROLL_HEAL_FLASH = 30
const ROAMING_SEARCH_TICKS = 180
const ROAMING_CHASE_DISTANCE = 38.0
const PATROL_RADIUS = 3.0
const NIGHT_PATROL_RADIUS = 10.0
const CORPSE_REMAIN_SECONDS = 3.0
const CORPSE_SINK_SECONDS = 1.5
const CORPSE_SINK_DISTANCE = 2.0

var world: Node3D
var id = ""
var kind = "skirmisher"
var visual_variant := ""
var roaming := false
var chase_origin := Vector3.INF
var daytime_patrol := false
var combat_profile: Dictionary
var home = Vector3.ZERO
var phase = "idle"
var phase_tick = 0
var mesh_root: Node3D
var agent: NavigationAgent3D
var hp = 55
var max_hp := 55
var stagger = 0
var animator: AnimationPlayer
var telegraph: MeshInstance3D
var telegraph_material: StandardMaterial3D
var slam_flash_ticks := 0
var cast_end := Vector3.ZERO
var cast_start := Vector3.ZERO
var bolt: MeshInstance3D
var bolt_direction := Vector3.ZERO
var bolt_remaining := 0.0
var regeneration: MeshInstance3D
var heal_ticks := 0
var heal_flash_ticks := 0
var hit_reaction_ticks = 0
var guard_focus: WeakRef
# Negative until death; elapsed game time freezes with the rest of combat.
var corpse_elapsed = -1.0

func _ready() -> void:
	combat_profile = Profiles.for_kind(kind)
	collision_layer = 2
	collision_mask = 1
	# Follow gentle downhill ground instead of briefly becoming airborne.
	floor_snap_length = 0.3
	var collider = CollisionShape3D.new()
	var shape = CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.55
	collider.shape = shape
	collider.position.y = 0.78
	add_child(collider)
	mesh_root = Node3D.new()
	add_child(mesh_root)
	_build_visual()
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.6
	agent.target_desired_distance = 1.3
	add_child(agent)
	max_hp = int(combat_profile.health)
	if daytime_patrol: max_hp = roundi(max_hp * 0.5)
	hp = _starting_health()
	# Older encounters can have saved health above the daytime maximum.
	if daytime_patrol and kind in ["skirmisher", "charger"]: hp = mini(hp, max_hp)
	home = position

# Journey types keep different checkpoint records but share combat and animation.
func _starting_health() -> int:
	var data: Dictionary = world.session.data
	return NightEncounters.health(data, id, max_hp) if NightEncounters.is_recurring_enemy(id) else int(data.enemy_hp.get(id, max_hp))


func _build_visual() -> void:
	animator = EnemyVisuals.build(mesh_root, kind, visual_variant)
	match str(combat_profile.attack):
		"slam":
			telegraph = Cues.slam(combat_profile.warning)
		"bolt":
			telegraph = Cues.lane(combat_profile.warning)
		_:
			telegraph = Cues.ring(0.78, 0.16, combat_profile.warning)
			telegraph.position.y = 0.04
	telegraph_material = telegraph.material_override
	telegraph.hide()
	add_child(telegraph)
	if kind == "troll":
		regeneration = Cues.mend()
		regeneration.hide()
		add_child(regeneration)


func _clip(action: String) -> String:
	return EnemyVisuals.clip(kind, action, visual_variant)


func _animate_motion() -> void:
	if hit_reaction_ticks > 0 or phase in ["windup", "active"]:
		return
	if phase == "recovery" and animator.is_playing() and animator.current_animation in [_clip("attack"), _clip("hit")]:
		return
	var clip := _clip("idle")
	if phase in ["chase", "return"] and Vector2(velocity.x, velocity.z).length() > 0.1:
		var running: bool = phase == "chase" and (bool(combat_profile.runs) or (roaming and kind == "charger"))
		clip = _clip("run" if running else "walk")
	if animator.current_animation != clip or not animator.is_playing():
		animator.speed_scale = 1.0
		animator.play(clip, 0.1, 1.0)


func _try_start_attack(target: Vector3, distance: float, aware: bool) -> bool:
	if not aware or distance >= float(combat_profile.trigger): return false
	var offset := target - global_position
	if Vector2(offset.x, offset.z).length_squared() > 0.001:
		rotation.y = atan2(offset.x, offset.z)
	phase = "windup"
	phase_tick = 0
	var clip := _clip("attack")
	var length := animator.get_animation(clip).length
	var contact := EnemyVisuals.attack_contact(kind, visual_variant)
	animator.speed_scale = length * 60.0 / (int(combat_profile.windup) + 12.0) if contact == 0.0 else (
		length * contact * 60.0 / int(combat_profile.windup))
	animator.play(clip, 0.08)
	if combat_profile.attack == "bolt":
		cast_start = Vector3.UP * 1.02
		cast_end = to_local(target + Vector3.UP * 0.80)
		Cues.place_lane(telegraph, cast_start, cast_end)
	elif combat_profile.attack == "slam":
		Cues.place_slam(telegraph, combat_profile.reach)
	if world.app.audio != null:
		var cue := "enemy_warning"
		match str(combat_profile.attack):
			"slam": cue = "ogre_windup"
			"bolt": cue = "wraith_windup"
		world.app.audio.combat(cue, global_position)
	return true


func _advance_attack(opponent: Node3D, can_attack: bool, recovery_phase: String) -> bool:
	match phase:
		"windup":
			if phase_tick >= int(combat_profile.windup):
				phase = "active"
				phase_tick = 0
		"active":
			if phase_tick == 1:
				var contact := EnemyVisuals.attack_contact(kind, visual_variant)
				if contact > 0.0:
					var remaining := animator.get_animation(_clip("attack")).length * (1.0 - contact)
					animator.speed_scale = remaining * 60.0 / minf(25.0, float(combat_profile.recovery))
				if can_attack: _strike(opponent)
			phase = "recovery"
			phase_tick = 0
		"recovery":
			if phase_tick > int(combat_profile.recovery):
				phase = recovery_phase
				phase_tick = 0
		_:
			return false
	return true


func _strike(opponent: Node3D) -> void:
	match str(combat_profile.attack):
		"slam":
			slam_flash_ticks = SLAM_FLASH_TICKS
			if world.app.audio != null: world.app.audio.combat("ogre_impact", global_position)
			var player: Node3D = world.player
			if _can_damage_player(): _slam_target(player)
			for guard: Node3D in get_tree().get_nodes_in_group("settlement_guard"):
				if guard.can_engage(self): _slam_target(guard)
		"bolt":
			_launch_bolt()
		_:
			var target := opponent.global_position
			var offset := target - global_position
			if offset.length() >= float(combat_profile.reach): return
			if combat_profile.attack == "lunge" and global_basis.z.dot(offset.normalized()) < 0.45: return
			if world.visible_between(global_position + Vector3.UP, target + Vector3.UP):
				_damage_target(opponent, global_position)


func _damage_target(opponent: Node3D, origin: Vector3) -> void:
	if opponent.has_method("receive_strike"):
		opponent.receive_strike(combat_profile.damage, origin, self)
	else:
		opponent.receive_damage(combat_profile.damage, origin)


func _can_damage_player() -> bool:
	return true


func _slam_target(opponent: Node3D) -> void:
	var target := opponent.global_position
	var offset := target - global_position
	if absf(offset.y) > Cues.SLAM_HEIGHT or Vector2(offset.x, offset.z).length() > float(combat_profile.reach): return
	if world.visible_between(global_position + Vector3.UP, target + Vector3.UP):
		_damage_target(opponent, global_position)


func _launch_bolt() -> void:
	var offset := cast_end - cast_start
	if offset.length_squared() < 0.01: return
	bolt_direction = (global_basis * offset).normalized()
	bolt_remaining = minf(float(combat_profile.reach), offset.length() + 0.4)
	bolt = Cues.bolt(combat_profile.warning)
	bolt.name = "WraithBolt"
	add_child(bolt)
	bolt.position = cast_start
	var reference := Vector3.RIGHT if absf(bolt_direction.y) > 0.99 else Vector3.UP
	bolt.look_at(bolt.global_position + bolt_direction, reference)
	bolt.reset_physics_interpolation()


func _advance_bolt(opponent: Node3D, delta: float) -> void:
	if not is_instance_valid(bolt): return
	var start := bolt.global_position
	var step := minf(bolt_remaining, BOLT_SPEED * delta)
	var finish := start + bolt_direction * step
	var centre := opponent.global_position + Vector3.UP * 0.80
	var contact := Geometry3D.get_closest_point_to_segment(centre, start, finish)
	if contact.distance_squared_to(centre) < BOLT_RADIUS * BOLT_RADIUS \
			and world.visible_between(start, contact) and world.visible_between(contact, centre):
		_damage_target(opponent, start - bolt_direction)
		_clear_bolt()
	elif not world.visible_between(start, finish) or step >= bolt_remaining:
		_clear_bolt()
	else:
		bolt_remaining -= step
		bolt.global_position = finish


func _clear_bolt() -> void:
	if not is_instance_valid(bolt): return
	bolt.hide()
	bolt.queue_free()
	bolt = null


func _cancel_attack() -> void:
	slam_flash_ticks = 0
	telegraph.hide()
	_clear_bolt()


func _advance_regeneration(engaged: bool) -> void:
	if regeneration == null: return
	if heal_flash_ticks > 0:
		heal_flash_ticks -= 1
		regeneration.position.y = lerpf(1.42, 0.20, float(heal_flash_ticks) / TROLL_HEAL_FLASH)
		regeneration.visible = heal_flash_ticks > 0
	if not engaged or hp >= max_hp:
		heal_ticks = 0
		return
	heal_ticks += 1
	if heal_ticks < TROLL_HEAL_DELAY: return
	var restored := mini(max_hp, hp + TROLL_HEAL_AMOUNT)
	if not _record_recovery(restored): return
	hp = restored
	heal_ticks = TROLL_HEAL_DELAY - TROLL_HEAL_INTERVAL
	heal_flash_ticks = TROLL_HEAL_FLASH
	regeneration.position.y = 0.20
	regeneration.show()
	if world.app.audio != null: world.app.audio.combat("troll_mend", global_position)


func _record_recovery(restored: int) -> bool:
	var data: Dictionary = world.session.data
	if NightEncounters.is_recurring_enemy(id):
		if not NightEncounters.recover_health(data, id, restored, max_hp): return false
	else:
		data.enemy_hp[id] = restored
	world.app.autosave_pending = true
	return true


func _finish_motion(delta: float) -> void:
	if phase in ["windup", "active", "recovery"]:
		velocity.x = 0
		velocity.z = 0
	if not is_on_floor(): velocity.y -= 14 * delta
	move_and_slide()
	telegraph.visible = phase == "windup" or slam_flash_ticks > 0
	if slam_flash_ticks > 0:
		telegraph_material.albedo_color = Color("d56d4a").lerp(Color("fff5c7"), float(slam_flash_ticks) / SLAM_FLASH_TICKS)
		slam_flash_ticks -= 1
	elif phase == "windup":
		var progress := clampf(float(phase_tick) / float(combat_profile.windup), 0.0, 1.0)
		if combat_profile.attack in ["slam", "bolt"]:
			telegraph_material.albedo_color = (combat_profile.warning as Color).lerp(Color.WHITE, progress * 0.7)
		else:
			telegraph.scale = Vector3.ONE * lerpf(0.95, 1.25, progress)
	_animate_motion()


func _pursuit_point(target: Vector3, aware: bool) -> Vector3:
	if kind != "goblin" or not aware: return target
	var delta := target - global_position
	delta.y = 0
	var distance := delta.length()
	if distance < 3.0 or distance > 8.5: return target
	var side := 1.0 if hash(id) % 2 == 0 else -1.0
	var lateral := delta.normalized().cross(Vector3.UP) * (2.3 * side)
	if _can_flank_to(target + lateral): return target + lateral
	if _can_flank_to(target - lateral): return target - lateral
	return target


func _can_flank_to(target: Vector3) -> bool:
	if not world.visible_between(global_position + Vector3.UP, target + Vector3.UP): return false
	var terrain := world.get("terrain") as Node3D
	return GroundProbe.ground_at(self, target, terrain).is_finite()


func _combat_playing() -> bool:
	var playing: bool = world.app.playing() and world.spawn_checked
	if not visual_variant.is_empty() and animator.active != playing:
		animator.active = playing
	return playing


func _physics_process(delta: float) -> void:
	if not _combat_playing(): return
	if phase == "dead":
		corpse_elapsed += delta
		if corpse_elapsed >= CORPSE_REMAIN_SECONDS:
			var sink = clampf((corpse_elapsed - CORPSE_REMAIN_SECONDS) / CORPSE_SINK_SECONDS, 0.0, 1.0)
			mesh_root.position.y = -CORPSE_SINK_DISTANCE * sink
			if sink >= 1.0: queue_free()
		return
	if not is_instance_valid(world.player): return
	if hit_reaction_ticks > 0: hit_reaction_ticks -= 1
	var guard := _active_guard()
	var opponent: Node3D = guard if guard != null else world.player
	var target := opponent.global_position
	var distance := global_position.distance_to(target)
	var aware := _aware_of_player(distance, target)
	_advance_bolt(opponent, delta)
	_advance_regeneration(aware)
	if stagger > 0:
		stagger -= 1
		velocity = Vector3.ZERO
		return
	var pursuit := _pursuit_destination(distance, target, aware)
	phase_tick += 1
	if not _advance_attack(opponent, true, "chase") and not _try_start_attack(target, distance, aware):
		if pursuit != Vector3.INF:
			if roaming and phase != "chase": phase_tick = 0
			phase = "chase"
			_move_towards(_pursuit_point(pursuit, aware), delta, _pursuit_speed())
		else:
			var patrol := _patrol_destination()
			if global_position.distance_to(patrol) > 1.0:
				phase = "return"
				_move_towards(patrol, delta, _patrol_speed())
			else:
				phase = "idle"
				velocity.x = 0
				velocity.z = 0
	_finish_motion(delta)


func _aware_of_player(distance: float, _target: Vector3) -> bool:
	return distance < (17 if world.session.data.space == "dungeon" else 12)


func _can_notice_player(distance: float, target: Vector3, night: bool = false) -> bool:
	var radius: float = combat_profile.night_notice_range if night else combat_profile.notice_range
	if distance > radius:
		chase_origin = Vector3.INF
		return false
	if not world.visible_between(global_position + Vector3.UP, target + Vector3.UP): return false
	if guard_focus != null: return true
	# Start measuring at first sight, even if a sweep began a long way away.
	# Runners lose a fleeing traveller without giving up a close fight.
	var here: Vector3 = world.to_local(target)
	if chase_origin == Vector3.INF or distance <= maxf(4.0, combat_profile.trigger):
		chase_origin = here
	return Vector2(here.x - chase_origin.x, here.z - chase_origin.z).length_squared() <= ROAMING_CHASE_DISTANCE ** 2


func _pursuit_destination(distance: float, target: Vector3, aware: bool) -> Vector3:
	return target if aware or (phase == "chase" and distance < 22.0) else Vector3.INF


func _patrol_destination() -> Vector3:
	return home


func _roaming_patrol_destination(offset: int, extended: bool) -> Vector3:
	# Waypoints follow the world clock so a streamed patrol resumes in step.
	var step := int(world.session.data.tick / 360) + offset
	var angle := float(posmod(step, 8)) * TAU / 8.0
	var radius := NIGHT_PATROL_RADIUS if extended else PATROL_RADIUS
	return home + Vector3(cos(angle), 0.0, sin(angle)) * radius


func _patrol_speed() -> float:
	return combat_profile.patrol_speed if roaming else 1.8


func _pursuit_speed() -> float:
	if roaming: return combat_profile.pursuit_speed
	return combat_profile.local_speed


func _move_towards(target: Vector3, _delta: float, speed: float) -> void:
	var direction = target - global_position
	if world.navigation_ready:
		if phase_tick % 15 == 0 or agent.is_navigation_finished(): agent.target_position = target
		var next = agent.get_next_path_position()
		if global_position.distance_to(next) > 0.15: direction = next - global_position
	direction.y = 0
	direction = direction.normalized()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if direction.length() > 0.1: rotation.y = atan2(direction.x, direction.z)

func hit(amount: int, push_direction: Vector3 = Vector3.ZERO) -> void:
	_apply_damage(amount, push_direction, true)


func hit_by_guard(amount: int, guard: Node3D) -> void:
	if not roaming or not is_instance_valid(guard) or not guard.is_inside_tree() or not guard.can_engage(self): return
	var previous_hp: int = hp
	_apply_damage(amount, Vector3.ZERO, false)
	if hp > 0 and hp < previous_hp and _active_guard() == null and _can_engage_guard():
		_change_guard_focus(guard)


func _can_engage_guard() -> bool:
	return roaming


func _active_guard() -> Node3D:
	if guard_focus == null: return null
	var guard := guard_focus.get_ref() as Node3D
	if guard != null and guard.is_inside_tree() and _can_engage_guard() and guard.can_engage(self): return guard
	_change_guard_focus(null)
	return null


func _can_follow_guard_to(position: Vector3) -> bool:
	if phase != "chase": return false
	var guard := _active_guard()
	return guard != null and guard.defends(position)


func _change_guard_focus(guard: Node3D) -> void:
	guard_focus = weakref(guard) if guard != null else null
	# A committed swing belongs to the original target.
	if phase in ["windup", "active", "recovery"]:
		phase = "return"
		phase_tick = 0
		_cancel_attack()


func _record_damage(amount: int, credit_player: bool) -> bool:
	var data: Dictionary = world.session.data
	var recurring := NightEncounters.is_recurring_enemy(id)
	if hp <= 0 or (not recurring and data.kills.has(id)): return false
	if recurring:
		if not NightEncounters.can_spawn(data, id): return false
		var previous := NightEncounters.health(data, id, hp)
		hp = maxi(0, mini(hp, previous) - maxi(amount, 0))
		if hp > 0 and hp < previous and NightEncounters.record_health(data, id, hp):
			world.app.autosave_pending = true
	else:
		hp = maxi(0, hp - maxi(amount, 0))
		data.enemy_hp[id] = hp
	if hp == 0:
		# Gold and experience share the same persistent once-only defeat.
		var previous_coin := int(data.coin)
		var reward: Dictionary = world.session.record_enemy_defeat(id, kind, credit_player)
		if reward.accepted:
			if credit_player and "surface_host" in world and is_instance_valid(world.surface_host):
				# The opening ledger owns this defeat. The surface session owns the purse.
				world.surface_host.session.data.coin += int(data.coin) - previous_coin
			world.app.autosave_pending = true
			if credit_player: world.app.toast(reward.message)
	return true


func _apply_damage(amount: int, push_direction: Vector3, credit_player: bool) -> void:
	var previous_hp := int(hp)
	if not _record_damage(amount, credit_player): return
	if hp == 0:
		world.enemies.erase(self)
		phase = "dead"
		phase_tick = 0
		corpse_elapsed = 0.0
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		_cancel_attack()
		if regeneration != null: regeneration.hide()
		animator.speed_scale = 1.0
		animator.play(_clip("death"), 0.05, 1.0)
		if world.app.audio != null: world.app.audio.combat("enemy_death", global_position)
		return
	if hp < previous_hp:
		heal_ticks = 0
		heal_flash_ticks = 0
		if regeneration != null: regeneration.hide()
	if amount > 0 and world.app.audio != null: world.app.audio.combat("enemy_hit", global_position)
	var shoved := push_direction != Vector3.ZERO
	if shoved:
		velocity += push_direction * 6
		stagger = 16 if kind == "ogre" else 30
		phase = "recovery"
		phase_tick = 0
		slam_flash_ticks = 0
		telegraph.visible = false
	if shoved or (amount > 0 and phase not in ["windup", "active"]):
		animator.speed_scale = 1.0
		animator.play(_clip("hit"), 0.05, 1.0)
		hit_reaction_ticks = 12
