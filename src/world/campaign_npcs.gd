extends Node3D

# Residents are visual, nonblocking actors owned by their settlement's chunk.
# Their homes and time-based routes use the stable seed and settlement anchor.
const Generator = preload("res://src/world/generator.gd")
const Pathfinder = preload("res://src/world/campaign_pathfinder.gd")
const ValleyDressing = preload("res://src/world/valley_dressing.gd")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const MODELS = ["Ranger", "Rogue", "Barbarian", "Mage"]
const MODEL_SCENES = {
	"Ranger": preload("res://assets/kaykit/Ranger.glb"),
	"Rogue": preload("res://assets/kaykit/Rogue.glb"),
	"Barbarian": preload("res://assets/kaykit/Barbarian.glb"),
	"Mage": preload("res://assets/kaykit/Mage.glb"),
}
const TITLES = ["Traveller", "Villager", "Merchant"]
const GREETINGS = [
	"The road runs east and west through the valley.",
	"The inn is open to travellers.",
	"The weather changes quickly along these roads.",
]
const RESIDENT_RIGS = [
	[preload("res://assets/kaykit/Rig_Medium_General.glb"), [&"Idle_A"]],
	[preload("res://assets/kaykit/Rig_Medium_MovementBasic.glb"), [&"Walking_A", &"Running_A"]],
]

static var animation_library: AnimationLibrary

var terrain: Node3D
var home = Vector3.ZERO
var phase = 0.0
var actor_id = ""
var model_name = ""
var actor_title = ""
var greeting = ""
var animator: AnimationPlayer
var previous_position = Vector3.ZERO
var interaction: Area3D
var position_initialized = false
var navigation_ready = false
var spawn_check_started = false
var navigation_retry = 0.0
var route: Array[Vector3] = []
var route_target = Vector3.INF
var route_timer = 0.0

const WALK_SPEED = 1.4
const FLEE_SPEED = 3.0
const THREAT_RANGE = 9.0
const PATROL_SECONDS = 16.0

# Call once for each settlement in the chunk containing its town centre and
# world z=0. Coordinates passed to this method are in the current origin frame.
static func build(terrain_owner: Node3D, chunk: Node3D, local_town_x: float, global_town_x: int) -> void:
	var resident_script = load("res://src/world/campaign_npcs.gd")
	for index in 3:
		var npc = resident_script.new()
		var stable_id = "settlement/%d/resident/%d" % [global_town_x, index]
		var choice = Generator.draw(terrain_owner.seed, "campaign", stable_id)
		npc.terrain = terrain_owner
		npc.actor_id = stable_id
		npc.model_name = MODELS[choice % MODELS.size()]
		npc.actor_title = TITLES[index]
		npc.greeting = GREETINGS[index]
		npc.phase = float((choice >> 8) % 6284) / 1000.0
		var local_z = 16.0 + float(index) * 2.0 - float(terrain_owner.origin_chunk_z) * terrain_owner.CHUNK_SIZE
		npc.home = Vector3(local_town_x + (index - 1) * 10.0, 0.0, local_z)
		chunk.add_child(npc)

static func _library() -> AnimationLibrary:
	if animation_library != null: return animation_library
	animation_library = AnimationLibrary.new()
	for rig: Array in RESIDENT_RIGS:
		var scene: Node = rig[0].instantiate()
		var source := scene.get_node("AnimationPlayer") as AnimationPlayer
		for name: StringName in rig[1]:
			var clip := source.get_animation(name).duplicate(true) as Animation
			for track in range(clip.get_track_count() - 1, -1, -1):
				if not str(clip.track_get_path(track)).begins_with("Rig_Medium/Skeleton3D:"):
					clip.remove_track(track)
			clip.loop_mode = Animation.LOOP_LINEAR
			animation_library.add_animation(name, clip)
		scene.free()
	return animation_library

func _ready() -> void:
	name = "CampaignResident"
	add_to_group("campaign_npc")
	set_meta("npc_id", actor_id)
	position = home
	var visual = Node3D.new()
	visual.name = "NpcVisual"
	visual.scale = Vector3.ONE * 0.68
	# Character assets face in the opposite direction to movement yaw.
	visual.rotation.y = PI
	add_child(visual)
	var model: Node3D = MODEL_SCENES[model_name].instantiate()
	SkinnedModel.batch(model)
	visual.add_child(model)
	var regional: Color = ValleyDressing.COLORS[terrain.region_index(home.x, home.z)][1]
	ValleyDressing.tint_kit(model, Color.WHITE.lerp(regional, 0.22))
	animator = AnimationPlayer.new()
	model.add_child(animator)
	animator.add_animation_library("", _library())
	animator.play("Walking_A")
	var area = Area3D.new()
	interaction = area
	area.name = "Interaction"
	area.collision_layer = 8
	area.collision_mask = 0
	area.position = Vector3.UP
	area.set_meta("interaction", {"id": actor_id, "title": actor_title, "kind": "npc", "message": greeting})
	var collider = CollisionShape3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 0.85
	collider.shape = sphere
	area.add_child(collider)
	add_child(area)
	previous_position = position
	# Spread route searches for residents created in the same frame.
	route_timer = float(posmod(hash(actor_id), 75)) / 100.0
	_update_position(0.0)
	# Chunk geometry is still entering the physics space here. Do not show or
	# expose an interaction until a safe grounded spawn can be verified.
	visible = false
	interaction.collision_layer = 0
	call_deferred("_finish_spawn")

func _finish_spawn() -> void:
	await get_tree().physics_frame
	if not is_inside_tree(): return
	await get_tree().physics_frame
	if not is_inside_tree(): return
	spawn_check_started = true
	_try_safe_spawn()

func _try_safe_spawn() -> void:
	var safe: Vector3 = Pathfinder.nearest_safe_point(self, global_position, terrain, 6.0)
	if safe == Vector3.INF: return
	global_position = safe
	previous_position = position
	navigation_ready = true
	visible = true
	interaction.collision_layer = 8

func _update_position(delta: float) -> void:
	if not is_instance_valid(terrain): return
	var world = terrain.get_parent()
	if not is_instance_valid(world) or world.session == null: return
	# The saved clock selects a short round trip with a pause at each end.
	# All waypoints stay in the open square, clear of the houses and road.
	var clock = float(world.session.data.tick) / 60.0
	var cycle = fposmod(clock + phase / TAU * PATROL_SECONDS, PATROL_SECONDS)
	var progress: float
	if cycle < 5.0:
		progress = cycle / 5.0
	elif cycle < 8.0:
		progress = 1.0
	elif cycle < 13.0:
		progress = 1.0 - (cycle - 8.0) / 5.0
	else:
		progress = 0.0
	var target = home + Vector3(lerpf(-3.0, 3.0, progress), 0.0, lerpf(-1.0, 1.0, progress))
	var threat: Node3D
	var nearest = THREAT_RANGE
	if "enemies" in world:
		for enemy in world.enemies:
			if not is_instance_valid(enemy) or enemy.hp <= 0: continue
			var distance = Vector2(enemy.global_position.x - global_position.x, enemy.global_position.z - global_position.z).length()
			if distance < nearest:
				nearest = distance
				threat = enemy
	if threat != null:
		var away = Vector2(global_position.x - threat.global_position.x, global_position.z - threat.global_position.z).normalized()
		if away.length_squared() < 0.01: away = Vector2(1, 0)
		# Remain in the square even while avoiding a hostile.
		target.x = clampf(position.x + away.x * 4.0, home.x - 5.0, home.x + 5.0)
		target.z = clampf(position.z + away.y * 4.0, home.z - 3.0, home.z + 3.0)
	if not position_initialized:
		position = target
		position.y = terrain.height_at(global_position.x, global_position.z)
		position_initialized = true
	elif navigation_ready:
		_follow_target(get_parent_node_3d().to_global(target), (FLEE_SPEED if threat != null else WALK_SPEED), delta)
	var movement = Vector2(position.x - previous_position.x, position.z - previous_position.z)
	if movement.length_squared() > 0.000001:
		rotation.y = atan2(-movement.x, -movement.y)
		var clip = "Running_A" if threat != null else "Walking_A"
		if animator.current_animation != clip: animator.play(clip, 0.1)
	else:
		if animator.current_animation != "Idle_A": animator.play("Idle_A", 0.1)
		if is_instance_valid(world.player):
			var player_offset: Vector3 = world.player.global_position - global_position
			if Vector2(player_offset.x, player_offset.z).length() < 3.0:
				rotation.y = atan2(-player_offset.x, -player_offset.z)
	var message = greeting
	if threat != null:
		message = "Look out! There's danger nearby."
	elif int(world.session.data.tick / 90) % 1440 >= 1200:
		message = "It's late. Travel carefully."
	elif world.session.weather() == "Rain":
		message = "There's rain on the road. Stay warm."
	elif world.session.weather() == "Fog":
		message = "The fog makes the roads hard to see."
	interaction.set_meta("interaction", {"id": actor_id, "title": actor_title, "kind": "npc", "message": message})
	previous_position = position


func shift_origin(shift: Vector3) -> void:
	# Home and the previous pose follow the chunk. Pathfinding uses world poses.
	for index in route.size():
		route[index] -= shift
	if route_target.is_finite(): route_target -= shift

# Reuse routes while a goal moves gradually, and retry unsuccessful paths at a
# bounded rate. A failed query means wait safely; never walk through a wall.
func _follow_target(target: Vector3, speed: float, delta: float) -> void:
	route_timer -= delta
	if route_timer <= 0.0 and (route.is_empty() or route_target.distance_to(target) >= 1.0):
		route = Pathfinder.find_path(self, target, terrain, 24.0, 256)
		route_target = target
		route_timer = 0.75
	while not route.is_empty() and Vector2(global_position.x - route[0].x, global_position.z - route[0].z).length() < 0.12:
		route.pop_front()
	if route.is_empty(): return
	var next: Vector3 = route[0]
	var horizontal = Vector2(global_position.x, global_position.z).move_toward(Vector2(next.x, next.z), speed * delta)
	var step = Vector3(horizontal.x, global_position.y, horizontal.y)
	if not Pathfinder.segment_clear(self, global_position, step, terrain):
		route.clear()
		route_timer = 0.25
		return
	var grounded: Vector3 = Pathfinder.ground_at(self, step, terrain)
	if grounded == Vector3.INF:
		route.clear()
		route_timer = 0.25
		return
	global_position = grounded

func _physics_process(delta: float) -> void:
	if not navigation_ready:
		navigation_retry -= delta
		if spawn_check_started and navigation_retry <= 0.0:
			navigation_retry = 1.0
			_try_safe_spawn()
		return
	_update_position(delta)
