extends "res://src/world/campaign_world.gd"

const Mine = preload("res://src/game/abandoned_mine.gd")
const Interior = preload("res://src/world/abandoned_mine_interior.gd")
const SteamVent = preload("res://src/world/mine_steam_vent.gd")

class MineGuard extends CampaignEnemies.CampaignEnemy:
	var room: String

	func hit(amount: int, push_direction: Vector3 = Vector3.ZERO) -> void:
		if hp <= 0: return
		super.hit(amount, push_direction)
		if hp == 0: world.clear_guard_room(room)


var interior: Node3D
var layout: Dictionary
var steam_vent: SteamVent
var guards: Dictionary[String, CampaignEnemies.CampaignEnemy] = {}


func _ready() -> void:
	var workings := Environment.new()
	workings.background_mode = Environment.BG_COLOR
	workings.background_color = Color("161d1d")
	workings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	workings.ambient_light_color = Color("a9bfb9")
	workings.ambient_light_energy = 0.53
	environment = WorldEnvironment.new()
	environment.environment = workings
	add_child(environment)
	sunlight = DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-60.0, -35.0, 0.0)
	sunlight.light_color = Color("d4e1da")
	sunlight.light_energy = 0.42
	sunlight.shadow_enabled = false
	add_child(sunlight)
	var saved := Mine.active_record(session.data)
	layout = Interior.layout(saved.layout_seed)
	var lead := ValleyActivities.mine_lead_record(session.data)
	var shift_kit: bool = lead.get("site_id") == session.data[Mine.ACTIVE_FIELD]
	interior = Interior.build(self, saved.layout_seed, saved, saved.name, shift_kit)
	var pipe: Vector3 = layout.rooms.flooded.center
	var axis: Vector3 = (layout.rooms.terminal.center - pipe).normalized()
	steam_vent = SteamVent.new()
	steam_vent.position = pipe + axis * 0.42
	steam_vent.rotation.y = atan2(axis.x, axis.z)
	add_child(steam_vent)
	_sync_steam(saved)
	_spawn_player()
	_spawn_guards(saved)
	call_deferred("_finish_spawn")


func _spawn_guards(saved: Dictionary) -> void:
	var draw := Mine.Generator.draw(saved.layout_seed, "mine-guards-v1", "kinds")
	var kinds := {"pump_a": "goblin" if draw & 1 else "skirmisher",
		"pump_b": "wraith" if draw & 2 else "charger"}
	for room: String in Mine.GUARD_ROOMS:
		if saved[room]: continue
		var guard := MineGuard.new()
		guard.world = self
		guard.room = room
		guard.kind = kinds[room]
		guard.id = Mine.guard_id(session.data[Mine.ACTIVE_FIELD], room)
		guard.position = layout.rooms[room].center + Vector3.UP * 0.06
		guard.encounter_rules = self
		guard.protected_hit_message = "Step into the junction to fight the mine guards."
		add_child(guard)
		guards[room] = guard
		enemies.append(guard)


func clear_guard_room(room: String) -> void:
	# Reuse the persisted pump flags so an old save never loses a cleared room.
	Mine.active_record(session.data)[room] = true
	guards.erase(room)
	refresh_dungeon()


func in_shelter(point: Vector3) -> bool:
	# The entrance tunnel remains a safe retreat from either side of the loop.
	return point.z > layout.rooms.junction.center.z + layout.rooms.junction.size.y * 0.5


func can_pursue(_origin: Vector3, target: Vector3) -> bool:
	return not in_shelter(target)


func can_step(_origin: Vector3, target: Vector3, _retreating: bool = false) -> bool:
	return not in_shelter(target + Vector3.BACK * 0.35)


func hostiles_near(point: Vector3, distance: float) -> bool:
	return not in_shelter(point) and super.hostiles_near(point, distance)


func _nearby_safe_position(_position: Vector3) -> Vector3:
	return Interior.ENTRY_POSE if _spawn_pose_is_safe(Interior.ENTRY_POSE) else Vector3.INF


func coastal_hazard(_position: Vector3) -> String:
	return ""


func is_indoors() -> bool:
	return true


func refresh_dungeon() -> void:
	var saved := Mine.active_record(session.data)
	Interior.refresh(interior, saved)
	_sync_steam(saved)


func _sync_steam(saved: Dictionary) -> void:
	steam_vent.set_enabled(Mine.pumps_started(saved) == 2 and not saved.shortcut_open)


func map_landmarks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = [{"position": layout.targets.ascend.position, "name": "Mine entrance"}]
	var saved := Mine.active_record(session.data)
	if saved.shortcut_open:
		marks.append({"position": layout.shortcut_threshold, "name": "Service gallery", "kind": "dungeon_shortcut"})
	elif Mine.pumps_started(saved) == 2:
		marks.append({"position": layout.targets.complete.position, "name": "Service gallery lever", "kind": "dungeon_objective"})
	else:
		for guard in guards.values():
			marks.append({"position": guard.global_position, "name": "Mine guard", "kind": "dungeon_objective"})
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
	var last_phase := steam_vent.phase
	var traveller_position: Vector3 = player.global_position
	var scalded := steam_vent.advance(delta, traveller_position)
	if last_phase != steam_vent.phase and app.audio != null \
			and traveller_position.distance_squared_to(steam_vent.global_position) < 18.0 * 18.0:
		if steam_vent.phase == SteamVent.Phase.WARNING:
			app.audio.combat("steam_warning", steam_vent.global_position)
		elif steam_vent.phase == SteamVent.Phase.BURST:
			app.audio.combat("steam_burst", steam_vent.global_position)
	if scalded:
		player.receive_damage(1, steam_vent.global_position)
		if int(session.data.hp) > 0: app.toast("The steam scalds you. The side lanes are clear.")
	if int(session.data.tick) % 120 == 0 and player.safe_to_save():
		var ground: Vector3 = player.position
		session.data.last_safe_position = [ground.x, ground.y, ground.z]


func _process(_delta: float) -> void:
	if player != null: _update_bolt_marker()
