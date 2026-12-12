extends RefCounted
## Only the authored campaign mounts this controller. Combat counters are
## simulation ticks and transient effects never enter a checkpoint.

const Training := preload("res://src/game/keeper_training.gd")
const FX := preload("res://src/combat/keeper_effects.gd")
const Ground := preload("res://src/world/campaign_pathfinder.gd")
const RECOVERY := {
	"bash": 80, "counter": 150, "whirlwind": 75, "guard": 285, "spectral": 86,
	"chain": 70, "mirror": 210, "frost": 265, "teleport": 50, "guardian": 420,
}
const ANIMATIONS := {
	"bash": "Melee_Block_Attack", "counter": "Melee_Block", "whirlwind": "Melee_2H_Attack_Spin",
	"guard": "Melee_Blocking", "spectral": "Melee_1H_Attack_Stab", "chain": "Ranged_Magic_Shoot",
	"mirror": "Ranged_Magic_Raise", "frost": "Ranged_Magic_Spellcasting",
	"teleport": "Ranged_Magic_Raise", "guardian": "Ranged_Magic_Summon",
}
const DURATION := {"counter": 120, "guard": 120, "mirror": 480, "frost": 240, "guardian": 360}

var player: CharacterBody3D
var active: Dictionary
var _recovery := {}
var _remaining := {}
var _effects := {}
var _counter_target: Node3D
var _notice := ""
var _prior: Dictionary
var _check_ticks := 0
var animation_ticks := 0


func _init(owner: CharacterBody3D) -> void:
	player = owner
	refresh()


func refresh() -> void:
	var session: RefCounted = player.session
	_prior = Training.progress(session)
	active = Training.loadout(session, _prior)
	# Ordinary attacks consume the same weapon bonuses as the existing
	# equipment cards. Only the chosen weapon belongs in the save.
	session.data.loot = Training.Loot.new_record()
	session.data.loot.owned = _prior.gear.duplicate()
	session.data.loot.owned.erase("")
	session.data.loot.equipped = active.gear
	FX.dress_weapon(player.weapon, active.gear)
	_notice = ""


func selected() -> String:
	return active[Training.SLOTS[player.session.data.selected_ability]]


func hint() -> String:
	var id := selected()
	if not RECOVERY.has(id): return ""
	var name: String = Training.SKILLS[id][0] if id != "guardian" else "Guardian"
	if _recovery.has(id):
		name += "  %d s" % ceili(float(_recovery[id]) / 60)
	return "%s  %s" % [player.router.hint("ability"), name]


func cost() -> int:
	return Training.cost(active, selected())


func ready() -> bool:
	return not _recovery.has(selected()) and animation_ticks == 0


func clear() -> void:
	for effect: Node3D in _effects.values():
		if is_instance_valid(effect): effect.queue_free()
	_effects.clear()
	_remaining.clear()
	_recovery.clear()
	_counter_target = null
	animation_ticks = 0


func _end(id: String) -> void:
	_remaining.erase(id)
	if _effects.has(id):
		_effects[id].queue_free()
		_effects.erase(id)


func _progress_notice() -> void:
	var now := Training.progress(player.session)
	if now.level != _prior.level or now.taught != _prior.taught or now.gear.size() != _prior.gear.size():
		_notice = "Keeper level %d" % now.level
		if now.taught and not _prior.taught:
			var skill: String = Training.MOVES[now.calling][2]
			_notice = "Iven taught you " + Training.SKILLS[skill][0]
		elif now.gear.size() > _prior.gear.size():
			_notice = Training.Loot.item(now.gear.back(), now.calling).name + " found"
		_prior = now
	if not _notice.is_empty() and player.app.notice_seconds <= 0.0 and not player.world.hostiles_near(player.global_position, 16):
		player.app.toast(_notice + "   ·   Journal → Keeper training")
		if is_instance_valid(player.app.audio): player.app.audio.feedback(true)
		_notice = ""


func tick() -> void:
	_check_ticks += 1
	if _check_ticks >= 30:
		_check_ticks = 0
		_progress_notice()
	if animation_ticks > 0: animation_ticks -= 1
	if _counter_target != null:
		if is_instance_valid(_counter_target) and _counter_target.hp > 0 and _visible(player.action_origin(), _counter_target):
			_hit(_counter_target, 52)
		_counter_target = null
	for id: String in _recovery.keys():
		_recovery[id] -= 1
		if _recovery[id] <= 0: _recovery.erase(id)
	for id: String in _remaining.keys():
		_remaining[id] -= 1
		if _remaining[id] <= 0:
			_end(id)
		elif id == "frost" and _remaining[id] % 30 == 0:
			_frost_pulse()
		elif id == "guardian" and _remaining[id] % 60 == 0:
			_guardian_strike()


func defend(attacker: Node3D) -> bool:
	if _remaining.has("guard"):
		player._combat_sound("block")
		FX.pulse(player, player.global_position, 1.65, FX.GOLD)
		return true
	if _remaining.has("mirror"):
		FX.pulse(player, _effects.mirror.global_position, 1.3, FX.MIST)
		_end("mirror")
		player._combat_sound("ward")
		player.app.toast("Your double shatters.")
		return true
	if not _remaining.has("counter"): return false
	_end("counter")
	player._combat_sound("block")
	# Retaliate on the next simulation tick. Killing a striker inside its own
	# attack callback would let its recovery transition overwrite death.
	# A hazard has no attacker. A bolt carries the identity of its caster
	# even when someone else stands closer to the impact.
	_counter_target = attacker if is_instance_valid(attacker) and attacker in player.world.enemies else null
	if _counter_target:
		FX.beam(player, player.action_origin(), _counter_target.global_position + Vector3.UP, FX.GOLD)
	player.app.toast("Parried!")
	return true


func _visible(origin: Vector3, enemy: Node3D) -> bool:
	return player.world.visible_between(origin, enemy.global_position + Vector3.UP)


func _nearest(point: Vector3, reach: float, excluded: Array, ahead: bool) -> Node3D:
	var best: Node3D
	var distance := reach * reach
	for enemy: Node3D in player.world.enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0 or enemy in excluded: continue
		var offset := enemy.global_position + Vector3.UP - point
		if offset.length_squared() > distance: continue
		if ahead and offset.normalized().dot(player.facing_direction()) < 0.55: continue
		if not _visible(point, enemy): continue
		best = enemy
		distance = offset.length_squared()
	return best


func _hit(enemy: Node3D, damage: int, stun := 0) -> void:
	var before: int = enemy.hp
	enemy.hit(Training.damage(active, damage), player.facing_direction() if stun > 0 else Vector3.ZERO)
	if stun > 0 and enemy.hp < before and enemy.hp > 0 and "stagger" in enemy:
		enemy.stagger = maxi(enemy.stagger, stun)


func _sweep(line: bool) -> void:
	var start: Vector3 = player.action_origin()
	var end: Vector3 = start + player.facing_direction() * 8
	if line:
		var ray := PhysicsRayQueryParameters3D.create(start, end, 1)
		var wall := player.get_world_3d().direct_space_state.intersect_ray(ray)
		if not wall.is_empty(): end = wall.position
		FX.beam(player, start, end, FX.MIST)
	else:
		FX.pulse(player, player.global_position, 4.0, FX.GOLD)
	for foe: Node3D in player.world.enemies.duplicate():
		if not is_instance_valid(foe) or foe.hp <= 0 or not _visible(start, foe): continue
		var centre := foe.global_position + Vector3.UP
		if line:
			if centre.distance_to(Geometry3D.get_closest_point_to_segment(centre, start, end)) <= 0.9:
				_hit(foe, 45)
		elif start.distance_to(centre) <= 4.0:
			_hit(foe, 33)


func _chain(target: Node3D) -> void:
	var start: Vector3 = player.action_origin()
	var struck := []
	for damage: int in [30, 23, 16]:
		if not target: break
		var finish := target.global_position + Vector3.UP
		FX.beam(player, start, finish, FX.FROST, true)
		struck.append(target)
		_hit(target, damage)
		start = finish
		target = _nearest(start, 6.5, struck, false)


func _frost_pulse() -> void:
	var origin: Vector3 = _effects.frost.global_position
	for foe: Node3D in player.world.enemies.duplicate():
		if not is_instance_valid(foe) or foe.hp <= 0 or origin.distance_to(foe.global_position) > 3.5: continue
		if not _visible(origin + Vector3.UP, foe): continue
		var before: int = foe.hp
		_hit(foe, 6)
		if foe.hp < before and foe.hp > 0 and "stagger" in foe:
			foe.stagger = maxi(foe.stagger, 12)


func _guardian_strike() -> void:
	var knight: Node3D = _effects.guardian
	var start := knight.global_position + Vector3.UP
	var foe := _nearest(start, 7.0, [], false)
	if not foe: return
	var offset := foe.global_position - knight.global_position
	knight.rotation.y = atan2(offset.x, offset.z)
	var animator := knight.get_node("Routine") as AnimationPlayer
	animator.play("Interact", 0.08, 2.0)
	animator.queue("Idle_A")
	FX.beam(player, start, foe.global_position + Vector3.UP, FX.FROST)
	_hit(foe, 12)


func _blink_point() -> Vector3:
	if not player.is_on_floor() or player.world.home: return Vector3.INF
	var probe := Ground.CollisionProbe.new(player.get_world_3d().direct_space_state, player.world.terrain)
	var point := probe.ground_at(player.global_position)
	if not point.is_finite(): return Vector3.INF
	var last := point
	var clear := PhysicsShapeQueryParameters3D.new()
	clear.collision_mask = 1
	clear.shape = player.capsule
	for i in 10:
		var next := probe.ground_step(last, last + player.facing_direction() * 0.5, last)
		if not next.is_finite() or not player.world.coastal_hazard(next).is_empty(): break
		clear.transform = Transform3D(Basis.IDENTITY, next + player.get_node("BodyShape").position)
		if not probe.space.intersect_shape(clear, 1).is_empty(): break
		last = next
	return last if point.distance_to(last) > 1.3 else Vector3.INF


func cast() -> void:
	var id := selected()
	if not ready():
		var seconds := ceili(float(_recovery.get(id, animation_ticks)) / 60)
		player.app.toast("%s ready in %d s." % [Training.SKILLS[id][0], seconds])
		return
	if player.attack_tick >= 0: return
	if not player.combat_ready("ability"):
		player._combat_sound("empty")
		player.app.toast("%s needs more %s." % [Training.SKILLS[id][0], player.combat_resource()])
		return
	var target: Node3D
	var landing := Vector3.INF
	if id in ["bash", "chain"]:
		target = _nearest(player.action_origin(), 3.0 if id == "bash" else 12.0, [], true)
		if not target:
			player.app.toast("Face a nearby foe.")
			return
	if id == "teleport":
		landing = _blink_point()
		if not landing.is_finite():
			player.app.toast("Face clear ground to teleport.")
			return
	if not player._spend_for_action("ability"): return
	_recovery[id] = RECOVERY[id]
	if DURATION.has(id):
		_end(id)
		_remaining[id] = DURATION[id]
	var clip: String = ANIMATIONS[id]
	animation_ticks = 28 if id in ["whirlwind", "frost", "guardian"] else 18
	player.animator.play(clip, 0.05, player.animator.get_animation(clip).length * 60.0 / animation_ticks)
	player.app.toast(Training.SKILLS[id][0] + ".")
	player._combat_sound("swing" if player.session.data.calling == "Fighter" else "cast")
	match id:
		"bash":
			FX.shield(player)
			_hit(target, 23, 60)
			FX.pulse(player, target.global_position, 0.9, FX.GOLD)
			player._combat_sound("shove")
		"counter", "guard":
			_effects[id] = FX.circle(player, 1.4 if id == "guard" else 1.0, FX.GOLD, true)
			player._combat_sound("ward")
		"whirlwind", "spectral": _sweep(id == "spectral")
		"chain": _chain(target)
		"frost":
			_effects.frost = FX.circle(player, 3.5, FX.FROST)
			_frost_pulse()
		"mirror": _effects.mirror = FX.spirit(player, false)
		"guardian":
			_effects.guardian = FX.spirit(player, true)
			_guardian_strike()
		"teleport":
			FX.pulse(player, player.global_position, 0.9, FX.MIST)
			player.global_position = landing
			player.last_ground = player.position
			player.velocity = Vector3.ZERO
			player.reset_physics_interpolation()
			FX.pulse(player, landing, 1.3, FX.MIST)
