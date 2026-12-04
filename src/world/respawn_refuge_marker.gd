extends Node3D

const InteractionCue = preload("res://src/world/interaction_cue.gd")
const ACTIVE_COLOUR := Color("a8ebbd")
const INACTIVE_COLOUR := Color("ccc3a9")
const FLAME_SHAPE := [Vector2(-0.34, 0.65), Vector2(-0.66, 0.28), Vector2(-0.64, -0.12),
	Vector2(-0.43, -0.47), Vector2(-0.26, -0.15), Vector2(-0.01, -0.48), Vector2(0.07, -0.9),
	Vector2(0.46, -0.49), Vector2(0.65, -0.05), Vector2(0.58, 0.4), Vector2(0.33, 0.65)]
const PLAQUE_SHAPE := [Vector2(-0.50, -1.0), Vector2(0.50, -1.0), Vector2(0.96, -0.52),
	Vector2(0.96, 0.54), Vector2(0.50, 1.0), Vector2(-0.50, 1.0), Vector2(-0.96, 0.54), Vector2(-0.96, -0.52)]

var _refuge_name := ""
var _active := false
var _label: Label3D
var _plaque_edge: StandardMaterial3D
var _flame: StandardMaterial3D
var _coal_bed: StandardMaterial3D


func configure(refuge_name: String, active: bool) -> void:
	if _refuge_name == refuge_name and _active == active: return
	_refuge_name = refuge_name
	_active = active
	if is_node_ready(): _refresh()


func _ready() -> void:
	name = "RespawnRefugeMarker"
	_add_stone(0.09, 0.18, 0.52, 0.47, _stone_material(Color("706d62")))
	_add_stone(0.40, 0.49, 0.36, 0.26, _stone_material(Color("888373")))
	_add_stone(0.71, 0.18, 0.31, 0.45, _stone_material(Color("a09883")))
	_coal_bed = _stone_material(Color("333731"))
	_add_stone(0.805, 0.016, 0.33, 0.33, _coal_bed)

	_plaque_edge = _glyph_material(INACTIVE_COLOUR)
	_flame = _glyph_material(INACTIVE_COLOUR)
	var plaque := ImmediateMesh.new()
	_add_glyph_shape(plaque, PLAQUE_SHAPE, 0.33, 0.0, _plaque_edge)
	_add_glyph_shape(plaque, PLAQUE_SHAPE, 0.294, 0.002, _glyph_material(Color("24342d")))
	_add_glyph_shape(plaque, FLAME_SHAPE, 0.235, 0.004, _flame)
	var glyph := MeshInstance3D.new()
	glyph.mesh = plaque
	glyph.position.y = 1.18
	glyph.layers = InteractionCue.SCENE_LAYER
	glyph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glyph)

	_label = Label3D.new()
	_label.font = preload("res://assets/fonts/Barlow-Regular.ttf")
	_label.font_size = 38
	_label.outline_size = 6
	_label.pixel_size = 0.008
	_label.position.y = 1.68
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.layers = InteractionCue.SCENE_LAYER
	_label.visibility_range_end = 22.0
	add_child(_label)
	_refresh()


func _refresh() -> void:
	var colour := ACTIVE_COLOUR if _active else INACTIVE_COLOUR
	_flame.albedo_color = colour
	_plaque_edge.albedo_color = colour if _active else Color("867d65")
	_coal_bed.albedo_color = Color("42654f") if _active else Color("333731")
	_coal_bed.emission_enabled = _active
	_coal_bed.emission = ACTIVE_COLOUR
	_coal_bed.emission_energy_multiplier = 0.28
	_label.text = _refuge_name
	_label.modulate = colour


func _add_stone(y: float, height: float, bottom: float, top: float, material: StandardMaterial3D) -> void:
	var mesh := CylinderMesh.new()
	mesh.height = height
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.radial_segments = 8
	mesh.rings = 0
	var stone := MeshInstance3D.new()
	stone.mesh = mesh
	stone.position.y = y
	stone.material_override = material
	add_child(stone)


func _add_glyph_shape(mesh: ImmediateMesh, shape: Array, scale: float, depth: float, material: StandardMaterial3D) -> void:
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for index in Geometry2D.triangulate_polygon(PackedVector2Array(shape)):
		var point: Vector2 = shape[index] * scale
		mesh.surface_add_vertex(Vector3(point.x, -point.y, depth))
	mesh.surface_end()


func _stone_material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.88
	return material


func _glyph_material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
