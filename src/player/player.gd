extends CharacterBody3D

const EvidenceProps = preload("res://src/world/evidence_props.gd")
const Combat = preload("res://src/combat/player_combat.gd")
const KeeperAbilities = preload("res://src/combat/keeper_abilities.gd")
const Terrain = preload("res://src/world/terrain.gd")
const AvatarOcclusion = preload("res://src/player/avatar_occlusion.gd")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const DeathGold = preload("res://src/game/death_gold.gd")
const DeathGoldBeacon = preload("res://src/world/death_gold_beacon.gd")

const OUTDOOR_OFFSET := Vector3(-9.8, 15.0, 18.2)
const INDOOR_OFFSET := Vector3(0.0, 10.5, 8.5)
const OUTDOOR_FOV := 45.0
const OUTDOOR_LOOK_AHEAD := 2.8
const INDOOR_FOV := 55.0
const ROOM_CONFIRM_SECONDS := 0.16
const ROOM_TRANSITION_SECONDS := 0.72

var app: Node
var world: Node3D
var session: RefCounted
var router: RefCounted
var camera: Camera3D
var camera_indoor := false
var camera_room_seconds := 0.0
var camera_room_progress := 0.0
var camera_ground_lift := 0.0
var camera_ground_ray := PhysicsRayQueryParameters3D.new()
var weapon: Node3D
var avatar: Node3D
var animator: AnimationPlayer
var hit_reaction_ticks = 0
var lamp: OmniLight3D
var use_overland_lamp := true
var carried_lantern: Node3D
var capsule: CapsuleShape3D
var crouched = false
var sprinting = false
var attack_tick = -1
var attack_heavy = false
var attack_hits: Dictionary = {}
var ward_ticks = 0
var attack_cue: MeshInstance3D
var heavy_attack_cue: MeshInstance3D
var guard_cue: MeshInstance3D
var ward_cue: MeshInstance3D
var guard_flash_ticks = 0
var last_ground = Vector3(-106, 0.1, -29)
var death_gold_beacon: Node3D
var keeper: KeeperAbilities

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
	camera.fov = OUTDOOR_FOV
	camera_ground_ray.collision_mask = Terrain.CAMERA_GROUND_MASK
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
	if "training" in session: keeper = KeeperAbilities.new(self)
	restore_pose()


func refresh_training() -> void:
	if keeper: keeper.refresh()


func reset_keeper_effects() -> void:
	if keeper: keeper.clear()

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
	if session.data.calling == "Mage":
		attack_cue = _combat_arc("AttackCue", 2.9, deg_to_rad(24), Combat.STAFF_COLOUR)
		heavy_attack_cue = _combat_arc("ChargedBoltCue", 3.35, deg_to_rad(21), Combat.CHARGED_COLOUR)
		var inner := _combat_arc("ChargedBoltInnerCue", 2.8, deg_to_rad(15), Combat.CHARGED_COLOUR)
		inner.reparent(heavy_attack_cue, false)
		inner.show()
	else:
		var quick := Combat.QUICK_STRIKE
		var heavy := Combat.HEAVY_CLEAVE
		attack_cue = _combat_arc("AttackCue", quick.range, deg_to_rad(quick.angle), Color(1.0, 0.81, 0.37, 0.8))
		heavy_attack_cue = _combat_arc("HeavyAttackCue", heavy.range, deg_to_rad(heavy.angle), Color(1.0, 0.65, 0.24, 0.9))
	guard_cue = _combat_arc("GuardCue", 1.2, acos(0.1), Color(0.56, 0.80, 1.0, 0.8))
	ward_cue = _combat_arc("WardCue", 1.4, PI, Color(0.53, 0.82, 1.0, 0.62))

func _combat_sound(cue: String) -> void:
	if app.audio != null and app.audio.has_method("combat"): app.audio.combat(cue)

func _update_combat_cues() -> void:
	guard_cue.visible = router.guard_held
	var guard_material: StandardMaterial3D = guard_cue.material_override
	guard_material.albedo_color = Color(1.0, 1.0, 1.0, 1.0) if guard_flash_ticks > 0 else (Color(0.56, 0.80, 1.0, 0.8) if combat_ready("guard") else Color(0.9, 0.28, 0.22, 0.85))
	if guard_flash_ticks > 0: guard_flash_ticks -= 1
	ward_cue.visible = ward_ticks > 0
	var profile := Combat.attack(session.data.calling, attack_heavy)
	var show_attack: bool = attack_tick >= 0 and attack_tick < profile.windup
	attack_cue.visible = show_attack and not attack_heavy
	heavy_attack_cue.visible = show_attack and attack_heavy
	if heavy_attack_cue.visible:
		heavy_attack_cue.material_override.albedo_color = Combat.heavy_attack_colour(session.data)

func _build_avatar() -> void:
	avatar = Node3D.new()
	avatar.rotation.y = PI
	avatar.scale = Vector3.ONE * 0.68
	add_child(avatar)

	var model_path = "res://assets/kaykit/Knight.glb" if session.data.calling == "Fighter" else "res://assets/kaykit/Mage.glb"
	var model = load(model_path).instantiate()
	SkinnedModel.batch(model)
	avatar.add_child(model)
	AvatarOcclusion.attach(model)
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
	var melee := ["Melee_1H_Attack_Slice_Diagonal", "Melee_1H_Attack_Chop", "Melee_Blocking"]
	var ranged := ["Ranged_Magic_Shoot"]
	if "training" in session:
		if session.data.calling == "Fighter":
			melee.append_array(["Melee_Block_Attack", "Melee_2H_Attack_Spin", "Melee_1H_Attack_Stab", "Melee_Block"])
		else:
			ranged.append_array(["Ranged_Magic_Summon", "Ranged_Magic_Raise", "Ranged_Magic_Spellcasting"])
	_add_animations(library, "CombatMelee", melee)
	_add_animations(library, "CombatRanged", ranged)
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
	var profile := Combat.attack(session.data.calling, attack_heavy)
	var total_ticks: int = profile.windup + profile.active + profile.recovery
	var speed = animator.get_animation(clip).length * 60.0 / total_ticks
	animator.play(clip, 0.05, speed)

func _update_locomotion_animation(movement: Vector2) -> void:
	if attack_tick >= 0 or hit_reaction_ticks > 0 or (keeper and keeper.animation_ticks > 0):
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
	reset_keeper_effects()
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

func _update_camera(delta: float = 0.0) -> void:
	var in_room: bool = session.data.space != "surface" or world.is_indoors()
	if delta <= 0.0:
		camera_indoor = in_room
		camera_room_seconds = 0.0
		camera_room_progress = 1.0 if in_room else 0.0
		camera_ground_lift = 0.0
	elif in_room == camera_indoor:
		camera_room_seconds = 0.0
	else:
		# Require a committed step across the threshold before rotating the view.
		camera_room_seconds += delta
		if camera_room_seconds >= ROOM_CONFIRM_SECONDS:
			camera_indoor = in_room
			camera_room_seconds = 0.0
	var blend_target := 1.0 if camera_indoor else 0.0
	camera_room_progress = move_toward(camera_room_progress, blend_target, delta / ROOM_TRANSITION_SECONDS)
	var blend := smoothstep(0.0, 1.0, camera_room_progress)
	var focus := global_position + Vector3.UP
	var offset := OUTDOOR_OFFSET.slerp(INDOOR_OFFSET, blend)
	if delta > 0.0 and session.data.space == "surface":
		camera_ground_lift = _camera_clearance(focus, offset, delta)
	camera.global_position = focus + offset + Vector3.UP * camera_ground_lift
	var back := Vector3(offset.x, 0.0, offset.z).normalized()
	var look_ahead := OUTDOOR_LOOK_AHEAD * (1.0 - blend)
	camera.look_at(focus - back * look_ahead, Vector3.UP)
	camera.fov = lerpf(OUTDOOR_FOV, INDOOR_FOV, blend)

func _camera_clearance(focus: Vector3, offset: Vector3, delta: float) -> float:
	# Terrain can lift the rig. Buildings and props use visual occlusion cues.
	camera_ground_ray.from = focus
	camera_ground_ray.to = focus + offset
	var space := get_world_3d().direct_space_state
	if space.intersect_ray(camera_ground_ray).is_empty():
		return move_toward(camera_ground_lift, 0.0, 6.0 * delta)
	# Find a clear height without collapsing the viewing distance. Keep the
	# result independent of the previous frame so a hillside cannot cause bobbing.
	var run := Vector2(offset.x, offset.z).length()
	var low := 0.0
	var high := maxf(0.0, run * 1.65 - offset.y)
	for _probe in 4:
		var lift := (low + high) * 0.5
		camera_ground_ray.to = focus + offset + Vector3.UP * lift
		if space.intersect_ray(camera_ground_ray).is_empty():
			high = lift
		else:
			low = lift
	var clearance := high + 0.25
	return maxf(clearance, move_toward(camera_ground_lift, clearance, 6.0 * delta))

func _camera_ground_direction(input: Vector2) -> Vector3:
	var right := camera.global_basis.x
	var back := right.cross(Vector3.UP)
	return right * input.x + back * input.y

func combat_resource() -> String:
	return "Mana" if session.data.calling == "Mage" else "Focus"

func _resource_key() -> String:
	return "magicka" if session.data.calling == "Mage" else "stamina"

func combat_name(id: String) -> String:
	if id == "ability" and keeper:
		return KeeperAbilities.Training.SKILLS[keeper.selected()][0]
	match id:
		"primary", "heavy": return Combat.attack(session.data.calling, id == "heavy").name
		"ability": return Combat.ability_name(session.data, session.data.selected_ability)
		"guard": return "Guard"
	return ""

func combat_cost(id: String) -> int:
	if id == "ability" and keeper: return keeper.cost()
	match id:
		"primary", "heavy": return Combat.attack(session.data.calling, id == "heavy").cost
		"ability": return Combat.ability_cost(session.data, session.data.selected_ability)
		"guard": return Combat.guard_cost(session.data)
	return 0

func combat_ready(id: String) -> bool:
	if id == "ability" and keeper and not keeper.ready(): return false
	if id in ["primary", "heavy"] and (not session.data.weapon_ready or attack_tick >= 0): return false
	return int(session.data[_resource_key()]) >= combat_cost(id)

func _spend_resource(cost: int) -> bool:
	if cost == 0: return true
	var key := _resource_key()
	if int(session.data[key]) < cost: return false
	session.data[key] -= cost
	session.data.last_resource_spend = session.data.tick
	return true

func _spend_for_action(id: String) -> bool:
	var cost := combat_cost(id)
	if _spend_resource(cost): return true
	_combat_sound("empty")
	app.toast("%s needs more %s." % [combat_name(id), combat_resource()])
	return false

func action(id: String) -> void:
	match id:
		"jump":
			if is_on_floor() and not crouched and attack_tick < 0: velocity.y = 4.5
		"sprint": sprinting = not sprinting
		"crouch": _crouch()
		"ready":
			if attack_tick < 0: session.data.weapon_ready = not session.data.weapon_ready
		"primary", "heavy":
			if keeper and keeper.animation_ticks > 0: return
			if not session.data.weapon_ready:
				session.data.weapon_ready = true
				app.toast("Weapon readied. Press again for %s." % combat_name(id).to_lower())
				return
			if attack_tick >= 0 or not _spend_for_action(id): return
			attack_tick = 0
			attack_heavy = id == "heavy"
			attack_hits.clear()
			hit_reaction_ticks = 0
			_play_attack_animation()
			session.data.attack_serial += 1
		"ability":
			if keeper and keeper.selected() not in ["shove", "ward"]:
				keeper.cast()
				return
			if not _spend_for_action(id): return
			if (keeper and keeper.selected() == "shove") or (not keeper and session.data.selected_ability == 0):
				_combat_sound("shove")
				app.toast("You drive forward with a narrow shove." if combat_name("ability") == "Driving shove"
					else "A forceful shove breaks the enemy’s approach.")
				world.shove(action_origin(), facing_direction())
			else:
				_combat_sound("ward")
				ward_ticks = Combat.ward_duration(session.data)
				app.toast("You raise a quick ward." if combat_name("ability") == "Quick ward" else "You brace behind a brief ward.")
		"slot_1", "slot_2":
			session.data.selected_ability = 0 if id == "slot_1" else 1
			app.toast(combat_name("ability") + " equipped.")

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

func _process(_delta: float) -> void:
	if not app.has_method("death_gold_position"): return
	var point: Vector3 = app.death_gold_position()
	var nearby := point.is_finite() and position.distance_squared_to(point) < 120.0 * 120.0
	if not nearby:
		if is_instance_valid(death_gold_beacon): death_gold_beacon.hide()
		return
	if not is_instance_valid(death_gold_beacon):
		death_gold_beacon = DeathGoldBeacon.new()
		world.add_child(death_gold_beacon)
	death_gold_beacon.position = point
	death_gold_beacon.show()

func death_gold_focus(id: String) -> Dictionary:
	if not app.has_method("death_gold_position"): return {}
	var point: Vector3 = app.death_gold_position()
	if not point.is_finite() or position.distance_to(point) > DeathGold.RECOVERY_DISTANCE: return {}
	if not world.visible_between(action_origin(), world.to_global(point) + Vector3.UP * 0.35): return {}
	return {"id": id, "kind": "death_gold", "prompt": "Recover gold"}

func _physics_process(delta: float) -> void:
	if not app.playing() or not world.spawn_checked: return
	if keeper: keeper.tick()
	var stick: Vector2 = router.look()
	var movement: Vector2 = router.movement()
	if movement.length() < 0.1: sprinting = false
	if router.guard_held: sprinting = false
	var speed = 1.8 if crouched else (8.25 if sprinting else 5.25)
	var direction := _camera_ground_direction(movement)
	var aim = stick if stick.length() > 0.2 else movement
	if aim.length() > 0.1:
		var facing := _camera_ground_direction(aim)
		rotation.y = atan2(-facing.x, -facing.z)
	var ground_velocity := Vector2(velocity.x, velocity.z)
	ground_velocity = ground_velocity.move_toward(Vector2(direction.x, direction.z) * speed, 24.0 * delta)
	velocity.x = ground_velocity.x
	velocity.z = ground_velocity.y
	if not is_on_floor(): velocity.y -= 14 * delta
	move_and_slide()
	var is_campaign := world.has_method("is_campaign")
	var hazard: String = world.coastal_hazard(position) if is_campaign else ""
	if not hazard.is_empty():
		position = last_ground + Vector3.UP * 0.15
		velocity = Vector3.ZERO
		sprinting = false
		reset_physics_interpolation()
		app.toast(hazard)
	elif not is_campaign and position.y < -0.32 and session.data.space == "surface" and world.River.contains(world.river_profile, position):
		position = world.river_shore(position, last_ground.x)
		velocity = Vector3.ZERO
		sprinting = false
		last_ground = position
		reset_physics_interpolation()
		app.toast("The strong current sweeps you back to the bank. Use a bridge.")
	if is_on_floor() and hazard.is_empty(): last_ground = position
	_update_camera(delta)
	weapon.visible = session.data.weapon_ready
	_update_locomotion_animation(movement)
	_update_combat_cues()
	if hit_reaction_ticks > 0:
		hit_reaction_ticks -= 1
	if attack_tick >= 0:
		attack_tick += 1
		var profile := Combat.attack(session.data.calling, attack_heavy)
		if attack_tick == profile.windup: _combat_sound("cast" if session.data.calling == "Mage" else "swing")
		if attack_tick >= profile.windup and attack_tick < profile.windup + profile.active:
			if session.data.calling == "Mage":
				world.fire_bolt(action_origin(), facing_direction(), attack_heavy)
			else:
				world.melee(self, attack_heavy, attack_hits)
		if attack_tick >= profile.windup + profile.active + profile.recovery: attack_tick = -1
	if ward_ticks > 0: ward_ticks -= 1
	_update_lantern()
	session.data.position = [snappedf(position.x, 0.01), snappedf(position.y, 0.01), snappedf(position.z, 0.01)]
	session.data.yaw = rotation.y
	# Retain the saved legacy pitch for compatibility with older checkpoints.
	var bounded_district := not is_campaign and world.get("district_attachment") == null
	if position.y < -2.5 or (bounded_district and (abs(position.x) > 225 or abs(position.z) > 185)):
		app.defeat(last_ground)

func _update_lantern() -> void:
	lamp.visible = session.data.space in ["dungeon", "hush"] or (use_overland_lamp
		and (session.weather() != "Clear" or int(session.data.tick / 90) % 1440 > 1100))
	var has_lantern: bool = session.data.lantern
	if carried_lantern.visible == has_lantern: return
	carried_lantern.visible = has_lantern
	lamp.position = carried_lantern.position + Vector3.UP * 0.20 if has_lantern else Vector3(0, 1.3, 0)
	lamp.light_color = EvidenceProps.LANTERN_LIGHT if has_lantern else Color("e2dfc9")
	lamp.omni_range = 13.0 if has_lantern else 10.0
	lamp.light_energy = 1.05 if has_lantern else 0.82

func receive_damage(amount: int, attacker_position: Vector3) -> void:
	receive_strike(amount, attacker_position, null)


func receive_strike(amount: int, attacker_position: Vector3, attacker: Node3D) -> void:
	# Incoming damage is expressed in whole quarter-hearts. Reinforced armour
	# absorbs one quarter, but a successful damaging hit always costs at least one.
	if amount <= 0: return
	if keeper and keeper.defend(attacker): return
	var armour := 1 if int(session.data.armour) >= 5 else 0
	var damage := maxi(1, amount - armour - Combat.Loot.mitigation(session.data))
	var to_attacker = (attacker_position - global_position).normalized()
	var facing = -global_basis.z
	var frontal: bool = router.guard_held and facing.dot(to_attacker) > 0.1
	var blocked: bool = frontal and _spend_resource(combat_cost("guard"))
	if blocked:
		damage = maxi(1, ceili(float(damage) / 2.0))
		guard_flash_ticks = 10
	elif frontal:
		app.toast("Guard needs more " + combat_resource() + ".")
	_combat_sound("block" if blocked else "hurt")
	if ward_ticks > 0: damage = maxi(1, ceili(float(damage) / 2.0))
	session.data.hp = maxi(0, int(session.data.hp) - damage)
	app.hurt_flash()
	if session.data.hp > 0 and attack_tick < 0 and not router.guard_held:
		hit_reaction_ticks = 40
		animator.play("Hit_A", 0.05, 1.0)
	if session.data.hp <= 0: app.defeat(position if is_on_floor() else last_ground)

func safe_to_save() -> bool:
	return is_on_floor() and attack_tick < 0 and not world.hostiles_near(global_position, 9)
