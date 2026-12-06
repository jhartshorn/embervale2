extends "res://src/world/campaign_world.gd"

const Interior = preload("res://src/world/split_crown_interior.gd")
const Trial = preload("res://src/game/split_crown_trial.gd")

var interior: Node3D
var layout: Dictionary
var trial_guardian: CampaignEnemies.CampaignEnemy
var guardian_room := Rect2()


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
	var trial: Dictionary = saved.get("trial", {})
	var version := int(saved.version)
	layout = Interior.layout(saved.layout_seed, version)
	interior = Interior.build(self, saved.layout_seed, saved.shortcut_open, saved.practice_open,
		version, SplitCrown.site_name(saved), trial)
	_spawn_player()
	if trial.get("kind") == Trial.GUARDIAN:
		_spawn_guardian(saved.layout_seed)
	call_deferred("_finish_spawn")


func _spawn_guardian(layout_seed: String) -> void:
	var site_id: String = session.data[SplitCrown.ACTIVE_FIELD]
	if Trial.guardian_defeated(session.data, site_id): return
	var room: Dictionary = layout.rooms.finale
	var centre: Vector3 = room.center
	var size: Vector2 = room.size
	guardian_room = Rect2(Vector2(centre.x, centre.z) - size * 0.5, size)
	var draw := SplitCrown.Generator.draw(layout_seed, "stone-circle-guardian-v1", "kind")
	var kind := "charger" if (draw & 1) != 0 else "skirmisher"
	if site_id != SplitCrown.ID and (draw & 2) != 0:
		kind = "troll" if (draw & 1) != 0 else "wraith"
	trial_guardian = CampaignEnemies.CampaignEnemy.new()
	trial_guardian.name = "BurialGuardian"
	trial_guardian.world = self
	trial_guardian.id = Trial.guardian_id(site_id)
	trial_guardian.kind = kind
	trial_guardian.visual_variant = "burial_guardian"
	trial_guardian.position = centre + Vector3.UP * 0.06
	trial_guardian.encounter_rules = self
	trial_guardian.protected_hit_message = "Enter the burial chamber to fight the guardian."
	add_child(trial_guardian)
	enemies.append(trial_guardian)


func in_shelter(position: Vector3) -> bool:
	# Crossing the chamber boundary ends pursuit and leaves the stair available.
	return not guardian_room.has_point(Vector2(position.x, position.z))


func can_pursue(origin: Vector3, target: Vector3) -> bool:
	return not in_shelter(origin) and not in_shelter(target)


func can_step(_origin: Vector3, target: Vector3, _retreating: bool = false) -> bool:
	# Keep the whole enemy capsule inside the chamber, even at open doorways.
	return guardian_room.grow(-0.35).has_point(Vector2(target.x, target.z))


func hostiles_near(position: Vector3, distance: float) -> bool:
	return not in_shelter(position) and super.hostiles_near(position, distance)


func _nearby_safe_position(_position: Vector3) -> Vector3:
	return Interior.ENTRY_POSE if _spawn_pose_is_safe(Interior.ENTRY_POSE) else Vector3.INF


func coastal_hazard(_position: Vector3) -> String:
	return ""


func is_indoors() -> bool:
	return true


func refresh_dungeon() -> void:
	var saved := SplitCrown.active_record(session.data)
	Interior.refresh(interior, saved.shortcut_open, saved.practice_open)
	Interior.refresh_trial(interior, saved.get("trial", {}))


func map_landmarks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = [{"position": layout.targets.ascend.position, "name": "Surface stair"}]
	if SplitCrown.active_record(session.data).shortcut_open:
		marks.append({"position": layout.shortcut_threshold, "name": "Return passage", "kind": "dungeon_shortcut"})
	return marks


func map_bounds() -> Rect2:
	var bounds := Rect2()
	for room: Dictionary in layout.rooms.values():
		var centre: Vector3 = room.center
		var size: Vector2 = room.size
		bounds = bounds.merge(Rect2(Vector2(centre.x, centre.z) - size * 0.5, size))
	return bounds


func _physics_process(delta: float) -> void:
	if not spawn_checked or not app.playing(): return
	MapExploration.observe(self)
	_update_projectiles(delta)
	if int(session.data.tick) % 120 == 0 and player.safe_to_save():
		var ground: Vector3 = player.position
		session.data.last_safe_position = [ground.x, ground.y, ground.z]


func _process(_delta: float) -> void:
	if player != null: _update_bolt_marker()
