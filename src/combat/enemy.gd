extends CharacterBody3D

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
var anim_clock = 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var collider = CollisionShape3D.new()
	var shape = CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.55
	collider.shape = shape
	collider.position.y = 0.78
	add_child(collider)
	mesh_root = Node3D.new()
	add_child(mesh_root)
	var colour = Color("8a5d54") if kind == "skirmisher" else Color("727e75")
	world.actor_visual(mesh_root, colour, false)
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.6
	agent.target_desired_distance = 1.3
	add_child(agent)
	hp = int(world.session.data.enemy_hp.get(id, 55 if kind == "skirmisher" else 85))
	home = position

func _physics_process(delta: float) -> void:
	if not world.app.playing() or not world.spawn_checked: return
	if world.player == null: return
	anim_clock += delta
	mesh_root.position.y = sin(anim_clock * 4) * 0.04
	var target = world.player.global_position
	var distance = global_position.distance_to(target)
	var aware = distance < (17 if world.session.data.space == "dungeon" else 12)
	if stagger > 0:
		stagger -= 1
		velocity = Vector3.ZERO
		return
	phase_tick += 1
	if phase == "windup":
		mesh_root.rotation.z = sin(phase_tick * 0.12) * 0.18
		if phase_tick >= (32 if kind == "charger" else 22):
			phase = "active"
			phase_tick = 0
	elif phase == "active":
		if phase_tick == 1 and distance < 2.25 and world.visible_between(global_position + Vector3.UP, target + Vector3.UP):
			world.player.receive_damage(23 if kind == "charger" else 13, global_position)
		phase = "recovery"
		phase_tick = 0
	elif phase == "recovery":
		mesh_root.rotation.z = 0.0
		if phase_tick > 40:
			phase = "chase"
			phase_tick = 0
	else:
		if aware and distance < 1.85:
			phase = "windup"
			phase_tick = 0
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
	if phase == "windup":
		world.set_actor_colour(mesh_root, Color("bf7b4e"))
	else:
		world.set_actor_colour(mesh_root, Color("8a5d54") if kind == "skirmisher" else Color("727e75"))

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
	if hp <= 0: return
	hp = maxi(0, hp - amount)
	world.session.data.enemy_hp[id] = hp
	if push_direction.length() > 0:
		velocity += push_direction * 6
		stagger = 30
		phase = "recovery"
		phase_tick = 0
	if hp == 0:
		world.session.data.kills[id] = true
		world.session.data.coin += 4
		world.app.toast("The hollowed falls. +4 gold")
		world.enemies.erase(self)
		queue_free()
