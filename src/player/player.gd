extends CharacterBody3D

const EvidenceProps = preload("res://src/world/evidence_props.gd")

var app: Node
var world: Node3D
var session: RefCounted
var router: RefCounted
var camera: Camera3D
var weapon: Node3D
var avatar: Node3D
var animator: AnimationPlayer
var hit_reaction_ticks = 0
var lamp: OmniLight3D
var carried_lantern: Node3D
var capsule: CapsuleShape3D
var crouched = false
var sprinting = false
var attack_tick = -1
var attack_heavy = false
var attack_hits: Dictionary = {}
var ward_ticks = 0
var resource_cooldown = 0
var footstep_distance = 0.0
var attack_cue: MeshInstance3D
var heavy_attack_cue: MeshInstance3D
var guard_cue: MeshInstance3D
var ward_cue: MeshInstance3D
var guard_flash_ticks = 0
var last_ground = Vector3(-106, 0.1, -29)

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	# Follow gentle downhill ground instead of briefly becoming airborne.
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(45)
	var shape = CollisionShape3D.new()
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.33
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.875
	shape.name = "BodyShape"
	add_child(shape)
	camera = Camera3D.new()
	camera.top_level = true
	camera.near = 0.08
	camera.far = 650
	camera.fov = 55.0
	add_child(camera)
	camera.current = true
	lamp = OmniLight3D.new()
	lamp.position = Vector3(0, 1.3, 0)
	lamp.omni_range = 10
	lamp.light_color = Color("e2dfc9")
	lamp.light_energy = 0.82
	add_child(lamp)
	carried_lantern = EvidenceProps.lantern(self, Vector3(-0.47, 0.68, 0.12))
	carried_lantern.scale = Vector3.ONE * 0.55
	carried_lantern.hide()
	_update_lantern()
	_build_avatar()
	_build_combat_cues()
	restore_pose()

# Short ground arcs are readable at the overhead camera distance and follow
# the same facing direction as attacks and frontal guard. They are visual only.
func _combat_arc(name: String, radius: float, half_angle: float, colour: Color) -> MeshInstance3D:
	var vertices = PackedVector3Array()
	var indices = PackedInt32Array()
	var segments = 24
	for i in segments + 1:
		var angle = lerpf(-half_angle, half_angle, float(i) / segments)
		var direction = Vector3(sin(angle), 0, -cos(angle))
		vertices.append(direction * (radius - 0.16) + Vector3.UP * 0.09)
		vertices.append(direction * radius + Vector3.UP * 0.09)
	for i in segments:
		var v = i * 2
		indices.append_array(PackedInt32Array([v, v + 2, v + 1, v + 1, v + 2, v + 3]))
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var indicator = MeshInstance3D.new()
	indicator.name = name
	indicator.mesh = mesh
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = colour
	indicator.material_override = mat
	indicator.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	indicator.visible = false
	add_child(indicator)
	return indicator

func _build_combat_cues() -> void:
	var mage = session.data.calling == "Mage"
	attack_cue = _combat_arc("AttackCue", 2.4 if not mage else 2.9, deg_to_rad(60 if not mage else 24), Color(1.0, 0.81, 0.37, 0.8) if not mage else Color(0.45, 0.92, 1.0, 0.85))
	heavy_attack_cue = _combat_arc("HeavyAttackCue", 2.8, deg_to_rad(60), Color(1.0, 0.65, 0.24, 0.9))
	guard_cue = _combat_arc("GuardCue", 1.2, acos(0.1), Color(0.56, 0.80, 1.0, 0.8))
	ward_cue = _combat_arc("WardCue", 1.4, PI, Color(0.53, 0.82, 1.0, 0.62))

func _combat_sound(cue: String) -> void:
	if app.audio != null and app.audio.has_method("combat"): app.audio.combat(cue)

func _update_combat_cues() -> void:
	var key = "magicka" if session.data.calling == "Mage" else "stamina"
	var guarding = router.guard_held
	guard_cue.visible = guarding
	var enough = int(session.data[key]) >= 12
	var guard_material: StandardMaterial3D = guard_cue.material_override
	guard_material.albedo_color = Color(1.0, 1.0, 1.0, 1.0) if guard_flash_ticks > 0 else (Color(0.56, 0.80, 1.0, 0.8) if enough else Color(0.9, 0.28, 0.22, 0.85))
	if guard_flash_ticks > 0: guard_flash_ticks -= 1
	ward_cue.visible = ward_ticks > 0
	var windup = 15 if session.data.calling == "Mage" else (22 if attack_heavy else 11)
	var show_attack = attack_tick >= 0 and attack_tick < windup
	attack_cue.visible = show_attack and (not attack_heavy or session.data.calling == "Mage")
	heavy_attack_cue.visible = show_attack and attack_heavy and session.data.calling != "Mage"

func _build_avatar() -> void:
	avatar = Node3D.new()
	avatar.rotation.y = PI
	avatar.scale = Vector3.ONE * 0.68
	add_child(avatar)

	var model_path = "res://assets/kaykit/Knight.glb" if session.data.calling == "Fighter" else "res://assets/kaykit/Mage.glb"
	var model = load(model_path).instantiate()
	avatar.add_child(model)
	var skeleton: Skeleton3D = model.get_node("Rig_Medium/Skeleton3D")
	var hand = BoneAttachment3D.new()
	hand.bone_name = "handslot.r"
	skeleton.add_child(hand)
	var weapon_path = "res://assets/kaykit/sword_1handed.gltf" if session.data.calling == "Fighter" else "res://assets/kaykit/staff.gltf"
	weapon = load(weapon_path).instantiate()
	hand.add_child(weapon)

	animator = AnimationPlayer.new()
	animator.name = "AnimationPlayer"
	model.add_child(animator)
	var library = AnimationLibrary.new()
	animator.add_animation_library("", library)
	_add_animations(library, "General", ["Idle_A", "Hit_A", "Interact"])
	_add_animations(library, "MovementBasic", ["Walking_A", "Running_A", "Jump_Idle"])
	_add_animations(library, "MovementAdvanced", ["Crouching", "Sneaking"])
	_add_animations(library, "CombatMelee", ["Melee_1H_Attack_Slice_Diagonal", "Melee_1H_Attack_Chop", "Melee_Blocking"])
	_add_animations(library, "CombatRanged", ["Ranged_Magic_Shoot"])
	for name in ["Idle_A", "Walking_A", "Running_A", "Jump_Idle", "Crouching", "Sneaking", "Melee_Blocking"]:
		library.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	animator.play("Idle_A")

func _add_animations(library: AnimationLibrary, category: String, names: Array) -> void:
	var path = "res://assets/kaykit/Rig_Medium_%s.glb" % category
	var animation_scene = load(path).instantiate()
	var source: AnimationPlayer = animation_scene.get_node("AnimationPlayer")
	for name in names:
		var clip: Animation = source.get_animation(name).duplicate(true)
		# The animation sources include tracks for their mannequin meshes. The
		# character model only needs the shared medium-rig skeleton tracks.
		for track in range(clip.get_track_count() - 1, -1, -1):
			if not str(clip.track_get_path(track)).begins_with("Rig_Medium/Skeleton3D:"):
				clip.remove_track(track)
		library.add_animation(name, clip)
	animation_scene.free()

func _play_attack_animation() -> void:
	var clip = "Ranged_Magic_Shoot" if session.data.calling == "Mage" else ("Melee_1H_Attack_Chop" if attack_heavy else "Melee_1H_Attack_Slice_Diagonal")
	var total_ticks = 36 if session.data.calling == "Mage" else (52 if attack_heavy else 28)
	var speed = animator.get_animation(clip).length * 60.0 / total_ticks
	animator.play(clip, 0.05, speed)

func _update_locomotion_animation(movement: Vector2) -> void:
	if attack_tick >= 0 or hit_reaction_ticks > 0:
		return
	var clip = "Idle_A"
	if not is_on_floor():
		clip = "Jump_Idle"
	elif router.guard_held:
		clip = "Melee_Blocking"
	elif crouched:
		clip = "Sneaking" if movement.length() > 0.1 else "Crouching"
	elif movement.length() > 0.1:
		clip = "Running_A" if sprinting else "Walking_A"
	if animator.current_animation != clip or not animator.is_playing():
		animator.play(clip, 0.12, 1.5 if clip in ["Walking_A", "Running_A"] else 1.0)

func restore_pose() -> void:
	var pos: Array = session.data.position
	position = Vector3(pos[0], pos[1], pos[2])
	last_ground = position
	rotation.y = float(session.data.yaw)
	_update_camera()
	velocity = Vector3.ZERO
	attack_tick = -1
	reset_physics_interpolation()

func facing_direction() -> Vector3:
	return -global_basis.z.normalized()

func action_origin() -> Vector3:
	return global_position + Vector3.UP * 1.15

func _update_camera() -> void:
	var focus = global_position + Vector3.UP * 1.0
	var offset = Vector3(0, 10.5, 8.5)
	var desired = focus + offset
	# Dungeon walls can lie between the fixed overhead camera and the player.
	# The dungeon handles those visual obstructions by fading walls and hiding
	# ceilings; retracting the camera here would magnify the character. Physical
	# walls still collide with the player. Keep surface camera behavior unchanged.
	if session.data.space != "dungeon":
		var query = PhysicsRayQueryParameters3D.create(focus, desired, 1)
		var excluded: Array[RID] = [get_rid()]
		for body in get_tree().get_nodes_in_group("camera_pass_through"):
			if body is CollisionObject3D and body.get_parent() is VisualInstance3D and not body.get_parent().visible:
				excluded.append(body.get_rid())
		query.exclude = excluded
		var hit = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			desired = hit.position - offset.normalized() * 0.25
	camera.global_position = desired
	if desired.distance_to(focus) > 0.1:
		camera.look_at(focus, Vector3.UP)

func action(id: String) -> void:
	match id:
		"jump":
			if is_on_floor() and not crouched and attack_tick < 0: velocity.y = 4.5
		"sprint": sprinting = not sprinting
		"crouch": _crouch()
		"ready": session.data.weapon_ready = not session.data.weapon_ready
		"primary", "heavy":
			if not session.data.weapon_ready:
				session.data.weapon_ready = true
				return
			if attack_tick >= 0: return
			var cost = 20 if id == "heavy" else 8
			var key = "magicka" if session.data.calling == "Mage" else "stamina"
			if session.data.calling == "Mage": cost = 10
			if int(session.data[key]) < cost:
				_combat_sound("empty")
				app.toast("You need more " + key + ".")
				return
			session.data[key] -= cost
			resource_cooldown = 30
			session.data.last_resource_spend = session.data.tick
			attack_tick = 0
			attack_heavy = id == "heavy"
			attack_hits.clear()
			hit_reaction_ticks = 0
			_play_attack_animation()
			session.data.attack_serial += 1
		"ability":
			var key = "magicka" if session.data.calling == "Mage" else "stamina"
			if session.data[key] < 18:
				_combat_sound("empty")
				app.toast("You need more " + key + ".")
				return
			session.data[key] -= 18
			resource_cooldown = 30
			session.data.last_resource_spend = session.data.tick
			if session.data.selected_ability == 0:
				_combat_sound("shove")
				world.shove(action_origin(), facing_direction())
				app.toast("A forceful shove breaks the enemy's approach.")
			else:
				_combat_sound("ward")
				ward_ticks = 180
				app.toast("You brace behind a brief ward.")
		"slot_1": session.data.selected_ability = 0
		"slot_2": session.data.selected_ability = 1

func _crouch() -> void:
	if crouched:
		var standing = CapsuleShape3D.new()
		standing.radius = 0.33
		standing.height = 1.75
		var query = PhysicsShapeQueryParameters3D.new()
		query.shape = standing
		query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.875)
		query.collision_mask = 1
		query.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(query).is_empty(): return
	crouched = not crouched
	sprinting = false
	capsule.height = 1.2 if crouched else 1.75
	get_node("BodyShape").position.y = capsule.height / 2.0

func _update_footsteps(grounded: bool, movement: Vector2, distance: float) -> void:
	if not grounded or not is_on_floor() or movement.length_squared() < 0.01 or distance < 0.002:
		footstep_distance = 0.0
		return
	footstep_distance += distance
	var stride = 0.88 if crouched else (2.05 if sprinting else 1.75)
	if footstep_distance < stride: return
	footstep_distance -= stride
	var banks: Vector2 = session.river_edges(position.z)
	var on_deck = session.data.space == "surface" and position.x >= banks.x and position.x <= banks.y
	var hard_surface: bool = on_deck or world.is_indoors()
	if app.audio != null: app.audio.footstep(hard_surface, sprinting)

func _physics_process(delta: float) -> void:
	if not app.playing() or not world.spawn_checked: return
	var stick: Vector2 = router.look()
	var movement: Vector2 = router.movement()
	if movement.length() < 0.1: sprinting = false
	if router.guard_held: sprinting = false
	var speed = 1.8 if crouched else (8.25 if sprinting else 5.25)
	var direction = Vector3(movement.x, 0, movement.y)
	var aim = stick if stick.length() > 0.2 else movement
	if aim.length() > 0.1:
		rotation.y = atan2(-aim.x, -aim.y)
	velocity.x = move_toward(velocity.x, direction.x * speed, 24 * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, 24 * delta)
	if not is_on_floor(): velocity.y -= 14 * delta
	var grounded = is_on_floor()
	var previous_position = position
	move_and_slide()
	var is_campaign := world.has_method("is_campaign")
	var hazard: String = world.coastal_hazard(position) if is_campaign else ""
	if not hazard.is_empty():
		position = last_ground + Vector3.UP * 0.15
		velocity = Vector3.ZERO
		sprinting = false
		footstep_distance = 0.0
		reset_physics_interpolation()
		app.toast(hazard)
	elif not is_campaign and position.y < -0.32 and session.data.space == "surface" and world.River.contains(world.river_profile, position):
		position = world.river_shore(position, last_ground.x)
		velocity = Vector3.ZERO
		sprinting = false
		footstep_distance = 0.0
		last_ground = position
		reset_physics_interpolation()
		app.toast("The strong current sweeps you back to the bank. Use a bridge.")
	else:
		_update_footsteps(grounded, movement, Vector2(position.x - previous_position.x, position.z - previous_position.z).length())
	if is_on_floor() and hazard.is_empty(): last_ground = position
	_update_camera()
	weapon.visible = session.data.weapon_ready
	_update_locomotion_animation(movement)
	_update_combat_cues()
	if hit_reaction_ticks > 0:
		hit_reaction_ticks -= 1
	if attack_tick >= 0:
		attack_tick += 1
		var windup = 22 if attack_heavy else 11
		var active = 4 if attack_heavy else 3
		var recovery = 26 if attack_heavy else 14
		if session.data.calling == "Mage":
			windup = 15
			active = 1
			recovery = 20
		if attack_tick == windup: _combat_sound("cast" if session.data.calling == "Mage" else "swing")
		if attack_tick >= windup and attack_tick < windup + active:
			if session.data.calling == "Mage":
				world.fire_bolt(action_origin(), facing_direction())
			else:
				world.melee(self, attack_heavy, attack_hits)
		if attack_tick >= windup + active + recovery: attack_tick = -1
	if ward_ticks > 0: ward_ticks -= 1
	if resource_cooldown > 0: resource_cooldown -= 1
	_update_lantern()
	session.data.position = [snappedf(position.x, 0.01), snappedf(position.y, 0.01), snappedf(position.z, 0.01)]
	session.data.yaw = rotation.y
	# Retain the saved legacy pitch for compatibility with older checkpoints.
	if position.y < -2.5 or (not world.has_method("is_campaign") and (abs(position.x) > 225 or abs(position.z) > 185)):
		session.data.position = [last_ground.x, last_ground.y, last_ground.z]
		app.defeat()

func _update_lantern() -> void:
	lamp.visible = session.data.space in ["dungeon", "hush"] or session.weather() != "Clear" or int(session.data.tick / 90) % 1440 > 1100
	var has_lantern: bool = session.data.lantern
	if carried_lantern.visible == has_lantern: return
	carried_lantern.visible = has_lantern
	lamp.position = carried_lantern.position + Vector3.UP * 0.20 if has_lantern else Vector3(0, 1.3, 0)
	lamp.light_color = EvidenceProps.LANTERN_LIGHT if has_lantern else Color("e2dfc9")
	lamp.omni_range = 13.0 if has_lantern else 10.0
	lamp.light_energy = 1.05 if has_lantern else 0.82

func receive_damage(amount: int, attacker_position: Vector3) -> void:
	# Incoming damage is expressed in whole quarter-hearts. Reinforced armour
	# absorbs one quarter, but a successful damaging hit always costs at least one.
	if amount <= 0: return
	var damage = maxi(1, amount - (1 if int(session.data.armour) >= 5 else 0))
	var to_attacker = (attacker_position - global_position).normalized()
	var facing = -global_basis.z
	var key = "magicka" if session.data.calling == "Mage" else "stamina"
	var blocked = router.guard_held and facing.dot(to_attacker) > 0.1 and session.data[key] >= 12
	if blocked:
		session.data[key] -= 12
		damage = maxi(1, ceili(float(damage) / 2.0))
		resource_cooldown = 30
		session.data.last_resource_spend = session.data.tick
		guard_flash_ticks = 10
	_combat_sound("block" if blocked else "hurt")
	if ward_ticks > 0: damage = maxi(1, ceili(float(damage) / 2.0))
	session.data.hp = maxi(0, int(session.data.hp) - damage)
	app.hurt_flash()
	if session.data.hp > 0 and attack_tick < 0 and not router.guard_held:
		hit_reaction_ticks = 40
		animator.play("Hit_A", 0.05, 1.0)
	if session.data.hp <= 0: app.defeat()

func safe_to_save() -> bool:
	return is_on_floor() and attack_tick < 0 and not world.hostiles_near(global_position, 9)
