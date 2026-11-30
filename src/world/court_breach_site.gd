extends Node3D

const WORLD_POSITION = Vector3(1480, 0, -72)
const DEVICE_OFFSET = Vector3(-3.05, 0, 0)
const BAND_POSITIONS = [3.2, 7.2]
const BAND_HALF_DEPTH = 0.57
const SAFE_HALF_WIDTH = 1.65
const BAND_EDGE = 3.65
const PALE_STONE = Color("a29981")
const DARK_STONE = Color("4c4a4b")
const SILVER = Color("d3bd92")
const SAFE_INK = Color("e6d7a8")
const WARNING_INK = Color("ffbe68")
const BREACH_INK = Color("ff826a")

var phase := ""
var figure: Node3D
var intact_crown: Node3D
var broken_crown: Node3D
var fault: MeshInstance3D
var headline: Label3D
var actor_name: Label3D
var target: Area3D
var warning_bands: Array[Dictionary] = []
var elapsed := 0.0
var motion := 1.0:
	set(value):
		motion = clampf(value, 0.0, 1.0)
		if is_instance_valid(fault): _set_pulse_enabled()


func _ready() -> void:
	name = "CourtBreachSite"
	_build_varek()
	_build_housing()
	for south: float in BAND_POSITIONS: _build_band(south)
	show_phase("confrontation")


func show_phase(next_phase: String, varek_state: String = "") -> void:
	if figure == null: return
	var ruptured := next_phase in ["breach", "escaped"]
	figure.visible = next_phase != "escaped" and varek_state not in ["missing", "captured", "dead"]
	actor_name.visible = figure.visible
	if phase == next_phase: return
	phase = next_phase
	intact_crown.visible = not ruptured
	broken_crown.visible = ruptured
	fault.visible = next_phase in ["warning", "breach"]
	target.set_meta("interaction", {"kind": "court_breach", "id": "court_breach",
		"prompt": "Confront Varek at the Crown" if next_phase == "confrontation" else "Inspect the Crown housing"})
	match phase:
		"warning":
			headline.text = "CROWN HOUSING\nSTRAIN RISING"
			headline.modulate = WARNING_INK
			_set_band(0, "FIRST WARNING\nCENTER LANE ↓", WARNING_INK, 0.70)
			_set_band(1, "SECOND WARNING\nCENTER LANE ↓", WARNING_INK, 0.48)
		"breach":
			headline.text = "CROWN FRACTURED\nBREACH"
			headline.modulate = BREACH_INK
			_set_band(0, "FRACTURE 1\nCENTER LANE ↓", BREACH_INK, 0.70)
			_set_band(1, "FRACTURE 2\nCENTER LANE ↓", BREACH_INK, 0.70)
		"escaped":
			headline.text = "FRACTURED CROWN"
			headline.modulate = SAFE_INK
			_set_band(0, "", SAFE_INK, 0.20)
			_set_band(1, "COURT EXIT", SAFE_INK, 0.32)
		_:
			headline.text = "PALE CROWN\nCONTROL HOUSING"
			headline.modulate = SAFE_INK
			_set_band(0, "", SAFE_INK, 0.20)
			_set_band(1, "COURT EXIT ↓", SAFE_INK, 0.32)
	_set_pulse_enabled()


func hazard_at(local_point: Vector3) -> bool:
	if phase != "breach" or local_point.y > 0.85: return false
	var from_centre := absf(local_point.x)
	if from_centre <= SAFE_HALF_WIDTH or from_centre > BAND_EDGE: return false
	if absf(local_point.z - BAND_POSITIONS[0]) <= BAND_HALF_DEPTH: return true
	return absf(local_point.z - BAND_POSITIONS[1]) <= BAND_HALF_DEPTH


func _set_pulse_enabled() -> void:
	set_process(motion > 0.0 and phase in ["warning", "breach"])
	if not is_processing(): fault.scale = Vector3.ONE


func _process(delta: float) -> void:
	elapsed = fposmod(elapsed + delta * 2.1, TAU)
	fault.scale.y = 1.0 + 0.055 * motion * sin(elapsed)


func _build_varek() -> void:
	figure = Node3D.new()
	figure.name = "Varek"
	figure.position = DEVICE_OFFSET + Vector3(-0.32, 0, -1.55)
	figure.rotation.y = -0.25
	add_child(figure)
	var cloth := _material(Color("42374c"))
	var sash := _material(Color("94605c"))
	var metal := _material(SILVER)
	_cylinder(figure, Vector3(0, 0.45, 0), 0.44, 0.30, 0.80, cloth)
	_cylinder(figure, Vector3(0, 1.10, 0), 0.30, 0.42, 0.67, cloth)
	_cylinder(figure, Vector3(0, 1.42, 0), 0.43, 0.28, 0.24, sash)
	_sphere(figure, Vector3(0, 1.70, 0.05), 0.23, 0.51, _material(Color("b38369")))
	_sphere(figure, Vector3(0, 1.86, -0.055), 0.238, 0.27, _material(Color("77797d")))
	_box(figure, Vector3(0, 1.22, 0.39), Vector3(0.14, 0.18, 0.045), metal)
	for side in [-1.0, 1.0]:
		var arm := _cylinder(figure, Vector3(side * 0.38, 1.10, 0.02), 0.12, 0.16, 0.59, cloth)
		arm.rotation.z = side * 0.16
	_cylinder(figure, Vector3(-0.57, 0.91, 0.18), 0.038, 0.036, 1.7, _material(DARK_STONE))
	_sphere(figure, Vector3(-0.57, 1.80, 0.18), 0.10, 0.21, metal)
	actor_name = _sign(figure, Vector3.UP * 2.4, "VAREK", 28)


func _build_housing() -> void:
	var housing := Node3D.new()
	housing.name = "CrownHousing"
	housing.position = DEVICE_OFFSET
	add_child(housing)
	_box(housing, Vector3(0, 0.17, 0.13), Vector3(2.65, 0.34, 1.65), _material(DARK_STONE))
	_box(housing, Vector3(0, 0.64, 0), Vector3(1.45, 0.68, 1.25), _material(PALE_STONE))
	_box(housing, Vector3(0, 1.01, 0), Vector3(2.30, 0.16, 1.46), _material(DARK_STONE))
	for side in [-1.0, 1.0]:
		_box(housing, Vector3(side * 0.92, 1.27, 0), Vector3(0.25, 0.53, 0.68), _material(PALE_STONE))
	var metal := _material(SILVER)
	intact_crown = Node3D.new()
	intact_crown.position.y = 1.23
	housing.add_child(intact_crown)
	_build_crown_piece(intact_crown, -PI * 0.5, PI * 1.5, metal)
	broken_crown = Node3D.new()
	broken_crown.position.y = 1.23
	housing.add_child(broken_crown)
	var west := Node3D.new()
	west.position = Vector3(-0.18, 0.01, 0.035)
	west.rotation.z = 0.18
	broken_crown.add_child(west)
	_build_crown_piece(west, PI * 0.62, PI * 1.45, metal)
	var east := Node3D.new()
	east.position = Vector3(0.19, -0.035, 0.12)
	east.rotation.z = -0.27
	broken_crown.add_child(east)
	_build_crown_piece(east, -PI * 0.43, PI * 0.40, metal)
	fault = _box(housing, Vector3(0, 1.41, 0.02), Vector3(0.085, 0.80, 0.095), _material(BREACH_INK, true))
	fault.rotation.z = 0.16
	headline = _sign(housing, Vector3(-1.42, 2.32, 0.62), "", 29)

	target = Area3D.new()
	target.name = "CrownInteraction"
	target.position = DEVICE_OFFSET + Vector3(0, 1.0, 0.4)
	target.collision_layer = 8
	target.collision_mask = 0
	target.monitoring = false
	var volume := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.85
	volume.shape = sphere
	target.add_child(volume)
	add_child(target)


func _build_crown_piece(parent: Node3D, first: float, last: float, metal: Material) -> void:
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	var segments := ceili((last - first) * 3.0)
	for i in segments + 1:
		var direction := Vector3(cos(lerpf(first, last, float(i) / segments)), 0, sin(lerpf(first, last, float(i) / segments)))
		var top := 0.32 if i % 4 == 2 else 0.15
		points.append(direction * 0.61)
		points.append(direction * 0.58 + Vector3.UP * top)
		if i == 0: continue
		var edge := i * 2
		indices.append_array(PackedInt32Array([edge - 2, edge - 1, edge, edge, edge - 1, edge + 1]))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in points: surface.add_vertex(point)
	for index in indices: surface.add_index(index)
	surface.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = surface.commit()
	part.material_override = metal
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


func _build_band(south: float) -> void:
	var band := Node3D.new()
	band.position.z = south
	add_child(band)
	var strip := _material(SAFE_INK, true)
	strip.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for side in [-1.0, 1.0]:
		_box(band, Vector3(side * (SAFE_HALF_WIDTH + BAND_EDGE) * 0.5, 0.035, 0),
			Vector3(BAND_EDGE - SAFE_HALF_WIDTH, 0.008, BAND_HALF_DEPTH * 2.0), strip)
	var arrow := _material(SAFE_INK, true)
	_build_band_arrows(band, arrow)
	var label := _sign(band, Vector3(3.75, 0.83, 0), "", 23)
	warning_bands.append({"strip": strip, "arrow": arrow, "label": label})


func _build_band_arrows(parent: Node3D, material: Material) -> void:
	var stroke := BoxMesh.new()
	stroke.size = Vector3(0.10, 0.009, 0.33)
	var strokes := MultiMesh.new()
	strokes.transform_format = MultiMesh.TRANSFORM_3D
	strokes.mesh = stroke
	strokes.instance_count = 6
	var index := 0
	for centre in [-1.10, 0.0, 1.10]:
		for side in [-1.0, 1.0]:
			strokes.set_instance_transform(index, Transform3D(Basis(Vector3.UP, -side * 0.84),
				Vector3(centre + side * 0.11, 0.05, 0)))
			index += 1
	var markings := MultiMeshInstance3D.new()
	markings.multimesh = strokes
	markings.material_override = material
	markings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(markings)


func _set_band(index: int, title: String, colour: Color, opacity: float) -> void:
	var band: Dictionary = warning_bands[index]
	band.strip.albedo_color = Color(colour, opacity * 0.65)
	band.arrow.albedo_color = SAFE_INK.darkened(0.24 if title.is_empty() else 0.0)
	band.label.text = title
	band.label.visible = not title.is_empty()
	band.label.modulate = colour


func _sign(parent: Node3D, point: Vector3, copy: String, size: int) -> Label3D:
	var label := Label3D.new()
	label.position = point
	label.text = copy
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = size
	label.pixel_size = 0.011
	label.outline_size = 9
	label.modulate = SAFE_INK
	parent.add_child(label)
	return label


func _material(colour: Color, unlit: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.85
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if unlit: material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _box(parent: Node3D, point: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add_piece(parent, point, mesh, material)


func _cylinder(parent: Node3D, point: Vector3, bottom: float, top: float, height: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 8
	return _add_piece(parent, point, mesh, material)


func _sphere(parent: Node3D, point: Vector3, radius: float, height: float, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 5
	_add_piece(parent, point, mesh, material)


func _add_piece(parent: Node3D, point: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.position = point
	visual.mesh = mesh
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual
