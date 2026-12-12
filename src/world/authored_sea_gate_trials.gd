extends "res://src/world/authored_gate_interior.gd"
## Follow the east ramp to the shutter and the wooden piers across the
## basin. The west walk is a second approach to the spillway and stairs.

const Dispatch = preload("res://src/world/authored_spillway_dispatch.gd")
const STAIRS_EXIT := "sea_gate_stairs_exit"
const SERVICE_LADDER := Vector3(9.15, 0.12, -33.05)

var _dispatch: Node3D
var _ladder_light: MeshInstance3D


func _build_sea_gate() -> void:
	super._build_sea_gate()
	# Keep the planks clear for combat while marking the crossing on both banks.
	for z in [-15.5, -25.5]:
		for x in [21.4, 25.6]:
			_lamp(Vector3(x, 0, z), AQUA)
	_dispatch = Dispatch.new()
	_dispatch.position = Vector3(17.2, 0, -34.12)
	add_child(_dispatch)
	var shaft := SERVICE_LADDER + Vector3(0, 0, -1.45)
	_block("masonry", shaft + Vector3.UP * 1.7, Vector3(1.77, 3.6, 0.23))
	for side: float in [-0.52, 0.52]:
		_block("bronze", shaft + Vector3(side, 1.66, 0.22), Vector3(0.10, 3.33, 0.18))
	for rung in 11:
		_block("bronze", shaft + Vector3(0, 0.36 + rung * 0.28, 0.22), Vector3(1.10, 0.09, 0.16))
	_ladder_light = _mesh(self, _box_mesh, _materials.sea_light, shaft + Vector3(0, 3.35, 0.22))
	_ladder_light.scale = Vector3(1.14, 0.18, 0.20)


func anchor(id: String) -> Vector3:
	match id:
		STAIRS_EXIT: return super.anchor("entry")
		"sea_gate_exit":
			if Quest.passed(_stage, Quest.SEA_GATE_SPILLWAY): return SERVICE_LADDER
		Quest.SEA_GATE_PRIME: return Vector3(0, 1.12, -6.9)
		Quest.SEA_GATE_TEST: return Vector3(23.5, 0.12, -20)
		Quest.SEA_GATE_DISPATCH: return Vector3(17.2, 0.12, -31)
	return super.anchor(id)


func set_quest_stage(stage: String) -> void:
	super.set_quest_stage(stage)
	if not is_instance_valid(_dispatch): return
	_dispatch.set_quest_stage(stage)
	_ladder_light.visible = Quest.passed(stage, Quest.SEA_GATE_SPILLWAY)


func control_targets() -> Array[Dictionary]:
	var exits: Array[Dictionary] = []
	if Quest.passed(_stage, Quest.SEA_GATE_SPILLWAY):
		exits.append({"id": STAIRS_EXIT, "prompt": "Return by the Tidewatch stairs", "position": anchor(STAIRS_EXIT)})
	return exits
