extends Node3D

const Pathfinder = preload("res://src/world/campaign_pathfinder.gd")
const Residents = preload("res://src/world/campaign_npcs.gd")
const SkinnedModel = preload("res://src/player/skinned_model.gd")
const Knight = preload("res://assets/kaykit/Knight.glb")
const Ranger = preload("res://assets/kaykit/Ranger.glb")
const Sword = preload("res://assets/kaykit/sword_1handed.gltf")
const MELEE_CLIP = &"Melee_1H_Attack_Slice_Diagonal"
const DRAW_CLIP = &"Ranged_Bow_Draw"
const RELEASE_CLIP = &"Ranged_Bow_Release"
const RIGS = [
	[preload("res://assets/kaykit/Rig_Medium_General.glb"), [&"Hit_A", &"Death_A"]],
	[preload("res://assets/kaykit/Rig_Medium_CombatMelee.glb"), [MELEE_CLIP]],
	[preload("res://assets/kaykit/Rig_Medium_CombatRanged.glb"), [DRAW_CLIP, RELEASE_CLIP]],
]
const WEAPONS = {
	"sword": {"reach": 2.2, "windup": 0.34, "recovery": 0.68, "damage": 19},
	"bow": {"reach": 19.0, "windup": 0.48, "recovery": 1.02, "damage": 15},
}
const MAX_HP = 14
const RALLY_SECONDS = 18.0
const DEFENCE_APRON = 7.0
const ARROW_SPEED = 29.0
const SIGHT_HEIGHT = Vector3.UP * 0.9
const PATROL_SPEED = 1.3
const INTERCEPT_SPEED = 3.4

static var combat_library: AnimationLibrary
static var arrow_mesh: BoxMesh
static var bow_mesh: ArrayMesh
static var bow_string: StandardMaterial3D

var world: Node3D
var id := ""
var weapon := "sword"
var site_center := Vector3.ZERO
var site_radius := 0.0
var square_site := false
var home := Vector3.ZERO
var hp := MAX_HP
var ready_for_duty := false

var animator: AnimationPlayer
var profile: Dictionary
var opponent: Node3D
var scan_delay := 0.0
var windup := 0.0
var recovery := 0.0
var rally := 0.0
var hurt_time := 0.0
var patrol_offset := 0.0
var route: Array[Vector3] = []
var route_goal := Vector3.INF
var route_delay := 0.0
var arrow: MeshInstance3D
var arrow_direction := Vector3.ZERO
var arrow_remaining := 0.0


func _ready() -> void:
	home = global_position
	profile = WEAPONS[weapon]
	patrol_offset = float(posmod(hash(id), 1600)) / 100.0
	scan_delay = fmod(patrol_offset, 0.25)
	route_delay = fmod(patrol_offset, 0.7)
	add_to_group("settlement_guard")
	_build_visual()
	hide()


func defends(point: Vector3) -> bool:
	var offset := Vector2(point.x - site_center.x, point.z - site_center.z)
	var reach := site_radius + DEFENCE_APRON
	if square_site: return maxf(absf(offset.x), absf(offset.y)) <= reach
	return offset.length_squared() <= reach * reach


func can_engage(enemy: Variant) -> bool:
	return (ready_for_duty and hp > 0 and not is_queued_for_deletion() and is_instance_valid(enemy)
		and enemy.is_inside_tree() and enemy.has_method("hit_by_guard") and enemy.get("roaming") == true
		and int(enemy.get("hp")) > 0 and defends(enemy.global_position))


func receive_damage(amount: int, _origin: Vector3) -> void:
	if not ready_for_duty or hp <= 0 or amount <= 0: return
	hp = maxi(0, hp - amount)
	if hp == 0:
		opponent = null
		windup = 0.0
		route.clear()
		rally = RALLY_SECONDS
		_play_combat(&"Death_A")
	elif windup <= 0.0:
		hurt_time = 0.22
		_play_combat(&"Hit_A")


func shift_origin(shift: Vector3) -> void:
	global_position -= shift
	home -= shift
	site_center -= shift
	if route_goal.is_finite(): route_goal -= shift
	for index in route.size(): route[index] -= shift
	if is_instance_valid(arrow):
		arrow.global_position -= shift
		arrow.reset_physics_interpolation()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if not world.spawn_checked or not world.app.playing(): return
	if not ready_for_duty:
		_ground_post(delta)
		return
	_advance_arrow(delta)
	if hp == 0:
		rally -= delta
		if rally <= 0.0:
			hp = MAX_HP
			recovery = 0.0
			_play_motion(&"Idle_A")
		return
	if windup > 0.0:
		windup -= delta
		if windup <= 0.0:
			recovery = profile.recovery
			if _can_strike(opponent): _strike(opponent)
		return
	if hurt_time > 0.0:
		hurt_time -= delta
		return
	if recovery > 0.0:
		recovery -= delta
		return

	scan_delay -= delta
	if scan_delay <= 0.0:
		scan_delay = 0.25
		_select_opponent()
	if can_engage(opponent):
		if _can_strike(opponent):
			_face(opponent.global_position)
			windup = profile.windup
			_play_combat(DRAW_CLIP if weapon == "bow" else MELEE_CLIP, windup + (0.0 if weapon == "bow" else 0.24))
		else:
			_move_toward(opponent.global_position, INTERCEPT_SPEED, delta)
		return

	var clock := float(world.session.data.tick) / 60.0 + patrol_offset
	var side := 1.0 if fposmod(clock, 16.0) < 8.0 else -1.0
	_move_toward(home + Vector3(2.0, 0.0, 1.0) * side, PATROL_SPEED, delta)


func _ground_post(delta: float) -> void:
	scan_delay -= delta
	if scan_delay > 0.0: return
	scan_delay = 1.0
	var grounded := Pathfinder.nearest_safe_point(self, home, world.get("terrain"), 4.5)
	if grounded == Vector3.INF or not defends(grounded): return
	global_position = grounded
	home = grounded
	ready_for_duty = true
	show()
	reset_physics_interpolation()


func _select_opponent() -> void:
	var nearest := INF
	var selected: Node3D
	for enemy in world.enemies:
		if not can_engage(enemy): continue
		var distance := global_position.distance_squared_to(enemy.global_position)
		if distance < nearest:
			nearest = distance
			selected = enemy
	if selected != opponent:
		route.clear()
		route_delay = 0.0
		opponent = selected


func _can_strike(enemy: Variant) -> bool:
	return can_engage(enemy) and global_position.distance_squared_to(enemy.global_position) <= float(profile.reach) ** 2 \
		and world.visible_between(global_position + SIGHT_HEIGHT, enemy.global_position + SIGHT_HEIGHT)


func _strike(enemy: Node3D) -> void:
	_face(enemy.global_position)
	if weapon == "sword":
		enemy.hit_by_guard(int(profile.damage), self)
		return
	_play_combat(RELEASE_CLIP)
	if is_instance_valid(arrow): return
	var launch := global_position + SIGHT_HEIGHT
	var aim := enemy.global_position + SIGHT_HEIGHT - launch
	if aim.length_squared() < 0.001: return
	arrow_direction = aim.normalized()
	arrow = MeshInstance3D.new()
	arrow.name = "GuardArrow"
	arrow.mesh = arrow_mesh
	arrow.material_override = bow_string
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arrow.top_level = true
	add_child(arrow)
	arrow.global_position = launch
	var arrow_up := Vector3.RIGHT if absf(arrow_direction.y) > 0.99 else Vector3.UP
	arrow.look_at(launch + arrow_direction, arrow_up)
	arrow.reset_physics_interpolation()
	arrow_remaining = float(profile.reach) + 2.0


func _advance_arrow(delta: float) -> void:
	if not is_instance_valid(arrow): return
	var travel := minf(arrow_remaining, ARROW_SPEED * delta)
	var start := arrow.global_position
	var finish := start + arrow_direction * travel
	var query := PhysicsRayQueryParameters3D.create(start, finish, 1 | 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	arrow_remaining -= travel
	if not hit.is_empty() or arrow_remaining <= 0.0:
		var enemy := hit.get("collider") as Node3D
		if can_engage(enemy): enemy.hit_by_guard(int(profile.damage), self)
		arrow.queue_free()
		arrow = null
		return
	arrow.global_position = finish


func _move_toward(goal: Vector3, speed: float, delta: float) -> void:
	route_delay -= delta
	if Vector2(goal.x - global_position.x, goal.z - global_position.z).length_squared() < 0.12:
		_play_motion(&"Idle_A")
		return
	var terrain: Node3D = world.get("terrain")
	if route_delay <= 0.0 and (route.is_empty() or route_goal.distance_squared_to(goal) > 1.0):
		route = Pathfinder.find_path(self, goal, terrain)
		route_goal = goal
		route_delay = 0.7
	while not route.is_empty() and Vector2(route[0].x - global_position.x, route[0].z - global_position.z).length_squared() < 0.04:
		route.pop_front()
	if route.is_empty():
		_play_motion(&"Idle_A")
		return
	var waypoint := route[0]
	var horizontal := Vector2(global_position.x, global_position.z).move_toward(Vector2(waypoint.x, waypoint.z), speed * delta)
	var step := Vector3(horizontal.x, global_position.y, horizontal.y)
	var grounded := Pathfinder.ground_at(self, step, terrain)
	if grounded == Vector3.INF or not defends(grounded) or not Pathfinder.segment_clear(self, global_position, grounded, terrain):
		route.clear()
		_play_motion(&"Idle_A")
		return
	_face(grounded)
	global_position = grounded
	_play_motion(&"Running_A" if speed == INTERCEPT_SPEED else &"Walking_A")


func _face(point: Vector3) -> void:
	var offset := point - global_position
	if Vector2(offset.x, offset.z).length_squared() > 0.00001:
		rotation.y = atan2(-offset.x, -offset.z)


func _play_motion(clip: StringName) -> void:
	if animator.current_animation != clip or not animator.is_playing(): animator.play(clip, 0.12)


func _play_combat(clip: StringName, duration: float = 0.0) -> void:
	var key := StringName("guard/" + String(clip))
	var speed := animator.get_animation(key).length / duration if duration > 0.0 else 1.0
	animator.play(key, 0.08, speed)


func _build_visual() -> void:
	var visual := Node3D.new()
	visual.rotation.y = PI
	visual.scale = Vector3.ONE * 0.68
	add_child(visual)
	var model := (Ranger if weapon == "bow" else Knight).instantiate() as Node3D
	SkinnedModel.batch(model)
	visual.add_child(model)
	var skeleton := model.get_node("Rig_Medium/Skeleton3D") as Skeleton3D
	var hand := BoneAttachment3D.new()
	hand.bone_name = &"handslot.l" if weapon == "bow" else &"handslot.r"
	skeleton.add_child(hand)
	if weapon == "bow": _build_bow(hand)
	else: hand.add_child(Sword.instantiate())
	animator = AnimationPlayer.new()
	model.add_child(animator)
	animator.add_animation_library(&"", Residents._library())
	animator.add_animation_library(&"guard", _attack_library())
	_play_motion(&"Idle_A")


static func _attack_library() -> AnimationLibrary:
	if combat_library != null: return combat_library
	combat_library = AnimationLibrary.new()
	for rig: Array in RIGS:
		var scene: Node = rig[0].instantiate()
		var source := scene.get_node("AnimationPlayer") as AnimationPlayer
		for clip_name: StringName in rig[1]:
			var clip := source.get_animation(clip_name).duplicate(true) as Animation
			for track in range(clip.get_track_count() - 1, -1, -1):
				if not str(clip.track_get_path(track)).begins_with("Rig_Medium/Skeleton3D:"): clip.remove_track(track)
			combat_library.add_animation(clip_name, clip)
		scene.free()
	return combat_library


static func _build_bow(hand: BoneAttachment3D) -> void:
	if bow_mesh == null: _make_bow_mesh()
	var bow := MeshInstance3D.new()
	bow.name = "Bow"
	bow.mesh = bow_mesh
	bow.position.z = 0.18
	hand.add_child(bow)


static func _make_bow_mesh() -> void:
	var bow_wood := StandardMaterial3D.new()
	bow_wood.albedo_color = Color("8b532d")
	bow_string = StandardMaterial3D.new()
	bow_string.albedo_color = Color("f2daa0")
	arrow_mesh = BoxMesh.new()
	arrow_mesh.size = Vector3(0.035, 0.035, 0.55)
	var points := PackedVector3Array([
		Vector3(0.0, -0.81, 0.20), Vector3(0.0, -0.54, -0.02), Vector3(0.0, -0.25, -0.18),
		Vector3(0.0, 0.25, -0.18), Vector3(0.0, 0.54, -0.02), Vector3(0.0, 0.81, 0.20),
	])
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	wood.set_material(bow_wood)
	for index in range(1, points.size()):
		_append_bow_segment(wood, points[index - 1], points[index], 0.071)
	bow_mesh = wood.commit()
	var string := SurfaceTool.new()
	string.begin(Mesh.PRIMITIVE_TRIANGLES)
	string.set_material(bow_string)
	_append_bow_segment(string, points[0], points[points.size() - 1], 0.015)
	string.commit(bow_mesh)


static func _append_bow_segment(surface: SurfaceTool, start: Vector3, finish: Vector3, width: float) -> void:
	var branch := BoxMesh.new()
	branch.size = Vector3(width, start.distance_to(finish) + width * 0.2, width)
	var direction := finish - start
	var angle := atan2(direction.z, direction.y)
	surface.append_from(branch, 0, Transform3D(Basis(Vector3.RIGHT, angle), (start + finish) * 0.5))
