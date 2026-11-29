extends Node3D

const Player = preload("res://src/player/player.gd")
const CampaignTerrain = preload("res://src/world/campaign_terrain.gd")

var app: Node
var session: RefCounted
var router: RefCounted
var player: CharacterBody3D
var terrain: Node3D
var spawn_checked = false
var evidence_focus: Node3D
var environment: WorldEnvironment
var sunlight: DirectionalLight3D
var rain: CPUParticles3D

func is_campaign() -> bool:
	return true

func _ready() -> void:
	_create_environment()
	terrain = CampaignTerrain.new()
	terrain.seed = session.manifest.seed
	var origin: Array = session.data.get("origin_chunk", [0, 0])
	terrain.origin_chunk_x = int(origin[0])
	terrain.origin_chunk_z = int(origin[1])
	session.data.origin_chunk = [terrain.origin_chunk_x, terrain.origin_chunk_z]
	add_child(terrain)
	var saved: Array = session.data.position
	var spawn = Vector3(saved[0], saved[1], saved[2])
	terrain.update_chunks(spawn)
	player = Player.new()
	player.app = app
	player.world = self
	player.session = session
	player.router = router
	add_child(player)
	terrain.focus = player
	call_deferred("_finish_spawn")

func _finish_spawn() -> void:
	await get_tree().physics_frame
	if not is_inside_tree(): return
	await get_tree().physics_frame
	if not is_inside_tree(): return
	var space = get_world_3d().direct_space_state
	var position = player.global_position
	var shape_query = PhysicsShapeQueryParameters3D.new()
	shape_query.shape = player.capsule
	shape_query.transform = Transform3D(Basis.IDENTITY, position + Vector3.UP * 0.9)
	shape_query.collision_mask = 1
	shape_query.exclude = [player.get_rid()]
	var blocked = not space.intersect_shape(shape_query).is_empty()
	var ground_query = PhysicsRayQueryParameters3D.create(position + Vector3.UP * 0.5, position - Vector3.UP * 2.0, 1)
	ground_query.exclude = [player.get_rid()]
	var ground = space.intersect_ray(ground_query)
	if blocked or ground.is_empty():
		var safe = _nearby_safe_position(position)
		if safe == Vector3.INF:
			app.toast("Could not find a safe place to resume this checkpoint.")
			return
		session.data.position = [safe.x, safe.y, safe.z]
		player.restore_pose()
		terrain.update_chunks(safe)
		app.autosave_pending = true
		app.toast("Your journey resumes on nearby solid ground.")
	spawn_checked = true

func _nearby_safe_position(position: Vector3) -> Vector3:
	var space = get_world_3d().direct_space_state
	for radius in [4.0, 8.0, 16.0, 32.0, 64.0, 96.0]:
		for index in 16:
			var angle = TAU * index / 16.0
			var x = position.x + cos(angle) * radius
			var z = position.z + sin(angle) * radius
			var height = terrain.height_at(x, z)
			var ray = PhysicsRayQueryParameters3D.create(Vector3(x, height + 20.0, z), Vector3(x, height - 20.0, z), 1)
			ray.exclude = [player.get_rid()]
			var hit = space.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.y - height) > 2.0 or hit.normal.y < 0.71: continue
			var safe: Vector3 = hit.position + Vector3.UP * 0.15
			var shape_query = PhysicsShapeQueryParameters3D.new()
			shape_query.shape = player.capsule
			shape_query.transform = Transform3D(Basis.IDENTITY, safe + Vector3.UP * 0.9)
			shape_query.collision_mask = 1
			shape_query.exclude = [player.get_rid()]
			if space.intersect_shape(shape_query).is_empty(): return safe
	return Vector3.INF

func _physics_process(_delta: float) -> void:
	if not spawn_checked or not app.playing(): return
	var old_position: Vector3 = player.position
	if absf(old_position.x) < 1024.0 and absf(old_position.z) < 1024.0: return
	var shift: Vector3 = terrain.rebase(old_position)
	var local_position: Vector3 = old_position - shift
	player.position = local_position
	terrain.update_chunks(local_position)
	player.last_ground -= shift
	player.camera.global_position -= shift
	player.reset_physics_interpolation()
	if rain != null:
		rain.position -= shift
		if rain.emitting: rain.restart()
	session.data.position = [local_position.x, local_position.y, local_position.z]
	var safe: Vector3 = player.last_ground
	session.data.last_safe_position = [safe.x, safe.y, safe.z]
	session.data.origin_chunk = [terrain.origin_chunk_x, terrain.origin_chunk_z]

func _create_environment() -> void:
	environment = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var atmosphere = ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("547f91")
	atmosphere.sky_horizon_color = Color("dfc694")
	atmosphere.ground_bottom_color = Color("333f34")
	atmosphere.ground_horizon_color = Color("b6aa80")
	sky.sky_material = atmosphere
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bac5b4")
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color("a6b4a3")
	env.fog_density = 0.003
	environment.environment = env
	add_child(environment)
	sunlight = DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-52, -42, 0)
	sunlight.light_color = Color("ffdda1")
	sunlight.light_energy = 0.7
	sunlight.shadow_enabled = true
	sunlight.directional_shadow_max_distance = 80
	add_child(sunlight)
	rain = CPUParticles3D.new()
	rain.amount = 192
	rain.lifetime = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(18, 0, 18)
	rain.direction = Vector3(0, -1, 0)
	rain.spread = 4.0
	rain.gravity = Vector3.ZERO
	rain.initial_velocity_min = 15.0
	rain.initial_velocity_max = 18.0
	rain.local_coords = false
	var streak = BoxMesh.new()
	streak.size = Vector3(0.035, 0.6, 0.03)
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.68, 0.81, 0.89, 0.58)
	streak.material = material
	rain.mesh = streak
	rain.particle_flag_align_y = true
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.emitting = false
	rain.hide()
	add_child(rain)

func _process(_delta: float) -> void:
	if player == null: return
	var minute = float(posmod(int(session.data.tick), 1440 * 90)) / 90.0
	var daylight = smoothstep(300.0, 390.0, minute) * (1.0 - smoothstep(1080.0, 1260.0, minute))
	var fog = 1.0 - smoothstep(330.0, 390.0, minute) * (1.0 - smoothstep(1170.0, 1230.0, minute))
	var raining: bool = session.weather() == "Rain"
	sunlight.light_energy = 0.10 + daylight * (0.36 if raining else 0.7)
	sunlight.rotation_degrees.x = -10 - daylight * 48
	environment.environment.ambient_light_energy = 0.32 + daylight * (0.18 if raining else 0.25)
	environment.environment.fog_density = lerpf(0.006 if raining else 0.003, 0.012, fog)
	var exposed = raining and not is_indoors()
	if exposed:
		rain.position = player.position + Vector3.UP * 8.0
		if not rain.emitting:
			rain.restart()
			rain.emitting = true
	elif rain.emitting:
		rain.emitting = false
	rain.visible = exposed

func is_indoors() -> bool:
	if not is_instance_valid(player): return false
	if _inside_inn(player.global_position): return true
	for group in ["campaign_fort_building", "campaign_watchtower"]:
		for building in get_tree().get_nodes_in_group(group):
			var offset: Vector3 = building.to_local(player.global_position)
			var radius = 1.4 if group == "campaign_watchtower" else 4.2
			if absf(offset.x) < radius and absf(offset.z) < radius and offset.y < 3.0: return true
	return false

func _inside_inn(position: Vector3) -> bool:
	for inn in get_tree().get_nodes_in_group("campaign_inn"):
		var offset: Vector3 = inn.to_local(position)
		if absf(offset.x) < 4.2 and absf(offset.z) < 4.2 and offset.y < 3.0: return true
	return false

func focused() -> Dictionary:
	return {}

func show_evidence_focus(_id: String) -> void:
	pass

func hostiles_near(_position: Vector3, _distance: float) -> bool:
	return false

func melee(_attacker: Node3D, _heavy: bool, _hits: Dictionary) -> void:
	pass

func shove(_origin: Vector3, _forward: Vector3) -> void:
	pass

func fire_bolt(_origin: Vector3, _forward: Vector3) -> void:
	pass
