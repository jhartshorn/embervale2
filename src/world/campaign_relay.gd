extends Node3D

const ValleyDressing = preload("res://src/world/valley_dressing.gd")
const Dawnfire = preload("res://src/world/dawnfire.gd")
const INACTIVE := Color("827c69")
const ALIGNED := Color("e4b56b")
const READY := Color("82dac2")

var dial: MeshInstance3D
var indicator: StandardMaterial3D
var label: Label3D
var station_id: String
var last_status := ""
var dawnfire: Node3D


func build(id: String, title: String, region := 3) -> void:
	station_id = id
	name = "FinaleStation"
	_add_stone(Vector3(0, 0.25, 0), Vector3(1.9, 0.5, 1.4), Color("4e534d"))
	ValleyDressing.plinth(self, Vector3(0, 0.19, 0), Vector3(1.60, 0.61, 1.28), region)
	ValleyDressing.paving(self, Vector3(0.0, 0.018, 0.18), Vector2(4.65, 3.7), region)
	for side in [-1.0, 1.0]:
		ValleyDressing.plinth(self, Vector3(1.65 * side, 0, -0.48), Vector3(0.68, 0.56, 0.68), region)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.17
	wheel.outer_radius = 0.53
	wheel.rings = 12
	wheel.ring_segments = 10
	dial = MeshInstance3D.new()
	dial.mesh = wheel
	dial.position.y = 1.2
	dial.rotation.x = 0.4
	indicator = StandardMaterial3D.new()
	indicator.roughness = 0.6
	dial.material_override = indicator
	dial.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dial)
	_add_stone(Vector3(0, 1.16, 0), Vector3(0.15, 0.21, 0.75), Color("bcb296"))

	label = Label3D.new()
	label.text = title.to_upper()
	label.position.y = 2.4
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 33
	label.pixel_size = 0.008
	label.outline_size = 10
	add_child(label)

	var target := Area3D.new()
	target.collision_layer = 8
	target.collision_mask = 0
	target.monitoring = false
	target.position.y = 1.1
	target.set_meta("interaction", {"kind": "finale_station", "id": id, "prompt": "Examine " + title})
	var shape := SphereShape3D.new()
	shape.radius = 0.85
	var collision := CollisionShape3D.new()
	collision.shape = shape
	target.add_child(collision)
	add_child(target)


func show_status(status: String) -> void:
	if status == last_status: return
	var colour := INACTIVE
	match status:
		"aligned": colour = ALIGNED
		"ready", "stabilised", "guarded": colour = READY
		"listener": colour = Color("cba5d8")
	indicator.albedo_color = colour
	indicator.emission_enabled = status in ["ready", "stabilised", "guarded", "listener"]
	indicator.emission = colour
	indicator.emission_energy_multiplier = 0.28
	var title := label.text.get_slice("\n", 0)
	if not status.is_empty(): title += "\n" + status.to_upper()
	label.text = title
	label.modulate = Color("fff1cd").lerp(colour, 0.25)
	last_status = status


func show_dawnfire(wanted: bool) -> void:
	if wanted and not is_instance_valid(dawnfire):
		dawnfire = Dawnfire.new()
		dawnfire.position.y = 1.43
		add_child(dawnfire)
	elif not wanted and is_instance_valid(dawnfire):
		dawnfire.queue_free()
		dawnfire = null


func _add_stone(at: Vector3, size: Vector3, colour: Color) -> void:
	var geometry := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	geometry.mesh = mesh
	geometry.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	geometry.material_override = material
	add_child(geometry)
