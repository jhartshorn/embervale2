extends CharacterBody3D

var app: Node
var world: Node3D
var session: RefCounted
var router: RefCounted
var camera: Camera3D
var weapon: Node3D
var lamp: OmniLight3D
var capsule: CapsuleShape3D
var crouched = false
var sprinting = false
var attack_tick = -1
var attack_heavy = false
var attack_hits: Dictionary = {}
var ward_ticks = 0
var resource_cooldown = 0
var footstep_clock = 0.0
var last_ground = Vector3(-106, 0.1, -29)

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(35)
	var shape = CollisionShape3D.new()
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.33
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.875
	shape.name = "BodyShape"
	add_child(shape)
	camera = Camera3D.new()
	camera.position.y = 1.58
	camera.near = 0.08
	camera.far = 650
	camera.fov = float(router.settings.get("fov", 78))
	add_child(camera)
	camera.current = true
	lamp = OmniLight3D.new()
	lamp.position = Vector3(0, 1.3, 0)
	lamp.omni_range = 12
	lamp.light_color = Color("ffbd78")
	lamp.light_energy = 1.2
	add_child(lamp)
	weapon = Node3D.new()
	weapon.position = Vector3(0.36, -0.35, -0.65)
	camera.add_child(weapon)
	var material = StandardMaterial3D.new()
	material.albedo_color = Color("a3a8a1") if session.data.calling == "Fighter" else Color("a48955")
	material.metallic = 0.45
	var blade = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.065, 0.65, 0.035) if session.data.calling == "Fighter" else Vector3(0.055, 0.8, 0.055)
	blade.mesh = mesh
	blade.material_override = material
	weapon.add_child(blade)
	var grip = MeshInstance3D.new()
	var crosspiece = BoxMesh.new()
	crosspiece.size = Vector3(0.24, 0.035, 0.055)
	grip.mesh = crosspiece
	grip.position.y = -0.15
	grip.material_override = material
	weapon.add_child(grip)
	if session.data.calling == "Mage":
		var gem = MeshInstance3D.new()
		var crystal = SphereMesh.new()
		crystal.radius = 0.09
		crystal.height = 0.22
		gem.mesh = crystal
		gem.position.y = 0.45
		var glow = StandardMaterial3D.new()
		glow.albedo_color = Color("7ed8cb")
		glow.emission_enabled = true
		glow.emission = Color("378b87")
		gem.material_override = glow
		weapon.add_child(gem)
	restore_pose()

func restore_pose() -> void:
	var pos: Array = session.data.position
	position = Vector3(pos[0], pos[1], pos[2])
	rotation.y = float(session.data.yaw)
	camera.rotation.x = float(session.data.pitch)
	velocity = Vector3.ZERO
	attack_tick = -1
	reset_physics_interpolation()

func mouse_look(relative: Vector2) -> void:
	var sensitivity = float(router.settings.get("sensitivity", 1.0)) * 0.0022
	rotation.y -= relative.x * sensitivity
	camera.rotation.x = clampf(camera.rotation.x - relative.y * sensitivity * (-1 if router.settings.get("invert_y", false) else 1), -1.35, 1.35)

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
				app.toast("You need more " + key + ".")
				return
			session.data[key] -= cost
			resource_cooldown = 30
			session.data.last_resource_spend = session.data.tick
			attack_tick = 0
			attack_heavy = id == "heavy"
			attack_hits.clear()
			session.data.attack_serial += 1
		"ability":
			var key = "magicka" if session.data.calling == "Mage" else "stamina"
			if session.data[key] < 18: return
			session.data[key] -= 18
			resource_cooldown = 30
			session.data.last_resource_spend = session.data.tick
			if session.data.selected_ability == 0:
				world.shove(camera.global_position, -camera.global_basis.z)
				app.toast("A forceful shove breaks the enemy's approach.")
			else:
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

func _physics_process(delta: float) -> void:
	if not app.playing() or not world.spawn_checked: return
	var stick: Vector2 = router.look()
	rotation.y -= stick.x * delta * 2.2 * float(router.settings.get("sensitivity", 1.0))
	camera.rotation.x = clampf(camera.rotation.x - stick.y * delta * 1.8 * (-1 if router.settings.get("invert_y", false) else 1), -1.35, 1.35)
	var movement: Vector2 = router.movement()
	if movement.length() < 0.1: sprinting = false
	if router.guard_held: sprinting = false
	var speed = 1.8 if crouched else (5.5 if sprinting else 3.5)
	var direction = basis * Vector3(movement.x, 0, movement.y)
	velocity.x = move_toward(velocity.x, direction.x * speed, 24 * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, 24 * delta)
	if not is_on_floor(): velocity.y -= 14 * delta
	move_and_slide()
	if is_on_floor(): last_ground = position
	camera.position.y = lerpf(camera.position.y, 1.04 if crouched else 1.58, 12 * delta)
	if movement.length() > 0.2 and is_on_floor():
		footstep_clock += delta * speed
		camera.position.y += sin(footstep_clock * 9) * 0.007 * float(router.settings.get("bob", 1.0))
	weapon.visible = session.data.weapon_ready
	weapon.rotation.z = 0.0
	if attack_tick >= 0:
		attack_tick += 1
		var windup = 22 if attack_heavy else 11
		var active = 4 if attack_heavy else 3
		var recovery = 26 if attack_heavy else 14
		if session.data.calling == "Mage":
			windup = 15
			active = 1
			recovery = 20
		weapon.rotation.z = -sin(float(attack_tick) / float(windup + active + recovery) * PI) * 1.0
		if attack_tick >= windup and attack_tick < windup + active:
			if session.data.calling == "Mage":
				world.fire_bolt(camera.global_position - Vector3.UP * 0.12, -camera.global_basis.z)
			else:
				world.melee(self, attack_heavy, attack_hits)
		if attack_tick >= windup + active + recovery: attack_tick = -1
	if ward_ticks > 0: ward_ticks -= 1
	if resource_cooldown > 0: resource_cooldown -= 1
	lamp.visible = session.data.space == "dungeon" or session.weather() != "Clear" or int(session.data.tick / 90) % 1440 > 1100
	session.data.position = [snappedf(position.x, 0.01), snappedf(position.y, 0.01), snappedf(position.z, 0.01)]
	session.data.yaw = rotation.y
	session.data.pitch = camera.rotation.x
	if position.y < -2.5 or abs(position.x) > 225 or abs(position.z) > 185:
		session.data.position = [last_ground.x, last_ground.y, last_ground.z]
		app.defeat()

func receive_damage(amount: int, attacker_position: Vector3) -> void:
	var damage = maxi(1, amount - int(session.data.armour))
	var to_attacker = (attacker_position - global_position).normalized()
	var facing = -global_basis.z
	var key = "magicka" if session.data.calling == "Mage" else "stamina"
	if router.guard_held and facing.dot(to_attacker) > 0.1 and session.data[key] >= 12:
		session.data[key] -= 12
		damage = int(damage * 0.3)
		resource_cooldown = 30
		session.data.last_resource_spend = session.data.tick
	if ward_ticks > 0: damage = maxi(1, damage / 2)
	session.data.hp = maxi(0, int(session.data.hp) - damage)
	app.hurt_flash()
	if session.data.hp <= 0: app.defeat()

func safe_to_save() -> bool:
	return is_on_floor() and attack_tick < 0 and not world.hostiles_near(global_position, 9)
