extends Node3D

const MODEL = preload("res://assets/bosses/story/listener.glb")
const RELAY_OFFSET = Vector3(4.4, 0, -1.4)
const MODEL_SCALE = 2.78 / 2.83110
const GLOW_ENERGY = 1.0

var figure: Node3D
var aperture: BaseMaterial3D
var cloth_shards: Array[MeshInstance3D] = []
var shard_origins: Array[Vector3] = []
var phase := 0.0
var motion := 1.0:
	set(value):
		motion = clampf(value, 0.0, 1.0)
		if not is_instance_valid(figure): return
		set_process(motion > 0.0)
		_apply_motion()


func _ready() -> void:
	name = "ListenerPresence"
	figure = MODEL.instantiate() as Node3D
	figure.scale = Vector3.ONE * MODEL_SCALE
	add_child(figure)
	for part: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if String(part.name).begins_with("Drifting cloth splinter"):
			cloth_shards.append(part)
			shard_origins.append(part.position)
		elif String(part.name) == "Faceless aperture":
			aperture = part.get_active_material(0).duplicate() as BaseMaterial3D
			part.set_surface_override_material(0, aperture)
	set_process(motion > 0.0)
	_apply_motion()


func _process(delta: float) -> void:
	phase = fposmod(phase + delta * 1.15, TAU * 2.0)
	_apply_motion()


func _apply_motion() -> void:
	figure.position.y = sin(phase) * 0.11 * motion
	figure.rotation.y = sin(phase * 0.5) * 0.095 * motion
	for index in cloth_shards.size():
		var wave := phase + float(index) * 0.89
		var drift := Vector3(cos(wave) * 0.035, sin(wave) * 0.09, sin(wave + 0.7) * 0.035)
		cloth_shards[index].position = shard_origins[index] + drift * motion
	if aperture != null:
		aperture.emission_energy_multiplier = GLOW_ENERGY + sin(phase) * 0.19 * motion
