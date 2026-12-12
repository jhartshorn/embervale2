extends RefCounted

const Progression = preload("res://src/game/progression.gd")
const Loot = preload("res://src/game/loot.gd")

const QUICK_STRIKE = {
	"name": "Quick strike", "cost": 0, "damage": 18, "range": 2.3, "angle": 56.0,
	"windup": 11, "active": 3, "recovery": 14,
}
const HEAVY_CLEAVE = {
	"name": "Heavy cleave", "cost": 20, "damage": 32, "range": 2.8, "angle": 70.0,
	"windup": 22, "active": 4, "recovery": 26,
}
const STAFF_BOLT = {
	"name": "Staff bolt", "cost": 0, "damage": 20,
	"windup": 15, "active": 1, "recovery": 20, "speed": 25.0, "radius": 0.22,
}
const CHARGED_BOLT = {
	"name": "Charged bolt", "cost": 24, "damage": 36,
	"windup": 22, "active": 1, "recovery": 20, "speed": 29.0, "radius": 0.32,
}
const STAFF_COLOUR = Color("8ff5e8")
const CHARGED_COLOUR = Color("dfb1ff")
const ABILITY_COST = 18
const BASE_GUARD_COST = 12
const MIN_GUARD_COST = 6
const TRAINING_NOTICE = "You feel stronger. Training is available in Character."

static func attack(calling: String, heavy: bool) -> Dictionary:
	if calling == "Mage": return CHARGED_BOLT if heavy else STAFF_BOLT
	return HEAVY_CLEAVE if heavy else QUICK_STRIKE

static func _training(state: Dictionary, attribute: String) -> int:
	return Progression.gained_modifier(state.get("progression", {}), state.calling, attribute)

static func attack_damage(state: Dictionary, profile: Dictionary, attribute: String) -> int:
	var base := int(profile.damage) + _training(state, attribute) * 2
	return maxi(1, base + Loot.attack_bonus(state, base, int(profile.cost) > 0))

static func heavy_attack_colour(state: Dictionary) -> Color:
	match Loot.equipped_gear(state):
		"emberbound": return Color("ff753c")
		"stormbound": return Color("81c9ff")
	return CHARGED_COLOUR if state.calling == "Mage" else Color(1.0, 0.65, 0.24, 0.9)

static func guard_cost(state: Dictionary) -> int:
	return maxi(MIN_GUARD_COST, BASE_GUARD_COST - _training(state, "dex") * 2)

static func ward_duration(state: Dictionary) -> int:
	var ticks := 180 + _training(state, "int") * 30
	return roundi(ticks * 0.6) if _technique(state) == "quick_ward" else ticks

static func shove_reach(state: Dictionary) -> float:
	var reach := 5.0 + _training(state, "str") * 0.35
	return reach + 1.25 if _technique(state) == "driving_shove" else reach

static func _technique(state: Dictionary) -> String:
	return state.get("progression", {}).get("technique", "")

static func ability_name(state: Dictionary, slot: int) -> String:
	if slot == 0: return "Driving shove" if _technique(state) == "driving_shove" else "Shove"
	return "Quick ward" if _technique(state) == "quick_ward" else "Ward"

static func ability_cost(state: Dictionary, slot: int) -> int:
	return 11 if slot == 1 and _technique(state) == "quick_ward" else ABILITY_COST

static func melee(world: Node3D, attacker: Node3D, heavy: bool, hit_ids: Dictionary) -> void:
	if not heavy and not hit_ids.is_empty(): return
	var profile: Dictionary = HEAVY_CLEAVE if heavy else QUICK_STRIKE
	var origin: Vector3 = attacker.action_origin()
	var forward: Vector3 = attacker.facing_direction()
	var near_distance := INF
	var nearest: Node3D
	var threshold := cos(deg_to_rad(profile.angle))
	var damage := attack_damage(world.session.data, profile, "str")
	var progress: Dictionary = world.session.data.get("progression", {})
	var original_level := Progression.level(progress)
	var contacts := 0
	var defeated := false
	for enemy in world.enemies.duplicate():
		if not is_instance_valid(enemy) or enemy.hp <= 0 or hit_ids.has(enemy.id): continue
		var delta: Vector3 = enemy.global_position + Vector3.UP - origin
		var distance := delta.length()
		if distance > profile.range or forward.dot(delta.normalized()) < threshold: continue
		if not world.visible_between(origin, enemy.global_position + Vector3.UP): continue
		if heavy:
			hit_ids[enemy.id] = true
			var previous_hp: int = enemy.hp
			enemy.hit(damage)
			defeated = defeated or enemy.hp <= 0
			if enemy.hp < previous_hp: contacts += 1
		elif distance < near_distance:
			near_distance = distance
			nearest = enemy
	if nearest != null:
		hit_ids[nearest.id] = true
		var previous_hp: int = nearest.hp
		nearest.hit(damage)
		if nearest.hp < previous_hp: contacts += 1
		defeated = nearest.hp <= 0
	if Progression.level(progress) > original_level:
		world.app.toast(TRAINING_NOTICE)
	elif not defeated and nearest != null and contacts > 0:
		world.app.toast("Your strike lands.")
	elif not defeated and contacts > 0:
		world.app.toast("Your cleave hits several enemies." if contacts > 1 else "A heavy blow lands.")

static func shove(world: Node3D, origin: Vector3, forward: Vector3) -> void:
	var reach := shove_reach(world.session.data)
	var driving := _technique(world.session.data) == "driving_shove"
	var threshold := 0.85 if driving else 0.45
	var progress: Dictionary = world.session.data.get("progression", {})
	var original_level := Progression.level(progress)
	for enemy in world.enemies.duplicate():
		if not is_instance_valid(enemy) or enemy.hp <= 0: continue
		var delta: Vector3 = enemy.global_position + Vector3.UP - origin
		if delta.length() < reach and delta.normalized().dot(forward) > threshold and world.visible_between(origin, enemy.global_position + Vector3.UP):
			enemy.hit(20 if driving else 12, forward)
	if Progression.level(progress) > original_level: world.app.toast(TRAINING_NOTICE)

# The visible marker and both bolts use the same light aim assistance.
static func bolt_target(world: Node3D, origin: Vector3, forward: Vector3) -> Node3D:
	var enemy_target: Node3D
	var best := 0.93
	for enemy in world.enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0: continue
		var delta: Vector3 = enemy.global_position + Vector3.UP - origin
		var aim := delta.normalized().dot(forward)
		if aim > best and delta.length() < 24 and world.visible_between(origin, enemy.global_position + Vector3.UP):
			best = aim
			enemy_target = enemy
	return enemy_target

static func update_bolt_marker(world: Node3D) -> void:
	var marker: MeshInstance3D = world.bolt_target_marker
	var target_enemy: Node3D
	if world.app.playing() and world.session.data.calling == "Mage" and world.session.data.weapon_ready:
		target_enemy = bolt_target(world, world.player.action_origin(), world.player.facing_direction())
	if target_enemy == null:
		if marker != null: marker.hide()
		return
	if marker == null:
		marker = MeshInstance3D.new()
		marker.name = "BoltTargetMarker"
		var ring := TorusMesh.new()
		ring.inner_radius = 0.68
		ring.outer_radius = 0.77
		marker.mesh = ring
		marker.material_override = _flat_material(Color("7de8df"))
		world.add_child(marker)
		world.bolt_target_marker = marker
	marker.global_position = target_enemy.global_position + Vector3.UP * 0.08
	marker.show()

static func _flat_material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	return material

static func fire_bolt(world: Node3D, origin: Vector3, forward: Vector3, charged: bool) -> void:
	var direction := forward
	var target_enemy := bolt_target(world, origin, forward)
	if target_enemy != null: direction = (target_enemy.global_position + Vector3.UP - origin).normalized()
	var profile: Dictionary = CHARGED_BOLT if charged else STAFF_BOLT
	var node := MeshInstance3D.new()
	node.name = "ChargedBolt" if charged else "StaffBolt"
	var mesh := SphereMesh.new()
	mesh.radius = profile.radius
	mesh.height = profile.radius * 2.0
	node.mesh = mesh
	node.material_override = _flat_material(heavy_attack_colour(world.session.data) if charged else STAFF_COLOUR)
	world.add_child(node)
	node.global_position = origin
	if charged:
		node.look_at(origin + direction)
		node.scale.z = 2.0
	node.reset_physics_interpolation()
	world.projectiles.append({"node": node, "direction": direction, "life": 0,
		"speed": profile.speed, "damage": attack_damage(world.session.data, profile, "int")})

static func update_projectiles(world: Node3D, delta: float) -> void:
	if world.projectiles.is_empty(): return
	var space := world.get_world_3d().direct_space_state
	for bolt in world.projectiles.duplicate():
		if not is_instance_valid(bolt.node):
			world.projectiles.erase(bolt)
			continue
		var from: Vector3 = bolt.node.global_position
		var to: Vector3 = from + bolt.direction * delta * bolt.speed
		var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 2)
		var hit := space.intersect_ray(query)
		bolt.life += 1
		if not hit.is_empty() or bolt.life > 150:
			if not hit.is_empty() and hit.collider.has_method("hit"): hit.collider.hit(bolt.damage)
			bolt.node.queue_free()
			world.projectiles.erase(bolt)
		else:
			bolt.node.global_position = to
