extends SceneTree

const Campaign = preload("res://src/app/campaign_app.gd")
const Session = preload("res://src/game/campaign_session.gd")
const Store = preload("res://src/save/campaign_store.gd")
const Enemies = preload("res://src/world/campaign_enemies.gd")
const District = preload("res://src/world/district_encounters.gd")
const Guard = preload("res://src/combat/settlement_guard.gd")
const Generator = preload("res://src/world/generator.gd")
const Night = preload("res://src/game/night_encounters.gd")
const ValleyRoutes = preload("res://src/world/valley_routes.gd")

class QuietCampaign extends Campaign:
	func _load_settings() -> void: settings.volume = 0.0
	func _save_settings() -> void: pass

class Driver extends Node:
	var audio: Node
	var autosave_pending := false
	func playing() -> bool: return true
	func toast(_message: String) -> void: pass

class Traveller extends CharacterBody3D:
	var damage := 0
	func receive_damage(amount: int, _origin: Vector3) -> void: damage += amount

class Shelter extends Node:
	var last_night := true
	func in_shelter(position: Vector3) -> bool: return Vector2(position.x, position.z).length() <= 12.0
	func protected(position: Vector3) -> bool: return in_shelter(position)
	func sheltered(position: Vector3) -> bool: return in_shelter(position)
	func can_pursue(origin: Vector3, target: Vector3) -> bool: return not in_shelter(origin) and not in_shelter(target)
	func can_step(_origin: Vector3, target: Vector3, _retreating: bool = false) -> bool: return not in_shelter(target)

class Field extends Node3D:
	var app: Node
	var session := Session.new("00000000", "Fighter", Session.PRIMARY_GEOGRAPHY)
	var player: CharacterBody3D
	var district_encounters: Node
	var enemies: Array = []
	var spawn_checked := true
	var navigation_ready := false
	var next_enemy_slot := 0
	func visible_between(a: Vector3, b: Vector3) -> bool:
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

var failures: Array[String] = []
var checks := 0
var game: Node
var cache := OS.get_cache_dir().path_join("embervale-guards-%d" % OS.get_process_id())


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition: return
	failures.append(label)
	printerr("FAIL · " + label)


func frames(count: int) -> void:
	for frame in count:
		if is_instance_valid(game) and game.system_paused:
			game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await physics_frame


func run() -> void:
	await check_population()
	await check_archery()
	await check_swords()
	await check_retaliation(false)
	await check_retaliation(true)
	await check_guarded_crossing()
	remove_cache(cache)
	print("SETTLEMENT_GUARDS_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)


func check_population() -> void:
	game = QuietCampaign.new()
	root.add_child(game)
	game.store = Store.new(cache)
	game._begin(Session.PRIMARY_GEOGRAPHY, "00000000")
	await frames(55)
	check(is_instance_valid(game.world.guard_manager), "the primary world owns a garrison")
	if is_instance_valid(game.world.guard_manager):
		check_roster("district/inn", 1, 1)
		var district: Node3D = game.world.district_content
		var village: Vector3 = Generator.position(district.session.manifest, "recipient")
		await travel_to(global_map_point(district.to_global(village)))
		check_roster("district/recipient", 1, 1)
		await travel_to(global_map_point(district.to_global(district.FORT_CENTER)))
		check_roster("district/fort", 3, 2)
		await travel_to(Vector2.ZERO)
		check_roster("town/0", 2, 1)
		await travel_to(Vector2(176, -54))
		check_roster("fort/176", 3, 2)
		await travel_to(ValleyRoutes.SITES.millfield.position)
		check_roster("valley/millfield", 1, 1)
		check_roster("valley/kilnward", 2, 2)
		# Load a checkpoint near the first natural rebase with a known origin.
		var terrain: Node3D = game.world.terrain
		var height: float = terrain.height_at(1018.0 - terrain._global_x(0.0), -terrain._global_z(0.0))
		game.session.data.origin_chunk = [0, 0]
		game.session.data.position = [1018.0, height + 0.15, 0.0]
		game.session.data.last_safe_position = game.session.data.position.duplicate()
		game._resume_journey()
		await frames(55)
		var before := check_roster("town/1024", 2, 1)
		var origin: int = game.world.terrain.origin_chunk_x
		await travel_to(Vector2(1032, 0))
		var after := check_roster("town/1024", 2, 1)
		check(game.world.terrain.origin_chunk_x > origin and before == after,
			"a retained town garrison keeps its actors through the floating-origin shift")
		var stable_ids := after.keys()
		await travel_to(Vector2(1510, 0))
		check(roster("town/1024").is_empty(), "travelling away unloads the garrison")
		await travel_to(Vector2(1032, 0))
		var rebuilt := check_roster("town/1024", 2, 1)
		check(rebuilt.keys() == stable_ids, "returning rebuilds the same guard roster without duplicates")
		check(game.world.guard_manager.guards.size() <= game.world.guard_manager.RESIDENT_LIMIT,
			"active garrisons stay within the resident limit")
	game.queue_free()
	await process_frame
	paused = false


func global_map_point(position: Vector3) -> Vector2:
	var terrain: Node3D = game.world.terrain
	return Vector2(terrain._global_x(position.x), terrain._global_z(position.z))


func travel_to(global_point: Vector2) -> void:
	var terrain: Node3D = game.world.terrain
	var local := global_point - Vector2(terrain._global_x(0.0), terrain._global_z(0.0))
	var position := Vector3(local.x, terrain.height_at(local.x, local.y) + 0.15, local.y)
	var player: CharacterBody3D = game.world.player
	player.position = position
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	terrain.update_chunks(position)
	await frames(55)


func roster(site: String) -> Dictionary:
	var selected := {}
	var guards: Dictionary = game.world.guard_manager.guards
	var keys := guards.keys()
	keys.sort()
	for id: String in keys:
		var guard: Node3D = guards[id]
		if id.begins_with("guard/" + site + "/") and is_instance_valid(guard): selected[id] = guard
	return selected


func check_roster(site: String, blades: int, bows: int) -> Dictionary:
	var selected := roster(site)
	var swords := 0
	var archers := 0
	var placed := true
	var armed := true
	for guard: Node3D in selected.values():
		swords += int(guard.weapon == "sword")
		archers += int(guard.weapon == "bow")
		placed = placed and guard.ready_for_duty and guard.defends(guard.global_position)
		armed = armed and guard.find_children("*", "BoneAttachment3D", true, false).any(
			func(hand: Node): return hand.get_child_count() > 0)
	check(swords == blades and archers == bows, "%s has %d sword guards and %d bow guards" % [site, blades, bows])
	check(placed and not selected.is_empty(), "%s guards stand on valid ground within their post" % site)
	check(armed and not selected.is_empty(), "%s guards have attached weapon models" % site)
	return selected


func make_field() -> Field:
	var field := Field.new()
	field.app = Driver.new()
	field.add_child(field.app)
	field.player = Traveller.new()
	field.player.position = Vector3(0, 0.06, 30)
	field.add_child(field.player)
	field.session.data.tick = Night.DUSK_TICK + 60
	root.add_child(field)
	wall(field, Vector3(0, -0.5, 0), Vector3(100, 1, 100))
	return field


func wall(field: Node3D, position: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = position
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	field.add_child(body)
	return body


func defender(field: Field, weapon: String, position: Vector3 = Vector3(0, 0.06, 0)) -> Node3D:
	var guard := Guard.new()
	guard.position = position
	guard.world = field
	guard.id = "guard/test/0"
	guard.weapon = weapon
	guard.site_center = Vector3.ZERO
	guard.site_radius = 12.0
	field.add_child(guard)
	return guard


func intruder(field: Field, position: Vector3, district: bool = false) -> Node3D:
	var enemy: Node3D = District.Patrol.new() if district else Enemies.CampaignEnemy.new()
	enemy.world = field
	enemy.id = Night.enemy_id_at(0, 900, 901, field.next_enemy_slot)
	field.next_enemy_slot += 1
	enemy.roaming = true
	enemy.position = position
	field.add_child(enemy)
	enemy.set_physics_process(false)
	field.enemies.append(enemy)
	return enemy


func check_archery() -> void:
	var field := make_field()
	var archer := defender(field, "bow")
	var enemy := intruder(field, Vector3(20.5, 0.06, 0))
	await frames(20)
	check(archer.ready_for_duty and not archer.can_engage(enemy), "archers ignore nearby mobs beyond their post")
	var cover := wall(field, Vector3(4, 2, 0), Vector3(1, 4, 24))
	enemy.position.x = 8.0
	var initial_hp: int = enemy.hp
	await frames(75)
	check(archer.defends(enemy.position) and enemy.hp == initial_hp, "archer does not hit a sheltered intruder through a wall")
	cover.queue_free()
	var saw_arrow := false
	var bow_hit := false
	for frame in 180:
		await physics_frame
		saw_arrow = saw_arrow or is_instance_valid(archer.arrow)
		if enemy.hp < initial_hp:
			bow_hit = archer.position.distance_to(enemy.position) > 4.0
			break
	check(saw_arrow and bow_hit, "archer shoots a physical arrow from outside sword reach once the intruder is visible")
	field.queue_free()
	await process_frame


func check_swords() -> void:
	var field := make_field()
	var guard := defender(field, "sword")
	var enemy := intruder(field, Vector3(5.5, 0.06, 0))
	var id: String = enemy.id
	var state: Dictionary = field.session.data
	var coin: int = state.coin
	var xp: int = state.progression.xp
	var loot: Dictionary = state.loot.duplicate(true)
	var approached := false
	for frame in 720:
		await physics_frame
		approached = approached or guard.position.x >= 1.5
		if not is_instance_valid(enemy) or enemy.hp <= 0: break
	check(approached and Night.health(state, id, 55) == 0 and not Night.can_spawn(state, id),
		"sword guard intercepts an intruder and records its defeat for the rest of the night")
	check(state.coin == coin and state.progression.xp == xp and state.loot == loot,
		"a guard kill does not reward the traveller")
	enemy = intruder(field, Vector3(20.5, 0.06, 0))
	await frames(30)
	check(not guard.can_engage(enemy) and guard.defends(guard.global_position), "sword guard does not chase beyond its post")
	enemy.position.x = 4.5
	guard.receive_damage(99, enemy.global_position)
	check(guard.hp == 0 and not guard.can_engage(enemy), "a downed guard leaves the fight")
	guard.rally = 0.02
	await frames(5)
	check(guard.hp > 0 and guard.can_engage(enemy), "the guard rallies and can defend the post again")
	field.queue_free()
	await process_frame


func check_retaliation(district: bool) -> void:
	var field := make_field()
	var guard := defender(field, "sword")
	await frames(20)
	var rules := Shelter.new()
	field.add_child(rules)
	field.district_encounters = rules
	var enemy := intruder(field, Vector3(1.4, 0.06, 0), district)
	if not district: enemy.encounter_rules = rules
	field.player.position = Vector3(2.6, 0.06, 0)
	var guard_hp: int = guard.hp
	var enemy_hp: int = enemy.hp
	enemy.hit_by_guard(1, guard)
	enemy.phase = "active"
	enemy.phase_tick = 0
	enemy.set_physics_process(true)
	await frames(5)
	var area := "district" if district else "overland"
	check(enemy.hp < enemy_hp and guard.hp < guard_hp and field.player.damage == 0,
		"an %s intruder retaliates against the guard and leaves the sheltered traveller alone" % area)
	field.queue_free()
	await process_frame


func check_guarded_crossing() -> void:
	var field := make_field()
	var guard := defender(field, "sword", Vector3(8.0, 0.06, 0))
	await frames(20)
	var rules := Shelter.new()
	field.add_child(rules)
	var enemy := intruder(field, Vector3(12.6, 0.06, 0))
	enemy.encounter_rules = rules
	enemy.hit_by_guard(1, guard)
	enemy.set_physics_process(true)
	await frames(25)
	check(rules.in_shelter(enemy.global_position), "an intruder can follow its active guard target into the defended area")
	field.queue_free()
	await process_frame


func remove_cache(directory: String) -> void:
	if not DirAccess.dir_exists_absolute(directory): return
	for file in DirAccess.get_files_at(directory): DirAccess.remove_absolute(directory.path_join(file))
	for child in DirAccess.get_directories_at(directory): remove_cache(directory.path_join(child))
	DirAccess.remove_absolute(directory)
