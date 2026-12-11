extends Node3D

const RiverWorks := preload("res://src/world/authored_river_works.gd")
const SLATE := Color("555f64")
const LIMESTONE := Color("9b9b89")
const COPPER := Color("7c9b8b")
const BRASS := Color("b19558")

var geography: RefCounted
var materials := {}


func _ready() -> void:
	for site: Dictionary in geography.landmarks():
		match site.id:
			"sea_gate": _sea_gate(_ground(site.point))
			"headworks": _headworks(_ground(site.point))


func _sea_gate(base: Vector3) -> void:
	var porch := base + Vector3(0, 0, 3.25)
	for side in [-1, 1]:
		_box(porch + Vector3(side * 2.45, 0.58, 0), Vector3(0.82, 1.24, 6), LIMESTONE, true)
		_box(porch + Vector3(side * 2.45, 1.26, 0), Vector3(1.05, 0.15, 6.24), COPPER)
		_box(porch + Vector3(side * 1.84, 0.39, 2.9), Vector3(0.25, 0.85, 0.4), BRASS)
	_arch(porch + Vector3(0, 0, 3.1), LIMESTONE, COPPER)
	_sign(porch + Vector3(0, 2.45, 3.0), "Tidewatch Sea Gate")


func _headworks(base: Vector3) -> void:
	var porch := base + Vector3(0, 0, -6.0)
	for side in [-1, 1]:
		_box(porch + Vector3(side * 4.8, 1.2, 1.10), Vector3(4.0, 3.7, 3.9), SLATE, true)
		_box(porch + Vector3(side * 4.8, 3.54, 1.10), Vector3(4.2, 1.0, 4.12), LIMESTONE)
		for index in 3:
			_box(porch + Vector3(side * 4.8 + (index - 1) * 1.4, 4.07, 0.07),
				Vector3(0.55, 0.5, 0.62), LIMESTONE)
		_box(porch + Vector3(side * 3.13, 1.4, -1.02), Vector3(0.73, 2.7, 0.25), COPPER)
	_arch(porch + Vector3(0, 0, 0.94), SLATE, BRASS)
	_sign(porch + Vector3(0, 2.8, 0.7), "Highwater Headworks")


func _arch(base: Vector3, stone: Color, trim: Color) -> void:
	RiverWorks.gate(self, base)
	for side in [-1, 1]:
		_box(base + Vector3(side * 1.53, 1.32, 0), Vector3(0.59, 2.85, 0.66), stone, true)
		_box(base + Vector3(side * 1.50, 2.61, 0), Vector3(0.80, 0.20, 0.79), trim)
	_box(base + Vector3(0, 2.98, 0), Vector3(3.83, 0.53, 0.74), stone)
	_box(base + Vector3(0, 1.28, 0.37), Vector3(2.50, 2.54, 0.11), Color("354846"))
	for index in 5:
		_box(base + Vector3((index - 2) * 0.44, 1.22, 0.44), Vector3(0.091, 2.42, 0.10), trim)


func _ground(point: Vector2) -> Vector3:
	return Vector3(point.x, geography.height_at(point.x, point.y), point.y)


func _box(position: Vector3, size: Vector3, color: Color, solid: bool = false) -> void:
	if not materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.9
		materials[color] = material
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = materials[color]
	visual.position = position
	visual.visibility_range_end = 145.0
	add_child(visual)
	if not solid: return
	var body := StaticBody3D.new()
	body.position = position
	body.collision_mask = 0
	add_child(body)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)


func _sign(position: Vector3, copy: String) -> void:
	var label := Label3D.new()
	label.position = position
	label.font = preload("res://assets/fonts/Barlow-Regular.ttf")
	label.text = copy
	label.font_size = 30
	label.outline_size = 7
	label.pixel_size = 0.012
	label.modulate = Color("efe7ca")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 45.0
	add_child(label)
