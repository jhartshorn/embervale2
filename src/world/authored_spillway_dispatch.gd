extends Node3D
## The gauges are visible behind the spillway deck. They respond directly
## to the tide shutter, the spillway guard and the crew's evacuation.

const Quest = preload("res://src/game/authored_quest.gd")
const MILESTONES := [Quest.SEA_GATE_SHUTTER, Quest.SEA_GATE_DISPATCH, Quest.SEA_GATE_SPILLWAY]

var _levels: Array[MeshInstance3D]


func _ready() -> void:
	var stone := _material(Color("596d71"))
	var trim := _material(Color("b5895a"))
	var water := _material(Color("74b4b8"))
	_box(Vector3.UP * 0.34, Vector3(4.5, 0.82, 0.74), stone)
	_box(Vector3.UP * 0.76, Vector3(4.6, 0.17, 0.81), trim)
	for index in MILESTONES.size():
		var x := float(index - 1) * 1.42
		_box(Vector3(x, 1.53, -0.05), Vector3(1.30, 1.56, 0.36), stone)
		_box(Vector3(x, 2.29, -0.05), Vector3(1.32, 0.1, 0.42), trim)
		_levels.append(_box(Vector3(x, 0.87, 0.13), Vector3(1.11, 1, 0.29), water))


func set_quest_stage(stage: String) -> void:
	for index in _levels.size():
		var height := 0.13 if Quest.passed(stage, MILESTONES[index]) else 1.30
		_levels[index].scale.y = height
		_levels[index].position.y = 0.845 + height * 0.5


func _material(colour: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = colour
	finish.roughness = 0.8
	return finish


func _box(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var visual := MeshInstance3D.new()
	visual.position = at
	visual.mesh = box
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	return visual
