extends Node3D
## The harbour light keeps its own watch, independent of the signal at Brine Head.

const Art := preload("res://src/world/authored_settlement_art.gd")
const Beam := preload("res://src/world/authored_harbour_beam.gdshader")
const BELL := Vector3(-2.8, 1.1, 0.0)
const LENS_HEIGHT := 15.4
const CHALK := Color("fff1cd")
const VERMILION := Color("c2432d")
const IRON := Color("233941")
const BRASS := Color("e6a141")
const SLATE := Color("515a60")
const SEGMENTS := 16

var motion := 1.0
var _lamp := StandardMaterial3D.new()
var _beam := ShaderMaterial.new()
var _sweep: Node3D
var _bell: MeshInstance3D
var _swing: Tween
var _phase := 0.7
var _night := -1.0


func _ready() -> void:
	var art := Art.new(self)
	var base := CylinderShape3D.new()
	base.radius = 2.45
	base.height = 14.0
	var collider := CollisionShape3D.new()
	collider.shape = base
	collider.position.y = 6.9
	art.collision.add_child(collider)
	_tower(art)
	_fog_bell(art)
	art.finish()
	_lantern()
	set_night(0.0)
	set_active(false)


func set_active(active: bool) -> void:
	visible = active
	set_process(active and _sweep.visible and motion > 0.0)


func set_night(amount: float) -> void:
	if is_equal_approx(amount, _night): return
	_night = amount
	_lamp.emission_energy_multiplier = 0.22 + 0.93 * amount
	_beam.set_shader_parameter("strength", amount)
	_sweep.visible = amount > 0.02
	set_process(visible and _sweep.visible and motion > 0.0)


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * 0.34 * motion, TAU)
	# Sweep the approaches to the harbour, keeping the beam out of town.
	_sweep.rotation.y = 1.29 * sin(_phase)


func ring_bell() -> void:
	if motion <= 0.0: return
	if _swing and _swing.is_valid(): _swing.kill()
	_swing = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for tilt: float in [0.43, -0.36, 0.22, -0.12, 0.0]:
		_swing.tween_property(_bell, "rotation:x", tilt * motion, 0.27)


func _tower(art: Art) -> void:
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	_band(paint, -2.5, 2.54, 0.44, 2.47, SLATE)
	_band(paint, 0.44, 2.47, 0.72, 2.26, IRON)
	for i in 5:
		var height := 0.72 + 2.5 * i
		var radius := 2.26 - 0.18 * i
		_band(paint, height, radius, height + 2.5, radius - 0.18, CHALK if i % 2 == 0 else VERMILION)
		# Lit slits climb the stair in a spiral. Match the taper of the wall.
		for side in [0.0, PI]:
			var frame := Basis(Vector3.UP, side + i * PI * 0.25) * Basis(Vector3.RIGHT, -0.072)
			var sill := Vector3.UP * (height + 1.2) + frame.z * (radius - 0.12)
			art.box(sill, Vector3(0.57, 1.04, 0.16), IRON, frame)
			art.box(sill + frame.z * 0.08, Vector3(0.32, 0.81, 0.04), Color("ffb553"), frame, 3)
			art.box(sill + frame.z * 0.11, Vector3(0.4, 0.06, 0.04), IRON, frame)
			art.box(sill - frame.y * 0.51, Vector3(0.74, 0.13, 0.34), SLATE, frame)
	# Gallery corbel, deck and lantern pedestal.
	_band(paint, 13.22, 1.36, 13.73, 2.13, SLATE)
	_band(paint, 13.73, 2.13, 13.98, 2.13, IRON)
	_band(paint, 13.98, 2.13, 13.98, 1.13, BRASS)
	_band(paint, 13.98, 1.13, 14.55, 1.13, IRON)
	_band(paint, 14.55, 1.13, 14.55, 0.0, BRASS)
	for i in SEGMENTS:
		var turn := Basis(Vector3.UP, TAU * i / SEGMENTS)
		art.box(turn.z * 2.01 + Vector3.UP * 14.46, Vector3(0.08, 1.0, 0.08), IRON, turn)
		for h in [14.39, 14.93]:
			var rail := turn * Basis(Vector3.UP, PI / SEGMENTS)
			art.box(rail.z * 1.97 + Vector3.UP * h, Vector3(0.83, 0.08, 0.08), IRON, rail)
		if i % 2 == 0:
			art.box(turn.z * 1.02 + Vector3.UP * LENS_HEIGHT, Vector3(0.11, 1.8, 0.11), IRON, turn)
	_band(paint, 16.25, 0.0, 16.25, 1.53, IRON)
	_band(paint, 16.25, 1.53, 16.4, 1.53, BRASS)
	_band(paint, 16.4, 1.53, 17.4, 0.22, VERMILION)
	_band(paint, 17.4, 0.22, 17.56, 0.0, IRON)
	# Gilt fish weather vane.
	art.box(Vector3(0, 17.96, 0), Vector3(0.08, 1.21, 0.08), IRON)
	art.box(Vector3(0, 18.28, 0), Vector3(1.72, 0.08, 0.08), BRASS)
	for side in [-1, 1]:
		art.box(Vector3(0.61, 18.28 + side * 0.12, 0), Vector3(0.52, 0.18, 0.1),
			BRASS, Basis(Vector3.BACK, side * 0.64))
	art.oval(Vector3(0, 18.28, 0), Vector3(1.15, 0.61, 0.18), BRASS)
	art.box(Vector3(-0.28, 18.34, 0), Vector3(0.10, 0.1, 0.2), IRON)
	_painted_mesh(paint, "Daymark")


func _fog_bell(art: Art) -> void:
	art.solid(Vector3(-2.6, 1.75, 0), Vector3(0.47, 2.5, 0.54))
	art.box(Vector3(-2.14, 1.9, 0), Vector3(0.27, 2.38, 0.52), IRON)
	art.box(Vector3(-2.51, 2.87, 0), Vector3(1.07, 0.22, 0.30), Color("804329"))
	art.box(Vector3(-2.71, 2.87, 0), Vector3(0.11, 0.25, 0.32), BRASS)
	for h in [0.88, 2.49]:
		art.box(Vector3(-2.16, h, 0), Vector3(0.29, 0.11, 0.55), BRASS)
		for side in [-1, 1]:
			art.oval(Vector3(-2.31, h, side * 0.19), Vector3.ONE * 0.07, IRON)
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	_band(paint, -0.16, 0.08, 0.0, 0.07, IRON)
	_band(paint, -0.25, 0.24, -0.16, 0.08, BRASS)
	_band(paint, -0.61, 0.29, -0.25, 0.24, BRASS)
	_band(paint, -0.75, 0.41, -0.61, 0.29, BRASS)
	_band(paint, -0.81, 0.41, -0.75, 0.41, Color("fff0a3"))
	_band(paint, -0.81, 0.0, -0.81, 0.41, Color("804329"))
	_band(paint, -0.97, 0.06, -0.81, 0.11, IRON)
	_band(paint, -1.74, 0.035, -0.97, 0.035, CHALK)
	_band(paint, -1.88, 0.09, -1.74, 0.08, VERMILION)
	_band(paint, -1.88, 0.0, -1.88, 0.09, VERMILION)
	_band(paint, -1.74, 0.08, -1.74, 0.035, VERMILION)
	_bell = _painted_mesh(paint, "FogBell")
	_bell.position = Vector3(BELL.x, 2.8, BELL.z)
	_bell.visibility_range_end = 45.0


func _lantern() -> void:
	var glass := CylinderMesh.new()
	glass.top_radius = 0.99
	glass.bottom_radius = 0.99
	glass.height = 1.72
	glass.radial_segments = 8
	glass.rings = 0
	_lamp.albedo_color = Color("ffc35a")
	_lamp.emission_enabled = true
	_lamp.emission = Color("ffdb82")
	var lens := MeshInstance3D.new()
	lens.mesh = glass
	lens.material_override = _lamp
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.position.y = LENS_HEIGHT
	add_child(lens)
	_sweep = Node3D.new()
	_sweep.position.y = LENS_HEIGHT
	add_child(_sweep)
	# A single depth-tested, fading cone replaces an extra shadowing light.
	var cone := CylinderMesh.new()
	cone.radial_segments = 16
	cone.top_radius = 0.66
	cone.bottom_radius = 6.0
	cone.height = 56.0
	cone.cap_top = false
	cone.cap_bottom = false
	var shaft := MeshInstance3D.new()
	shaft.mesh = cone
	_beam.shader = Beam
	shaft.material_override = _beam
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.rotation.x = -PI * 0.5 + 0.14
	shaft.position = -shaft.basis.y * (cone.height * 0.5)
	_sweep.add_child(shaft)


# Stack tapered bands with flat faces aligned to the cardinal directions.
func _band(paint: SurfaceTool, y: float, r: float, next_y: float, next_r: float, colour: Color) -> void:
	paint.set_color(colour)
	var side := Vector3.RIGHT.rotated(Vector3.UP, PI / SEGMENTS)
	for i in SEGMENTS:
		var next := side.rotated(Vector3.UP, -TAU / SEGMENTS)
		var a := Vector3.UP * y + side * r
		var b := Vector3.UP * y + next * r
		var c := Vector3.UP * next_y + side * next_r
		var d := Vector3.UP * next_y + next * next_r
		if r > 0.0:
			for point: Vector3 in [a, b, c]: paint.add_vertex(point)
		if next_r > 0.0:
			for point: Vector3 in [b, d, c]: paint.add_vertex(point)
		side = next


func _painted_mesh(paint: SurfaceTool, title: String) -> MeshInstance3D:
	paint.generate_normals()
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.roughness = 0.78
	var visual := MeshInstance3D.new()
	visual.name = title
	visual.mesh = paint.commit()
	visual.material_override = metal
	add_child(visual)
	return visual
