extends CharacterBody3D

const NightEncounters = preload("res://src/game/night_encounters.gd")
const SkinnedModel = preload("res://src/player/skinned_model.gd")

const ROAMING_PROFILES = {
	"skirmisher": {
		"notice_range": 16.0,
		"night_notice_range": 21.0,
		"patrol_speed": 1.3,
		"pursuit_speed": 4.2,
	},
	"charger": {
		"notice_range": 11.0,
		"night_notice_range": 16.0,
		"patrol_speed": 1.0,
		"pursuit_speed": 3.0,
	},
}
const ROAMING_SEARCH_TICKS = 180
const PATROL_RADIUS = 3.0
const NIGHT_PATROL_RADIUS = 10.0
const CORPSE_REMAIN_SECONDS = 3.0
const CORPSE_SINK_SECONDS = 1.5
const CORPSE_SINK_DISTANCE = 2.0

var world: Node3D
var id = ""
var kind = "skirmisher"
var roaming := false
var daytime_patrol := false
var roaming_profile: Dictionary
var home = Vector3.ZERO
var phase = "idle"
var phase_tick = 0
var mesh_root: Node3D
var agent: NavigationAgent3D
var hp = 55
var stagger = 0
var animator: AnimationPlayer
var telegraph: MeshInstance3D
var telegraph_material: StandardMaterial3D
var hit_reaction_ticks = 0
var guard_focus: WeakRef
# Negative until death; elapsed game time freezes with the rest of combat.
var corpse_elapsed = -1.0

func _ready() -> void:
	roaming_profile = ROAMING_PROFILES.get(kind, ROAMING_PROFILES.skirmisher)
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
	var default_hp := 55 if kind == "skirmisher" else 85
	if daytime_patrol: default_hp = roundi(default_hp * 0.5)
	var data: Dictionary = world.session.data
	hp = NightEncounters.health(data, id, default_hp) if NightEncounters.is_recurring_enemy(id) else int(data.enemy_hp.get(id, default_hp))
	# Older encounters can have saved health above the new daytime maximum.
	if daytime_patrol: hp = mini(hp, default_hp)
	home = position

func _build_visual() -> void:
	# The enemies face local +Z in their movement controller, matching the
	# orientation of the original KayKit skeleton models.
	mesh_root.scale = Vector3.ONE * 0.68
	var model_path = "res://assets/kaykit/skeletons/Skeleton_Rogue.glb" if kind == "skirmisher" else "res://assets/kaykit/skeletons/Skeleton_Warrior.glb"
	var model = load(model_path).instantiate()
	SkinnedModel.batch(model)
	mesh_root.add_child(model)
	var skeleton: Skeleton3D = model.get_node("Rig/Skeleton3D")
	var hand = BoneAttachment3D.new()
	hand.bone_name = "handslot.r"
	skeleton.add_child(hand)
	var weapon_path = "res://assets/kaykit/skeletons/Skeleton_Blade.gltf" if kind == "skirmisher" else "res://assets/kaykit/skeletons/Skeleton_Axe.gltf"
	hand.add_child(load(weapon_path).instantiate())
	animator = model.get_node("AnimationPlayer")
	for clip in ["Idle", "Walking_A", "Running_A"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animator.play("Idle")

	# A bright, ground-level ring remains legible from the fixed overhead
	# camera and makes the unchanged attack windup easy to anticipate.
	telegraph = MeshInstance3D.new()
	var ring = TorusMesh.new()
	ring.inner_radius = 0.62
	ring.outer_radius = 0.78
	telegraph.mesh = ring
	telegraph.position.y = 0.04
	telegraph_material = StandardMaterial3D.new()
	telegraph_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	telegraph_material.albedo_color = Color("ff8c38") if kind == "skirmisher" else Color("ff5042")
	telegraph.material_override = telegraph_material
	telegraph.visible = false
	add_child(telegraph)

func _animate_motion() -> void:
	if hit_reaction_ticks > 0:
		return
	if phase in ["windup", "active"]:
		return
	if phase == "recovery" and animator.is_playing() and animator.current_animation in ["1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Chop", "Hit_A"]:
		return
	var clip = "Idle"
	if phase in ["chase", "return"] and Vector2(velocity.x, velocity.z).length() > 0.1:
		var running: bool = phase == "chase" if roaming else kind == "skirmisher"
		clip = "Running_A" if running else "Walking_A"
	if animator.current_animation != clip or not animator.is_playing():
		animator.play(clip, 0.1, 1.0)

func _start_attack_animation() -> void:
	var clip = "1H_Melee_Attack_Slice_Diagonal" if kind == "skirmisher" else "1H_Melee_Attack_Chop"
	var windup_ticks = 22 if kind == "skirmisher" else 32
	var speed = animator.get_animation(clip).length * 60.0 / (windup_ticks + 12)
	animator.play(clip, 0.08, speed)

func _physics_process(delta: float) -> void:
	if not world.app.playing() or not world.spawn_checked: return
	if phase == "dead":
		corpse_elapsed += delta
		if corpse_elapsed >= CORPSE_REMAIN_SECONDS:
			var sink = clampf((corpse_elapsed - CORPSE_REMAIN_SECONDS) / CORPSE_SINK_SECONDS, 0.0, 1.0)
			mesh_root.position.y = -CORPSE_SINK_DISTANCE * sink
			if sink >= 1.0: queue_free()
		return
	if world.player == null: return
	if hit_reaction_ticks > 0: hit_reaction_ticks -= 1
	var guard := _active_guard()
	var opponent: Node3D = guard if guard != null else world.player
	var target := opponent.global_position
	var distance = global_position.distance_to(target)
	var aware := _aware_of_player(distance, target)
	if stagger > 0:
		stagger -= 1
		velocity = Vector3.ZERO
		return
	var pursuit := _pursuit_destination(distance, target, aware)
	phase_tick += 1
	if phase == "windup":
		if phase_tick >= (32 if kind == "charger" else 22):
			phase = "active"
			phase_tick = 0
	elif phase == "active":
		if phase_tick == 1 and distance < 2.25 and world.visible_between(global_position + Vector3.UP, target + Vector3.UP):
			# Damage amounts are quarter-heart units. Chargers hit harder.
			opponent.receive_damage(3 if kind == "charger" else 2, global_position)
		phase = "recovery"
		phase_tick = 0
	elif phase == "recovery":
		if phase_tick > 40:
			phase = "chase"
			phase_tick = 0
	else:
		if aware and distance < 1.85:
			phase = "windup"
			phase_tick = 0
			_start_attack_animation()
			if world.app.audio != null: world.app.audio.combat("enemy_warning", global_position)
		elif pursuit != Vector3.INF:
			if roaming and phase != "chase": phase_tick = 0
			phase = "chase"
			_move_towards(pursuit, delta, _pursuit_speed())
		else:
			var patrol := _patrol_destination()
			if global_position.distance_to(patrol) > 1.0:
				phase = "return"
				_move_towards(patrol, delta, _patrol_speed())
			else:
				phase = "idle"
				velocity.x = 0
				velocity.z = 0
	if phase in ["windup", "active", "recovery"]:
		velocity.x = 0
		velocity.z = 0
	if not is_on_floor(): velocity.y -= 14 * delta
	move_and_slide()
	telegraph.visible = phase == "windup"
	if telegraph.visible:
		var duration = 32.0 if kind == "charger" else 22.0
		var progress = clampf(float(phase_tick) / duration, 0.0, 1.0)
		telegraph.scale = Vector3.ONE * lerpf(0.95, 1.25, progress)
	_animate_motion()

func _aware_of_player(distance: float, _target: Vector3) -> bool:
	return distance < (17 if world.session.data.space == "dungeon" else 12)


func _can_notice_player(distance: float, target: Vector3, night: bool = false) -> bool:
	var radius: float = roaming_profile.night_notice_range if night else roaming_profile.notice_range
	return distance <= radius and world.visible_between(global_position + Vector3.UP, target + Vector3.UP)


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
	return roaming_profile.patrol_speed if roaming else 1.8


func _pursuit_speed() -> float:
	if roaming: return roaming_profile.pursuit_speed
	return 2.0 if kind == "charger" else 2.8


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
		telegraph.hide()


func _apply_damage(amount: int, push_direction: Vector3, credit_player: bool) -> void:
	var data: Dictionary = world.session.data
	var recurring := NightEncounters.is_recurring_enemy(id)
	if hp <= 0 or (not recurring and data.kills.has(id)): return
	if recurring:
		if not NightEncounters.can_spawn(data, id): return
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
		world.enemies.erase(self)
		phase = "dead"
		phase_tick = 0
		corpse_elapsed = 0.0
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		telegraph.visible = false
		animator.play("Death_A" if kind == "skirmisher" else "Death_B", 0.05, 1.0)
		if world.app.audio != null: world.app.audio.combat("enemy_death", global_position)
		return
	if amount > 0 and world.app.audio != null: world.app.audio.combat("enemy_hit", global_position)
	if push_direction.length() > 0:
		velocity += push_direction * 6
		stagger = 30
		phase = "recovery"
		phase_tick = 0
		telegraph.visible = false
		animator.play("Hit_A", 0.05, 1.0)
		hit_reaction_ticks = 12
	elif amount > 0 and phase not in ["windup", "active"]:
		# An ordinary hit visibly reacts without silently interrupting an attack
		# or changing its existing damage and timing.
		animator.play("Hit_A", 0.05, 1.0)
		hit_reaction_ticks = 12
