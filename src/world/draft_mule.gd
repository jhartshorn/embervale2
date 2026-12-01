extends Node3D

const MODEL := preload("res://assets/scenery/draft-mule/Donkey.glb")
const IDLE := &"Idle"
const WALK := &"Walk"
const MODEL_SCALE := 0.40
const PACE_METRES_PER_SECOND := 1.6

var animator: AnimationPlayer
var skeleton: Skeleton3D
var shoulder_bone: int
var collar: MeshInstance3D
var traces: MultiMesh
var pace := 0.0
var still_time := 1.0

func _ready() -> void:
	name = "DraftMule"
	var model := MODEL.instantiate() as Node3D
	# Both the donkey and the installed wagon shafts point along local +Z.
	model.position = Vector3(0.0, 0.0, 2.42)
	model.scale = Vector3.ONE * MODEL_SCALE
	add_child(model)
	animator = model.get_node("AnimationPlayer")
	skeleton = model.get_node("RootNode/AnimalArmature/Skeleton3D")
	shoulder_bone = skeleton.find_bone("Torso3")
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in [IDLE, WALK]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animator.play(IDLE)
	_build_harness()
	animator.advance(0.0)
	_update_harness()

func update_gait(distance: float, delta: float, advancing: bool) -> void:
	if not advancing or delta <= 0.0:
		return
	# Freight advances on the quest simulation tick. A short grace period
	# prevents zero-distance render frames from restarting the walking clip.
	still_time = 0.0 if distance > 0.001 else still_time + delta
	var moving := still_time < 0.12
	var clip := WALK if moving else IDLE
	if animator.current_animation != clip:
		animator.play(clip, 0.16)
	var instantaneous_pace := minf(distance / delta, 7.0)
	pace = lerpf(pace, instantaneous_pace, 1.0 - exp(-delta * 12.0))
	animator.speed_scale = clampf(pace / PACE_METRES_PER_SECOND, 0.40, 2.3) if moving else 1.0
	animator.advance(delta)
	_update_harness()

func _build_harness() -> void:
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("604633")
	leather.roughness = 1.0
	var collar_material := StandardMaterial3D.new()
	collar_material.vertex_color_use_as_albedo = true
	collar_material.roughness = 1.0
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_collar_box(surface, Vector3(0.39, 0.055, 0.14), Vector3(0.0, 0.19, 0.025), 0.0, Color("846747"))
	for x in [-0.18, 0.18]:
		_add_collar_box(surface, Vector3(0.045, 0.31, 0.076), Vector3(x, 0.045, 0.055), -0.17, leather.albedo_color)
	collar = MeshInstance3D.new()
	collar.name = "Collar"
	collar.mesh = surface.commit()
	collar.material_override = collar_material
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(collar)
	var strap := BoxMesh.new()
	strap.size = Vector3(0.035, 0.04, 1.0)
	strap.material = leather
	traces = MultiMesh.new()
	traces.transform_format = MultiMesh.TRANSFORM_3D
	traces.mesh = strap
	traces.instance_count = 2
	traces.custom_aabb = AABB(Vector3(-0.8, 0.0, 1.9), Vector3(1.6, 1.2, 1.3))
	var trace_batch := MultiMeshInstance3D.new()
	trace_batch.name = "Traces"
	trace_batch.multimesh = traces
	trace_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trace_batch)

func _add_collar_box(surface: SurfaceTool, size: Vector3, offset: Vector3, angle: float, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.surface_get_arrays(0)
	var rotation := Basis(Vector3.RIGHT, angle)
	for index in arrays[Mesh.ARRAY_INDEX]:
		surface.set_normal(rotation * arrays[Mesh.ARRAY_NORMAL][index])
		surface.set_color(color)
		surface.add_vertex(rotation * arrays[Mesh.ARRAY_VERTEX][index] + offset)

func _update_harness() -> void:
	var shoulder := skeleton.global_transform * skeleton.get_bone_global_pose(shoulder_bone).origin
	collar.position = to_local(shoulder)
	for index in traces.instance_count:
		var side := -1.0 if index == 0 else 1.0
		var shaft_tip := Vector3(side * 0.72, 0.12, 1.99)
		var collar_end := collar.position + Vector3(side * 0.19, -0.035, 0.05)
		var direction := collar_end - shaft_tip
		var span := Basis.looking_at(direction) * Basis.from_scale(Vector3(1.0, 1.0, direction.length()))
		traces.set_instance_transform(index, Transform3D(span, shaft_tip.lerp(collar_end, 0.5)))
