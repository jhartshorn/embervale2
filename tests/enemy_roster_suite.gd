extends SceneTree

const CampaignEnemies = preload("res://src/world/campaign_enemies.gd")
const DistrictEncounters = preload("res://src/world/district_encounters.gd")
const CampaignSession = preload("res://src/game/campaign_session.gd")
const Night = preload("res://src/game/night_encounters.gd")
const KINDS = ["skirmisher", "charger", "goblin", "ogre", "troll", "wraith"]

class CombatApp extends Node:
	var audio: Node
	var autosave_pending := false
	var active := true
	func playing() -> bool: return active
	func toast(_message: String) -> void: pass

class Target extends CharacterBody3D:
	var damage := 0
	var camera: Camera3D

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 1
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.33
		capsule.height = 1.75
		var collider := CollisionShape3D.new()
		collider.shape = capsule
		collider.position.y = capsule.height * 0.5
		add_child(collider)

	func receive_damage(amount: int, _origin: Vector3) -> void:
		damage += amount

	func facing_direction() -> Vector3:
		return -global_basis.z

class Arena extends Node3D:
	var app := CombatApp.new()
	var session := CampaignSession.new("00000000")
	var player := Target.new()
	var terrain: Node3D
	var district_encounters: Node
	var enemies: Array = []
	var spawn_checked := true
	var navigation_ready := false
	var slope_degrees := 0.0
	var floor_width := 100.0

	func _ready() -> void:
		add_child(app)
		add_child(player)
		var slope := Vector3(0, 0, deg_to_rad(slope_degrees))
		solid(Basis.from_euler(slope) * Vector3(0, -0.25, 0), Vector3(floor_width, 0.5, 100), slope)

	func _physics_process(_delta: float) -> void:
		session.advance()

	func solid(at: Vector3, dimensions: Vector3, angles := Vector3.ZERO) -> void:
		var body := StaticBody3D.new()
		body.position = at
		body.rotation = angles
		var box := BoxShape3D.new()
		box.size = dimensions
		var collider := CollisionShape3D.new()
		collider.shape = box
		body.add_child(collider)
		add_child(body)

	func visible_between(from: Vector3, to: Vector3) -> bool:
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()

	func add_enemy(kind: String, id: String, at := Vector3(0.0, 0.08, 0.0), district := false,
			variant := "") -> CharacterBody3D:
		var actor: CharacterBody3D
		if district:
			actor = DistrictEncounters.Patrol.new()
			actor.nocturnal = true
		else:
			actor = CampaignEnemies.CampaignEnemy.new()
			actor.roaming = true
		actor.kind = kind
		actor.id = id
		actor.visual_variant = variant
		actor.world = self
		actor.position = at
		add_child(actor)
		enemies.append(actor)
		return actor

class OpenDistrict extends Node:
	func protected(_point: Vector3) -> bool: return false
	func sheltered(_point: Vector3) -> bool: return false

class NightRules extends Node:
	var last_night := true
	var dawn_grace := false
	func can_pursue(_origin: Vector3, _target: Vector3) -> bool: return true
	func can_step(_origin: Vector3, _target: Vector3, _retreating := false) -> bool: return true

class ProtectedCorridor extends OpenDistrict:
	func protected(point: Vector3) -> bool:
		return absf(point.x) > 0.5

	func sheltered(point: Vector3) -> bool:
		return protected(point)

	func can_pursue(origin: Vector3, target: Vector3) -> bool:
		return not protected(origin) and not protected(target)

	func can_step(origin: Vector3, target: Vector3, _retreating := false) -> bool:
		return can_pursue(origin, target)

var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("FAIL · ", message)

func frames(count: int) -> void:
	for frame in count: await physics_frame

func eventually_phase(enemy: CharacterBody3D, phase: String, frame_limit: int) -> bool:
	for frame in frame_limit:
		if enemy.phase == phase: return true
		await physics_frame
	return false

func new_arena(target: Vector3, district := false, slope_degrees := 0.0, floor_width := 100.0) -> Arena:
	var arena := Arena.new()
	arena.slope_degrees = slope_degrees
	arena.floor_width = floor_width
	root.add_child(arena)
	arena.player.position = target
	if district:
		arena.district_encounters = OpenDistrict.new()
		arena.add_child(arena.district_encounters)
	return arena

func dispose(arena: Arena) -> void:
	arena.queue_free()
	await process_frame

func check_roster() -> void:
	var arena := new_arena(Vector3(0, 0.08, 35))
	var models := {}
	var strengths := {}
	for index in KINDS.size():
		var kind: String = KINDS[index]
		var enemy := arena.add_enemy(kind, "roster/%s" % kind, Vector3(3 * index, 0.08, 0))
		check(enemy.animator != null and enemy.animator.has_animation(enemy.animator.current_animation),
			kind + " instantiates with an animated idle pose")
		check(enemy.hp > 0, kind + " spawns with health")
		strengths[enemy.hp] = true
		for actor_model: Node in enemy.mesh_root.find_children("*", "Node3D", true, false):
			if actor_model.scene_file_path.ends_with(".glb"): models[actor_model.scene_file_path] = true
	check(models.size() >= KINDS.size(), "six enemy types instantiate six distinct model scenes")
	check(strengths.size() >= 5, "spawn health distinguishes the roster's roles")
	await dispose(arena)

func check_featured_skeletons() -> void:
	for entry: Array in [["dawn_raider", "skirmisher", 1.62, 2.307949],
			["fane_guardian", "charger", 2.06, 2.635088],
			["surface_guardian", "charger", 1.92, 2.692618]]:
		var variant: String = entry[0]
		var arena := new_arena(Vector3(0, 0.08, 1.45))
		var enemy := arena.add_enemy(entry[1], "roster/" + variant, Vector3(0, 0.08, 0), false, variant)
		var ornaments := enemy.mesh_root.find_child("HeadOrnaments", true, false) as Node3D
		check(ornaments != null and ornaments.get_parent() is BoneAttachment3D and
			is_equal_approx(enemy.mesh_root.scale.y * float(entry[3]), float(entry[2])),
			variant + " uses its approved scale and mounts its costume to the skeleton")
		check(await eventually_phase(enemy, "windup", 45), variant + " plays its usual attack")
		if ornaments != null:
			var pose := ornaments.global_transform
			await frames(11)
			check(not ornaments.global_transform.is_equal_approx(pose), variant + " carries its costume through the attack")
		arena.app.active = false
		await frames(2)
		var position: float = enemy.animator.current_animation_position
		await frames(5)
		check(is_equal_approx(enemy.animator.current_animation_position, position),
			variant + " holds its attack pose during a pause")
		arena.app.active = true
		enemy.hit(enemy.hp)
		await frames(2)
		check(enemy.phase == "dead" and enemy.animator.current_animation == enemy._clip("death"),
			variant + " starts its defeat clip through the combat actor")
		await dispose(arena)

func check_campaign_boss_costumes() -> void:
	for entry: Array in [["gate_ogre", "ogre", "Attack"], ["burial_guardian", "skirmisher", "Attack"],
			["burial_guardian", "charger", "Attack"], ["burial_guardian", "troll", "Attack"],
			["burial_guardian", "wraith", "Cast"]]:
		var variant: String = entry[0]
		var kind: String = entry[1]
		var arena := new_arena(Vector3(0, 0.08, 1.45))
		var enemy := arena.add_enemy(kind, "roster/" + variant, Vector3(0, 0.08, 0), false, variant)
		check(enemy.animator.get_parent().scene_file_path == "res://assets/bosses/campaign/%s.glb" % variant,
			variant + " loads the authored model for " + kind)
		check(await eventually_phase(enemy, "windup", 45) and enemy.animator.current_animation == entry[2],
			variant + " plays the appropriate attack for " + kind)
		await dispose(arena)

func check_goblin() -> void:
	var arena := new_arena(Vector3(0, 0.08, 7))
	var goblin := arena.add_enemy("goblin", "roster/goblin")
	var lateral := 0.0
	for frame in 120:
		await physics_frame
		lateral = maxf(lateral, absf(goblin.position.x))
	check(lateral > 0.65, "goblin approaches from the side of a stationary player")
	check(await eventually_phase(goblin, "windup", 180), "goblin closes to attack after flanking")
	await dispose(arena)

func check_goblin_at_shelter(district: bool) -> void:
	var arena := new_arena(Vector3(0, 0.08, 7))
	var corridor := ProtectedCorridor.new()
	arena.add_child(corridor)
	if district: arena.district_encounters = corridor
	var goblin := arena.add_enemy("goblin", "roster/goblin", Vector3(0, 0.08, 0), district)
	if not district: goblin.encounter_rules = corridor
	var label := "district goblin" if district else "overland goblin"
	var furthest_side := 0.0
	for frame in 180:
		await physics_frame
		furthest_side = maxf(furthest_side, absf(goblin.global_position.x))
		if goblin.phase == "windup": break
	check(goblin.phase == "windup", label + " closes directly if both flanks cross into shelter")
	check(furthest_side <= 0.5, label + " stays outside protected ground while closing")
	await dispose(arena)

func check_goblin_on_walkway(district: bool) -> void:
	var arena := new_arena(Vector3(0, 0.08, 7), district, 0.0, 1.65)
	arena.position.y = 3.0
	var goblin := arena.add_enemy("goblin", "roster/goblin", Vector3(0, 0.08, 0), district)
	var label := "district goblin" if district else "overland goblin"
	check(await eventually_phase(goblin, "windup", 180), label + " closes directly on a walkway too narrow to flank")
	check(goblin.global_position.y > 2.8, label + " stays on the raised walkway")
	await dispose(arena)

func check_ogre(dodge: bool) -> void:
	var arena := new_arena(Vector3(0, 0.08, 1.65))
	var ogre := arena.add_enemy("ogre", "roster/ogre")
	var started := await eventually_phase(ogre, "windup", 70)
	check(started and ogre.telegraph.visible, "ogre shows its ground warning before the slam")
	if started:
		if dodge: arena.player.position.x = 5.0
		check(await eventually_phase(ogre, "recovery", 100), "ogre commits the slam even when the target steps away")
		check((arena.player.damage == 0) == dodge,
			"leaving the ogre's marked area avoids damage" if dodge else "staying in the ogre's marked area takes damage")
	await dispose(arena)

func check_ogre_on_slope() -> void:
	var slope_degrees := 18.0
	var arena := new_arena(Vector3(0, 0.08, 1.65), false, slope_degrees)
	var ogre := arena.add_enemy("ogre", "roster/ogre")
	var started := await eventually_phase(ogre, "windup", 70)
	check(started and ogre.telegraph.visible, "ogre warns before slamming on sloped ground")
	if started:
		var radius: float = ogre.combat_profile.reach
		var bounds: AABB = ogre.telegraph.global_transform * ogre.telegraph.get_aabb()
		var edge_height := radius * tan(deg_to_rad(slope_degrees))
		check(bounds.end.y >= edge_height and bounds.position.y <= -edge_height * 0.75,
			"slam warning stays above the uphill edge and follows the downhill edge")
	await dispose(arena)

func check_wraith(response: String, district := false) -> void:
	var arena := new_arena(Vector3(0, 0.08, 7), district)
	arena.session.data.tick = Night.DUSK_TICK + 1000
	var wraith := arena.add_enemy("wraith", "roster/wraith", Vector3(0, 0.08, 0), district)
	var started := await eventually_phase(wraith, "windup", 100)
	var label := "district wraith" if district else "overland wraith"
	check(started and wraith.position.distance_to(arena.player.position) > 4.0,
		label + " prepares a ranged attack outside melee distance")
	if started:
		if response == "dodge": arena.player.position.x = 3.0
		check(await eventually_phase(wraith, "recovery", 100), label + " releases the aimed attack")
		check(arena.player.damage == 0, label + " projectile takes time to travel")
		if response == "cover": arena.solid(Vector3(0, 1.1, 4.0), Vector3(3, 2.2, 0.6))
		await frames(55)
		match response:
			"dodge": check(arena.player.damage == 0, label + " bolt misses a player who moves across its aim")
			"cover": check(arena.player.damage == 0, label + " bolt stops at solid cover")
			_: check(arena.player.damage > 0, label + " bolt hits a player who holds position")
	await dispose(arena)

func check_wraith_dawn(district: bool) -> void:
	var arena := new_arena(Vector3(0, 0.08, 7), district)
	arena.session.data.tick = Night.DUSK_TICK + 1000
	var wraith := arena.add_enemy("wraith", "roster/wraith", Vector3(0, 0.08, 0), district)
	var rules := NightRules.new()
	arena.add_child(rules)
	if not district:
		wraith.night_patrol = true
		wraith.encounter_rules = rules
	var label := "district wraith" if district else "overland wraith"
	var fired := await eventually_phase(wraith, "recovery", 145)
	check(fired and is_instance_valid(wraith.bolt), label + " has a live bolt before withdrawing")
	if fired:
		arena.session.data.tick = Night.DAY_TICKS + Night.DAWN_TICK + Night.DAWN_GRACE_TICKS + 1
		rules.last_night = false
		if district: wraith.retiring = true
		await frames(55)
		check(wraith.phase == "return" and not is_instance_valid(wraith.bolt) and not wraith.telegraph.visible,
			label + " clears its bolt and warning when the dawn grace ends")
		check(arena.player.damage == 0, label + " cannot damage the player with its canceled bolt")
	await dispose(arena)

func check_troll() -> void:
	var arena := new_arena(Vector3(0, 0.08, 6))
	arena.session.data.tick = Night.DUSK_TICK + 1000
	var id := Night.enemy_id(Night.epoch(arena.session.data.tick), Vector2i.ZERO, 0)
	var troll := arena.add_enemy("troll", id)
	var full_health: int = troll.hp
	await frames(15)
	troll.hit(30)
	var hurt: int = troll.hp
	check(hurt < full_health and hurt > 0, "troll takes player damage")
	await frames(100)
	check(troll.hp == hurt, "troll keeps its wounds before regeneration starts")
	troll.hit(5)
	hurt = troll.hp
	await frames(100)
	check(troll.hp == hurt, "a follow-up strike delays troll regeneration again")
	await frames(175)
	check(troll.hp > hurt and troll.hp <= full_health, "an engaged troll regenerates back toward its maximum health")
	var healed: int = troll.hp
	arena.enemies.erase(troll)
	arena.remove_child(troll)
	troll.queue_free()
	troll = arena.add_enemy("troll", id)
	check(troll.hp == healed, "a recurring troll retains partially healed health after streaming out (%d → %d)" % [healed, troll.hp])
	await dispose(arena)

func _run() -> void:
	await check_roster()
	await check_featured_skeletons()
	await check_campaign_boss_costumes()
	await check_goblin()
	await check_goblin_at_shelter(false)
	await check_goblin_at_shelter(true)
	await check_goblin_on_walkway(false)
	await check_goblin_on_walkway(true)
	await check_ogre(false)
	await check_ogre(true)
	await check_ogre_on_slope()
	await check_wraith("wait")
	await check_wraith("dodge")
	await check_wraith("cover")
	await check_wraith("wait", true)
	await check_wraith_dawn(false)
	await check_wraith_dawn(true)
	await check_troll()
	print("ENEMY_ROSTER ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
