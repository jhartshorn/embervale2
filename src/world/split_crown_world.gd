extends "res://src/world/campaign_world.gd"

const Interior = preload("res://src/world/split_crown_interior.gd")

var interior: Node3D
var layout: Dictionary


func _ready() -> void:
	var cave := Environment.new()
	cave.background_mode = Environment.BG_COLOR
	cave.background_color = Color("171b1b")
	cave.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cave.ambient_light_color = Color("a8b6af")
	cave.ambient_light_energy = 0.52
	environment = WorldEnvironment.new()
	environment.environment = cave
	add_child(environment)
	sunlight = DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-60.0, -35.0, 0.0)
	sunlight.light_color = Color("b9c8c6")
	sunlight.light_energy = 0.45
	sunlight.shadow_enabled = false
	add_child(sunlight)
	var saved := SplitCrown.active_record(session.data)
	var version := int(saved.version)
	layout = Interior.layout(saved.layout_seed, version)
	interior = Interior.build(self, saved.layout_seed, saved.shortcut_open, saved.practice_open,
		version, SplitCrown.site_name(saved))
	_spawn_player()
	call_deferred("_finish_spawn")


func _nearby_safe_position(_position: Vector3) -> Vector3:
	return Interior.ENTRY_POSE if _spawn_pose_is_safe(Interior.ENTRY_POSE) else Vector3.INF


func coastal_hazard(_position: Vector3) -> String:
	return ""


func is_indoors() -> bool:
	return true


func refresh_split_crown() -> void:
	var saved := SplitCrown.active_record(session.data)
	Interior.refresh(interior, saved.shortcut_open, saved.practice_open)


func map_landmarks() -> Array[Dictionary]:
	return [{"position": layout.targets.ascend.position, "name": "Surface stair"}]


func map_bounds() -> Rect2:
	var bounds := Rect2()
	for room: Dictionary in layout.rooms.values():
		var centre: Vector3 = room.center
		var size: Vector2 = room.size
		bounds = bounds.merge(Rect2(Vector2(centre.x, centre.z) - size * 0.5, size))
	return bounds


func _physics_process(delta: float) -> void:
	if not spawn_checked or not app.playing(): return
	_update_projectiles(delta)
	if int(session.data.tick) % 120 == 0 and player.safe_to_save():
		var ground: Vector3 = player.position
		session.data.last_safe_position = [ground.x, ground.y, ground.z]


func _process(_delta: float) -> void:
	if player != null: _update_bolt_marker()
