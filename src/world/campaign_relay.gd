extends Node3D

const ValleyDressing = preload("res://src/world/valley_dressing.gd")
const Dawnfire = preload("res://src/world/dawnfire.gd")
const Finale = preload("res://src/game/campaign_finale.gd")
const ListenerDraw = preload("res://src/world/listener_draw.gd")
const INACTIVE := Color("827c69")
const ALIGNED := Color("e4b56b")
const READY := Color("82dac2")
const RELEASE_HANDLE_OFFSET := Vector3(-4.6, 0, 1.4)

var dial: MeshInstance3D
var indicator: StandardMaterial3D
var label: Label3D
var station_id: String
var last_status := ""
var dawnfire: Node3D
var release_handle: Node3D
var release_target: Area3D
var release_wheel: MeshInstance3D
var release_label: Label3D
var draw: ListenerDraw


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


func show_release_handle(progress: String, height: float) -> void:
	if not is_instance_valid(release_handle):
		if progress.is_empty(): return
		_build_release_handle()
	release_handle.position.y = height
	release_handle.visible = not progress.is_empty()
	if progress == "primed" and station_id == "last_relay" and is_instance_valid(dawnfire):
		if not is_instance_valid(draw):
			draw = ListenerDraw.new()
			add_child(draw)
			draw.start(get_parent(), dawnfire, release_handle)
			draw.delivered.connect(_unlock_wheel)
		if wheel_ready():
			_unlock_wheel()
		else:
			release_target.collision_layer = 0
			release_label.text = "RELEASE WHEEL · NEEDS FIRE"
		return
	if is_instance_valid(draw):
		draw.queue_free()
		draw = null
		if is_instance_valid(dawnfire): dawnfire.position = Vector3.UP * 1.43
	release_target.collision_layer = 0
	var ready := progress == "ready"
	release_wheel.rotation.z = PI / 2.0 if ready else 0.0
	release_label.text = "RELEASE WHEEL · SET"


func _unlock_wheel() -> void:
	release_target.collision_layer = 8
	release_label.text = "RELEASE WHEEL · TURN"


func guidance() -> Dictionary:
	return draw.guidance() if is_instance_valid(draw) else {}


func raise_lantern() -> bool:
	return is_instance_valid(draw) and draw.raise_lantern()


func wheel_ready() -> bool:
	return is_instance_valid(draw) and draw.at_wheel


func _build_release_handle() -> void:
	release_handle = Node3D.new()
	release_handle.name = "DawnfireReleaseWheel"
	release_handle.position = RELEASE_HANDLE_OFFSET
	add_child(release_handle)
	ValleyDressing.plinth(release_handle, Vector3.ZERO, Vector3(0.82, 0.78, 0.76), 3)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.19
	wheel.outer_radius = 0.37
	wheel.rings = 12
	wheel.ring_segments = 8
	release_wheel = MeshInstance3D.new()
	release_wheel.mesh = wheel
	release_wheel.position.y = 1.05
	release_wheel.rotation.x = PI / 2.0
	release_wheel.material_override = ValleyDressing.material(ALIGNED)
	release_handle.add_child(release_wheel)
	var grip := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.56, 0.07, 0.08)
	grip.mesh = bar
	grip.material_override = release_wheel.material_override
	release_wheel.add_child(grip)
	release_label = Label3D.new()
	release_label.position.y = 1.82
	release_label.font_size = 27
	release_label.pixel_size = 0.009
	release_label.outline_size = 9
	release_label.modulate = Color("fff0d0")
	release_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	release_handle.add_child(release_label)
	release_target = Area3D.new()
	release_target.position.y = 1.0
	release_target.collision_mask = 0
	release_target.monitoring = false
	release_target.set_meta("interaction", {"kind": "relay_release", "id": Finale.RELEASE_HANDLE, "prompt": "Turn the release wheel"})
	var shape := SphereShape3D.new()
	shape.radius = 0.82
	var collision := CollisionShape3D.new()
	collision.shape = shape
	release_target.add_child(collision)
	release_handle.add_child(release_target)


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
