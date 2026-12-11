extends Node3D

const InteractionCue = preload("res://src/world/interaction_cue.gd")

enum Phase { CLOSED, CLEAR, WARNING, BURST }

const CLEAR_TIME := 2.25
const WARNING_TIME := 1.10
const BURST_TIME := 0.55
const PERIOD := CLEAR_TIME + WARNING_TIME + BURST_TIME
const HALF_ZONE := Vector2(0.95, 1.30)
const FLOOR_COLOURS := {
	Phase.CLOSED: Color("424848"), Phase.CLEAR: Color("65847e"),
	Phase.WARNING: Color("efad52"), Phase.BURST: Color("f3e0af"),
}

var phase: Phase = Phase.CLOSED
var enabled := false
var elapsed := 0.0
var last_burst_hit := -1
var border: StandardMaterial3D
var jets: Node3D
var warning: Label3D


func _ready() -> void:
	var steel := _material(Color("433f34"))
	_box(Vector3(0, 0.055, 0), Vector3(HALF_ZONE.x * 2.0, 0.055, HALF_ZONE.y * 2.0), steel)
	var slots := _material(Color("1f2b2c"))
	for index in 7:
		_box(Vector3(0, 0.087, (index - 3) * 0.34), Vector3(1.62, 0.025, 0.105), slots)
	border = _material(FLOOR_COLOURS[phase])
	border.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1.0, 1.0]:
		_box(Vector3(side * (HALF_ZONE.x - 0.045), 0.095, 0),
			Vector3(0.09, 0.035, HALF_ZONE.y * 2.0), border)
		_box(Vector3(0, 0.095, side * (HALF_ZONE.y - 0.045)),
			Vector3(HALF_ZONE.x * 2.0, 0.035, 0.09), border)
		# Bright bars run across the marked edge so the active area reads
		# by shape as well as colour from the overhead camera.
		for row in [-0.58, 0.0, 0.58]:
			var mark := _box(Vector3(row, 0.096, side * (HALF_ZONE.y - 0.16)),
				Vector3(0.10, 0.04, 0.29), border)
			mark.rotation.y = PI * 0.25

	jets = Node3D.new()
	jets.position.y = 0.12
	add_child(jets)
	for index in 3:
		var column := _steam_column(jets, (index - 1) * 0.80)
		column.rotation.y = index * 0.62
	warning = Label3D.new()
	warning.layers = InteractionCue.SCENE_LAYER
	warning.position = Vector3(0, 3.05, 0)
	warning.pixel_size = 0.011
	warning.font_size = 23
	warning.outline_size = 9
	warning.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	warning.modulate = Color("ffe0aa")
	add_child(warning)
	_show_phase()


func set_enabled(active: bool) -> void:
	if enabled == active: return
	enabled = active
	elapsed = 0.0
	last_burst_hit = -1
	phase = Phase.CLEAR if active else Phase.CLOSED
	if is_node_ready(): _show_phase()


func advance(delta: float, traveller: Vector3) -> bool:
	if not enabled: return false
	elapsed += delta
	var age := fposmod(elapsed, PERIOD)
	var step := Phase.CLEAR
	if age >= CLEAR_TIME + WARNING_TIME: step = Phase.BURST
	elif age >= CLEAR_TIME: step = Phase.WARNING
	if step != phase:
		phase = step
		_show_phase()
	if phase != Phase.BURST: return false
	var burst := floori(elapsed / PERIOD)
	var point := to_local(traveller)
	if burst == last_burst_hit or absf(point.x) > HALF_ZONE.x or absf(point.z) > HALF_ZONE.y: return false
	last_burst_hit = burst
	return true


func _show_phase() -> void:
	border.albedo_color = FLOOR_COLOURS[phase]
	jets.visible = phase in [Phase.WARNING, Phase.BURST]
	jets.scale.y = 0.22 if phase == Phase.WARNING else 1.0
	warning.visible = jets.visible
	warning.text = "PRESSURE RISING" if phase == Phase.WARNING else "STEAM BURST"


func _steam_column(parent: Node3D, along: float) -> Node3D:
	var stack := Node3D.new()
	stack.position.z = along
	parent.add_child(stack)
	var vapour := _material(Color(0.84, 0.94, 0.92, 0.48))
	vapour.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vapour.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for index in 3:
		var sphere := SphereMesh.new()
		sphere.radial_segments = 8
		sphere.rings = 4
		sphere.radius = 0.23 + index * 0.09
		sphere.height = 0.90
		var mesh := MeshInstance3D.new()
		mesh.position = Vector3(index * 0.10, 0.34 + index * 0.43, 0.08 * (index % 2))
		mesh.mesh = sphere
		mesh.material_override = vapour
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stack.add_child(mesh)
	return stack


func _box(at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var model := BoxMesh.new()
	model.size = dimensions
	var shape := MeshInstance3D.new()
	shape.mesh = model
	shape.position = at
	shape.material_override = material
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shape)
	return shape


func _material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.94
	return material
