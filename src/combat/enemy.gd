extends CharacterBody3D

const NightEncounters = preload("res://src/game/night_encounters.gd")

const CORPSE_REMAIN_SECONDS = 3.0
const CORPSE_SINK_SECONDS = 1.5
const CORPSE_SINK_DISTANCE = 2.0

var world: Node3D
var id = ""
var kind = "skirmisher"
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
# Negative until death; elapsed game time freezes with the rest of combat.
var corpse_elapsed = -1.0

func _ready() -> void:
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
	var data: Dictionary = world.session.data
	hp = NightEncounters.health(data, id, default_hp) if NightEncounters.is_night_enemy(id) else int(data.enemy_hp.get(id, default_hp))
	home = position

func _build_visual() -> void:
	# The enemies face local +Z in their movement controller, matching the
	# orientation of the original KayKit skeleton models.
	mesh_root.scale = Vector3.ONE * 0.68
	var model_path = "res://assets/kaykit/skeletons/Skeleton_Rogue.glb" if kind == "skirmisher" else "res://assets/kaykit/skeletons/Skeleton_Warrior.glb"
	var model = load(model_path).instantiate()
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
		clip = "Running_A" if kind == "skirmisher" else "Walking_A"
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
	var target = world.player.global_position
	var distance = global_position.distance_to(target)
	var aware := _aware_of_player(distance, target)
	if stagger > 0:
		stagger -= 1
		velocity = Vector3.ZERO
		return
	phase_tick += 1
	if phase == "windup":
		if phase_tick >= (32 if kind == "charger" else 22):
			phase = "active"
			phase_tick = 0
	elif phase == "active":
		if phase_tick == 1 and distance < 2.25 and world.visible_between(global_position + Vector3.UP, target + Vector3.UP):
			# Damage amounts are quarter-heart units. Chargers hit harder.
			world.player.receive_damage(3 if kind == "charger" else 2, global_position)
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
		elif aware or (phase == "chase" and distance < 22):
			phase = "chase"
			_move_towards(target, delta, 2.0 if kind == "charger" else 2.8)
		elif global_position.distance_to(home) > 1:
			phase = "return"
			_move_towards(home, delta, 1.8)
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
	var data: Dictionary = world.session.data
	var is_night_enemy := NightEncounters.is_night_enemy(id)
	if hp <= 0 or (not is_night_enemy and data.kills.has(id)): return
	if is_night_enemy:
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
		var reward: Dictionary = world.session.record_enemy_defeat(id, kind)
		if reward.accepted:
			if "surface_host" in world and is_instance_valid(world.surface_host):
				# The opening ledger owns this defeat. The surface session owns the purse.
				world.surface_host.session.data.coin += int(data.coin) - previous_coin
			world.app.autosave_pending = true
			world.app.toast(reward.message)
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
