extends Node3D

const Residents = preload("res://src/world/campaign_npcs.gd")
const ESCORT_SPEED := 3.0
const HOLD_SECONDS := 3.5

var world: Node3D
var crew := Node3D.new()
var sign_text: Label3D
var completion: Area3D
var animator: AnimationPlayer
var progress := 0.0
var plan := ""
var outcome := ""


static func finish_offset(assignment: String) -> Vector3:
	return Vector3(17, 0, 1.5) if assignment == "refuge" else Vector3(12, 0, 4)


func _ready() -> void:
	name = "ThornrestRelief"
	add_child(crew)
	var model: Node3D = Residents.MODEL_SCENES.Ranger.instantiate()
	model.scale = Vector3.ONE * 0.68
	crew.add_child(model)
	animator = AnimationPlayer.new()
	model.add_child(animator)
	animator.add_animation_library("", Residents._library())
	animator.play("Idle_A")
	completion = Area3D.new()
	completion.collision_mask = 0
	completion.monitoring = false
	completion.set_meta("interaction", {"kind": "thornrest_finish", "id": "thornrest_finish", "prompt": "Check the Thornrest crew"})
	var volume := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.85
	volume.shape = sphere
	completion.add_child(volume)
	add_child(completion)
	sign_text = Label3D.new()
	sign_text.position = Vector3.UP * 1.4
	sign_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_text.font_size = 27
	sign_text.pixel_size = 0.012
	sign_text.outline_size = 9
	sign_text.modulate = Color("f6dc9c")
	completion.add_child(sign_text)
	refresh()


func refresh() -> void:
	var record: Dictionary = world.session.data.get("thornrest_work", {})
	var next_plan: String = record.get("plan", "")
	var next_outcome: String = record.get("outcome", "")
	if next_plan != plan or next_outcome != outcome:
		progress = 1.0 if next_outcome == "completed" else 0.0
		plan = next_plan
		outcome = next_outcome
	var target := _ground(finish_offset(plan))
	completion.position = target + Vector3.UP
	completion.collision_layer = 8 if outcome.is_empty() and not plan.is_empty() else 0
	crew.visible = outcome.is_empty() or outcome == "completed"
	_place_crew()
	_update_sign()


func ready_to_finish() -> bool:
	return outcome.is_empty() and not plan.is_empty() and progress >= 1.0


func _physics_process(delta: float) -> void:
	if not world.spawn_checked or not world.app.playing() or plan.is_empty() or not outcome.is_empty(): return
	var player: Vector3 = to_local(world.player.global_position)
	var destination := finish_offset(plan)
	var player_feet := Vector2(player.x, player.z)
	var crew_feet := Vector2(crew.position.x, crew.position.z)
	var finish := Vector2(destination.x, destination.z)
	var moving := false
	if progress < 1.0:
		if plan == "refuge":
			var close := player_feet.distance_to(crew_feet) <= 7.0
			var ahead := player.x > crew.position.x + 0.8 or player_feet.distance_to(finish) <= 2.8
			moving = close and ahead
			if moving: progress = minf(1.0, progress + delta * ESCORT_SPEED / 14.0)
		else:
			moving = player_feet.distance_to(finish) <= 3.5
			if moving: progress = minf(1.0, progress + delta / HOLD_SECONDS)
	var clip := "Walking_A" if moving else "Idle_A"
	if animator.current_animation != clip: animator.play(clip, 0.15)
	if moving:
		_place_crew()
		_update_sign()


func _place_crew() -> void:
	var start := Vector3(3.0, 0, -0.5)
	var finish := finish_offset(plan) + Vector3(0, 0, -1.6)
	crew.position = _ground(start.lerp(finish, progress))
	crew.rotation.y = -PI / 2.0


func _ground(point: Vector3) -> Vector3:
	var actual := to_global(point)
	point.y = world.terrain.height_at(actual.x, actual.z) - global_position.y
	return point


func _update_sign() -> void:
	match outcome:
		"completed":
			sign_text.text = "THORNREST · FAMILIES IN SHELTER" if plan == "refuge" else "THORNREST · ROAD HELD"
		"failed", "withdrawn":
			sign_text.text = "THORNREST · CREW HAS FALLEN BACK"
		_:
			if plan == "refuge":
				sign_text.text = "THORNREST SHELTER · CHECK THE CREW" if ready_to_finish() else "THORNREST SHELTER · STAY CLOSE"
			else:
				sign_text.text = "THORNREST · CHECK THE ROAD" if ready_to_finish() else "THORNREST · HOLD HERE  %d s" % ceili((1.0 - progress) * HOLD_SECONDS)
