extends Node3D

const InteractionCue = preload("res://src/world/interaction_cue.gd")
const GOLD := Color("ffd17a")

var _flame: MeshInstance3D
var _phase := 0.0


func _ready() -> void:
	name = "DeathGoldBeacon"
	var rim := TorusMesh.new()
	rim.inner_radius = 0.36
	rim.outer_radius = 0.405
	rim.rings = 32
	rim.ring_segments = 8
	_add_mesh(rim, _material(Color("d8a54f")), Vector3.UP * 0.08)
	var coin := CylinderMesh.new()
	coin.top_radius = 0.13
	coin.bottom_radius = 0.13
	coin.height = 0.055
	coin.radial_segments = 12
	var coin_material := _material(Color("d5a455"))
	_add_mesh(coin, coin_material, Vector3(-0.09, 0.12, 0.0))
	_add_mesh(coin, coin_material, Vector3(0.07, 0.12, 0.07))
	_add_mesh(coin, _material(GOLD), Vector3(-0.045, 0.17, 0.04)).rotation.z = 0.15
	var wisp := PrismMesh.new()
	wisp.size = Vector3(0.15, 0.58, 0.12)
	_flame = _add_mesh(wisp, _material(GOLD), Vector3.UP * 0.92)
	_add_mesh(wisp, _material(Color("a57639")), Vector3.UP * 0.56).rotation.z = PI


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_phase = fposmod(_phase + delta * 2.2, TAU)
	_flame.position.y = 0.92 + sin(_phase) * 0.065


func _add_mesh(mesh: Mesh, material: StandardMaterial3D, at: Vector3) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.layers = InteractionCue.SCENE_LAYER
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.position = at
	add_child(piece)
	return piece


func _material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	return material
