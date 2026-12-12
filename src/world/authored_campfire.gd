extends Node3D

const Wayside := preload("res://src/world/clutter_wayside_accents.gd")
const TorchFlame := preload("res://src/world/torch_flame.gd")
const COLD_HEARTH := 2

var motion := 1.0
var ground_normal := Vector3.UP
var _flame: MeshInstance3D
var _light := OmniLight3D.new()
var _time := 0.0


func _ready() -> void:
	# The wayside hearth includes the kettle beside the ring of stones.
	var hearth := MeshInstance3D.new()
	hearth.mesh = Wayside.mesh(COLD_HEARTH)
	hearth.scale = Vector3.ONE * 1.25
	hearth.quaternion = Quaternion(Vector3.UP, ground_normal)
	hearth.position = hearth.quaternion * Vector3.RIGHT * 0.15
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.9
	hearth.material_override = paint
	add_child(hearth)
	_flame = TorchFlame.create(Vector3.UP * 0.12, 0.0)
	add_child(_flame)
	_light.position.y = 0.95
	_light.light_color = Color("ffae60")
	_light.light_energy = 1.5
	_light.omni_range = 6.0
	add_child(_light)
	set_process(motion > 0.0)


func _process(delta: float) -> void:
	_time += delta
	TorchFlame.update(_flame, _time, motion)
	_light.light_energy = 1.5 + motion * (0.08 * sin(_time * 6.4) + 0.04 * sin(_time * 11.1))
