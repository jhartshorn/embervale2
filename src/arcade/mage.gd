extends Node3D

const SkinnedModel = preload("res://src/player/skinned_model.gd")
const ActorMaterials = preload("res://src/arcade/actor_materials.gd")
const BODY = preload("res://assets/kaykit/Mage.glb")
const STAFF = preload("res://assets/kaykit/staff.gltf")
const MARKER_HEIGHT := 2.85
const PULSE_SECONDS := 0.23
const STAFF_COLOR := Color("b2a2ff")

var _flare: MeshInstance3D
var _material: StandardMaterial3D
var _pulse_color := STAFF_COLOR
var _pulse_remaining := 0.0


func configure(animate_effects: bool) -> Node3D:
	var model := BODY.instantiate() as Node3D
	SkinnedModel.batch(model)
	model.scale = Vector3.ONE * 0.85
	add_child(model)

	var hand := BoneAttachment3D.new()
	hand.bone_name = "handslot.r"
	model.get_node("Rig_Medium/Skeleton3D").add_child(hand)
	var staff := STAFF.instantiate() as Node3D
	hand.add_child(staff)
	if ActorMaterials.align_for_renderer():
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			ActorMaterials.apply_vertex_colors(part, true)
	if animate_effects:
		_build_flare(staff)
	return model


func cast(tint: Color) -> void:
	if _flare != null:
		_pulse_color = Color("f6ecff").lerp(tint, 0.43)
		_pulse_remaining = PULSE_SECONDS


func tick(delta: float) -> void:
	if _pulse_remaining <= 0.0:
		return
	_pulse_remaining = maxf(0.0, _pulse_remaining - delta)
	var strength := _pulse_remaining / PULSE_SECONDS
	_flare.visible = strength > 0.0
	_flare.position.y = lerpf(1.60, 1.28, strength)
	_flare.scale = Vector3.ONE * (0.55 + strength * 0.65)
	var tint := STAFF_COLOR.lerp(_pulse_color, strength)
	tint.a = strength
	_material.albedo_color = tint


func _build_flare(staff: Node3D) -> void:
	var mote := SphereMesh.new()
	mote.height = 0.42
	mote.radius = 0.22
	mote.radial_segments = 6
	mote.rings = 2

	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_flare = MeshInstance3D.new()
	_flare.name = "StaffFlare"
	_flare.mesh = mote
	_flare.material_override = _material
	_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flare.hide()
	staff.add_child(_flare)
